/// @docImport 'drag_select_controller.dart';
/// @docImport 'drag_select_tap.dart';
/// @docImport 'drag_select_view.dart';
library;

import 'package:flutter/widgets.dart';

/// A gesture that starts dragging to select items.
@immutable
final class DragSelectTrigger {
  /// Long-pressing an item, then dragging without lifting the finger.
  const DragSelectTrigger.longPress() : _kind = _TriggerKind.longPress;

  /// While selecting, dragging across the scroll direction: sideways in a list
  /// that scrolls up and down, or up and down in one that scrolls sideways.
  ///
  /// It selects right away, without another long press, from the item where the
  /// finger came down. Once it started, the finger can go anywhere. Dragging
  /// along the scroll direction still scrolls. If nothing scrolls, it's
  /// dragging sideways.
  ///
  /// It only works while [DragSelectController.isSelecting]. So without
  /// [DragSelectTrigger.longPress] in the list too, the app needs its own way
  /// to start selecting: [DragSelectController.enterSelectionMode], or a
  /// [DragSelectTap] that selects at any time. Long presses are then left to the
  /// app, for example to reorder the items.
  ///
  /// While selecting, a [PageView] or `TabBarView` around the [DragSelectView]
  /// doesn't turn the page when the user swipes over the items. It still does
  /// when they swipe where there's no item. What's inside the [DragSelectView]
  /// and moves the same way goes first, such as a [PageView] there, or a
  /// [Dismissible] around an item.
  const DragSelectTrigger.crossAxis() : _kind = _TriggerKind.crossAxis;

  final _TriggerKind _kind;

  @override
  bool operator ==(Object other) =>
      other is DragSelectTrigger && other._kind == _kind;

  @override
  int get hashCode => _kind.hashCode;
}

enum _TriggerKind { longPress, crossAxis }
