import 'package:flutter/services.dart';

/// Keeps a text field that wraps on a single logical line.
///
/// The newlines are removed from the text, as in a text field with a single line. When the newline comes from the Enter
/// key, the text field is submitted.
class SubmitOnNewlineFormatter extends TextInputFormatter {
  /// Formatter that calls [onSubmitted] when the Enter key is pressed.
  SubmitOnNewlineFormatter({required this.onSubmitted});

  /// Called when the Enter key is pressed.
  final VoidCallback onSubmitted;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (_isNewlineTyped(oldValue, newValue)) {
      onSubmitted();

      // Submitting doesn't change the text, even if a part of it was selected
      return oldValue.copyWith(composing: TextRange.empty);
    }

    if (_isWordCommittedWithNewline(oldValue, newValue)) {
      onSubmitted();
    }

    return FilteringTextInputFormatter.singleLineFormatter.formatEditUpdate(
      oldValue,
      newValue,
    );
  }

  /// Whether the only change is the selection, or the cursor, replaced by a newline.
  bool _isNewlineTyped(TextEditingValue oldValue, TextEditingValue newValue) {
    final selection = oldValue.selection;

    return selection.isValid &&
        newValue.text ==
            oldValue.text.replaceRange(selection.start, selection.end, '\n');
  }

  /// Whether the word being composed was replaced by another one followed by a newline.
  ///
  /// Some keyboards correct the word and insert the newline in a single change.
  bool _isWordCommittedWithNewline(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final composing = oldValue.composing;

    if (!composing.isValid || composing.isCollapsed) {
      return false;
    }

    final before = composing.textBefore(oldValue.text);
    final after = composing.textAfter(oldValue.text);
    final text = newValue.text;

    if (text.length <= before.length + after.length ||
        !text.startsWith(before) ||
        !text.endsWith(after)) {
      return false;
    }

    final word = text.substring(before.length, text.length - after.length);

    return word.indexOf('\n') == word.length - 1;
  }
}
