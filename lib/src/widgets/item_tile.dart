import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_checklist/checklist.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_checklist/src/utils/extensions/color_extension.dart';
import 'package:flutter_checklist/src/utils/submit_on_newline_formatter.dart';
import 'package:flutter_checklist/src/widgets/delayed_drag_start_listener.dart';

/// Item tile widget.
class ItemTile extends StatefulWidget {
  /// A tile for a checklist item that can be moved, with a checkbox and a modifiable text.
  const ItemTile({
    super.key,
    required this.value,
    this.enabled = true,
    this.toggleable = false,
    this.dragHandleIndex,
    this.checkedReadOnly = false,
    this.autofocus = false,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.newline,
    this.textCapitalization = TextCapitalization.sentences,
    required this.draggedItemKeyNotifier,
    required this.addedItemKeyNotifier,
    required this.localizations,
    this.onToggled,
    this.onChanged,
    this.onSubmitted,
    this.onRemove,
    this.onTapOutside,
  })  : assert(
          (enabled &&
                  onToggled != null &&
                  onChanged != null &&
                  onSubmitted != null &&
                  onRemove != null) ||
              !enabled,
          'If the item is enabled, all callbacks must not be null',
        ),
        assert(
          !toggleable || onToggled != null,
          'If the item is toggleable, the onToggled callback must not be null',
        );

  /// The value of this checklist item, with the text and whether it is toggled.
  final ChecklistLine value;

  /// Whether this item is enabled and allows toggling its checkbox, editing and submitting its text and removing itself.
  ///
  /// Defaults to `true`.
  final bool enabled;

  /// Whether the checkbox of this item can be toggled even when it is not [enabled].
  ///
  /// Defaults to `false`.
  final bool toggleable;

  /// The index of this item in the reorderable list, to drag it from its handle.
  ///
  /// If `null`, this item cannot be reordered and has no drag handle.
  final int? dragHandleIndex;

  /// Whether this item should be read only if checked.
  final bool checkedReadOnly;

  /// Whether to automatically focus this item.
  final bool autofocus;

  /// The `TextInputType` of the text field.
  final TextInputType keyboardType;

  /// The `TextInputAction` of the text field.
  final TextInputAction textInputAction;

  /// The `TextCapitalization` of the text field.
  final TextCapitalization textCapitalization;

  /// Notifier of the key of the item being dragged in the checklist, to highlight this item when it is.
  final ValueListenable<Key?> draggedItemKeyNotifier;

  /// Notifier of the key of the last item added to the checklist, to focus this item when it is.
  final ValueListenable<Key?> addedItemKeyNotifier;

  /// Custom implementation of [ChecklistLocalizations] to replace the default ones or provide unavailable ones.
  final ChecklistLocalizations localizations;

  /// Called when the checkbox of this item is toggled.
  final void Function(Key, bool)? onToggled;

  /// Called when the text of this item is changed.
  final void Function(Key, String)? onChanged;

  /// Called when the text of this item is submitted.
  final void Function(Key)? onSubmitted;

  /// Called when the remove button is tapped.
  final void Function(Key)? onRemove;

  /// Called when the user taps outside of the text fields and of the buttons that keep the focus.
  final VoidCallback? onTapOutside;

  @override
  State<ItemTile> createState() => _ItemTileState();
}

class _ItemTileState extends State<ItemTile> {
  /// Height of a tile whose text is on a single line, and of its checkbox and buttons.
  static const _singleLineHeight = 48.0;

  /// Minimum space above and below the text.
  static const _minTextPadding = 8.0;

  late bool toggled;
  late TextEditingController textController;
  late bool hasFocus;

  late final newlineFormatter = SubmitOnNewlineFormatter(
    onSubmitted: onNewline,
  );

  @override
  void initState() {
    assert(widget.key != null, 'Missing key for checklist item');

    super.initState();

    toggled = widget.value.toggled;
    textController = TextEditingController(text: widget.value.text);
    hasFocus = false;
  }

  void onToggled(bool? toggled) {
    if (toggled == null) {
      return;
    }

    setState(() {
      this.toggled = toggled;
    });

    widget.onToggled!(widget.key!, toggled);
  }

  void onChanged(String text) {
    widget.onChanged!(widget.key!, text);
  }

  void onSubmitted(String text) {
    widget.onSubmitted!(widget.key!);
  }

  void onNewline() {
    // Wait for the text field to be done with the current change
    scheduleMicrotask(() {
      if (mounted) {
        onSubmitted(textController.text);
      }
    });
  }

  void onRemove() {
    widget.onRemove!(widget.key!);
  }

  void onFocusChange(bool hasFocus) {
    setState(() {
      this.hasFocus = hasFocus;
    });
  }

  /// The keyboard type and action of the text field, that make the Enter key submit it even though it is multiline.
  ///
  /// A multiline text field ignores [TextInputAction.newline] and lets the keyboard insert a newline, which is then
  /// handled by the [newlineFormatter]. Only the multiline keyboard inserts one: the other ones, such as the email or
  /// number keyboards, need another action to submit the text field.
  (TextInputType, TextInputAction) get keyboardOptions {
    final keyboardType = widget.keyboardType;
    final textInputAction = widget.textInputAction;

    if (textInputAction != TextInputAction.newline) {
      return (keyboardType, textInputAction);
    }

    if (keyboardType == TextInputType.text ||
        keyboardType.index == TextInputType.multiline.index) {
      return (TextInputType.multiline, textInputAction);
    }

    return (keyboardType, TextInputAction.done);
  }

  /// The height of a line of text with the [style].
  double textLineHeight(BuildContext context, TextStyle? style) {
    final painter = TextPainter(
      text: TextSpan(text: ' ', style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    final height = painter.preferredLineHeight;
    painter.dispose();

    return height;
  }

  /// The button at the end of the tile: the delete button when the tile has the focus, or else the drag handle.
  ///
  /// They have the same size, so that the text doesn't move when the tile gets or loses the focus.
  Widget? trailingButton(int? dragHandleIndex) {
    if (widget.enabled && hasFocus) {
      // Keep the focus when the button is pressed, or else it would be replaced by the drag handle before its tap
      return TextFieldTapRegion(
        child: SizedBox.square(
          dimension: _singleLineHeight,
          child: IconButton(
            icon: Icon(Icons.close),
            onPressed: onRemove,
          ),
        ),
      );
    }

    if (dragHandleIndex != null) {
      return DelayedDragStartListener(
        index: dragHandleIndex,
        // Enlarge the touch area around the icon
        child: Container(
          width: _singleLineHeight,
          height: _singleLineHeight,
          color: Colors.transparent,
          child: Icon(Icons.drag_indicator),
        ),
      );
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final (keyboardType, textInputAction) = keyboardOptions;

    final dragHandleIndex = widget.dragHandleIndex;
    final onTapOutside = widget.onTapOutside;
    final bodyLarge = Theme.of(context).textTheme.bodyLarge;
    final subduedColor = bodyLarge?.color?.subdued;
    final bodyLargeLineThrough = bodyLarge?.copyWith(
      color: subduedColor,
      decoration: TextDecoration.lineThrough,
      decorationColor: subduedColor,
    );

    // Center the first line of the text on the checkbox and the buttons, which stay at the top when the text wraps
    final lineHeight = textLineHeight(context, bodyLarge);
    final textPadding = max(0.0, (_singleLineHeight - lineHeight) / 2);
    final tilePadding = max(0.0, _minTextPadding - textPadding);

    final trailing = trailingButton(dragHandleIndex);

    return Material(
      child: FocusScope(
        onFocusChange: onFocusChange,
        child: ValueListenableBuilder(
          valueListenable: widget.draggedItemKeyNotifier,
          builder: (context, draggedItemKey, child) {
            final tileColor = draggedItemKey == widget.key
                ? Theme.of(context).colorScheme.surfaceContainerHigh
                : null;

            return ListTile(
              tileColor: tileColor,
              titleAlignment: ListTileTitleAlignment.top,
              minVerticalPadding: tilePadding,
              leading: SizedBox(
                height: _singleLineHeight,
                // Keep the focus when toggling an item
                child: TextFieldTapRegion(
                  child: Checkbox(
                    value: toggled,
                    visualDensity: VisualDensity.compact,
                    onChanged:
                        widget.enabled || widget.toggleable ? onToggled : null,
                  ),
                ),
              ),
              title: Padding(
                padding: EdgeInsets.symmetric(vertical: textPadding),
                child: ValueListenableBuilder(
                  valueListenable: widget.addedItemKeyNotifier,
                  builder: (context, addedItemKey, child) {
                    // Make the text field read only if the checklist widget is disabled,
                    // or if the item is checked and the checklist widget is set to make checked items read only
                    final readonly =
                        !widget.enabled || (toggled && widget.checkedReadOnly);

                    // Automatically focus the text field if the checklist widget is set to autofocus the first line,
                    // or if the item's key corresponds to the last added item
                    final autofocus =
                        widget.autofocus || addedItemKey == widget.key;

                    return TextField(
                      controller: textController,
                      readOnly: readonly,
                      autofocus: autofocus,
                      keyboardType: keyboardType,
                      textInputAction: textInputAction,
                      textCapitalization: widget.textCapitalization,
                      // Wrap the text on as many lines as needed
                      maxLines: null,
                      inputFormatters: [newlineFormatter],
                      style: toggled ? bodyLargeLineThrough : bodyLarge,
                      decoration: InputDecoration.collapsed(
                        hintText: widget.localizations.hint_entry,
                      ),
                      onChanged: onChanged,
                      onSubmitted: onSubmitted,
                      onTapOutside:
                          onTapOutside == null ? null : (_) => onTapOutside(),
                    );
                  },
                ),
              ),
              trailing: trailing,
              visualDensity: VisualDensity.compact,
              contentPadding: EdgeInsetsDirectional.only(
                start: 16,
                // The button already has some space around its icon
                end: trailing == null ? 8 : 0,
              ),
            );
          },
        ),
      ),
    );
  }
}
