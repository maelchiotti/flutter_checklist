import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Starts dragging an item after its [child] is pressed for a short delay.
///
/// Same as [ReorderableDelayedDragStartListener], with a shorter delay than the default long press.
class DelayedDragStartListener extends ReorderableDragStartListener {
  /// Listener that drags the item at [index] when its [child] is pressed.
  const DelayedDragStartListener({
    super.key,
    required super.child,
    required super.index,
  });

  static const _dragStartDelay = Duration(milliseconds: 250);

  @override
  MultiDragGestureRecognizer createRecognizer() {
    return DelayedMultiDragGestureRecognizer(
      delay: _dragStartDelay,
      debugOwner: this,
    );
  }
}
