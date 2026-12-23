/// @docImport 'drag_select_controller.dart';
/// @docImport 'drag_select_item.dart';
/// @docImport 'drag_select_tap.dart';
/// @docImport 'drag_select_view.dart';
library;

import 'package:flutter/widgets.dart';

/// A gesture that starts a drag.
///
/// A drag selects, so it can start a selection. With [onlyWhenSelecting], the
/// gesture only works once the user is selecting.
@immutable
final class DragSelectTrigger {
  /// Long-pressing an item, then dragging without lifting the finger.
  ///
  /// A long-press handler of the app around a [DragSelectItem] goes first, and
  /// then this one doesn't start a drag. One around the [DragSelectView] gets no
  /// long press, not even where there's no item. With [onlyWhenSelecting], it
  /// gets them while not selecting.
  const DragSelectTrigger.longPress({this.onlyWhenSelecting = false})
      : _gesture = DragSelectGesture.longPress;

  /// Dragging across the scroll direction: sideways in a list that scrolls up
  /// and down, or up and down in one that scrolls sideways.
  ///
  /// It selects right away, without a long press, from the item where the
  /// finger came down. Once it started, the finger can go anywhere. Dragging
  /// along the scroll direction still scrolls. If nothing scrolls, it's
  /// dragging sideways.
  ///
  /// It takes these swipes from what's around the [DragSelectView]: a
  /// [PageView] or `TabBarView` there doesn't turn the page when the user
  /// swipes over the items. It still does when they swipe where there's no
  /// item. With [onlyWhenSelecting], it also does while not selecting.
  ///
  /// What's inside the [DragSelectView] and moves the same way goes first, such
  /// as a [PageView] there, or a [Dismissible] around an item.
  const DragSelectTrigger.crossAxis({this.onlyWhenSelecting = false})
      : _gesture = DragSelectGesture.crossAxis;

  /// Whether it only works while [DragSelectController.isSelecting].
  ///
  /// While not selecting, the gesture is then left to the app: a long press for
  /// a menu, for example, or a sideways swipe for a `TabBarView`. So if all
  /// triggers have it, the app needs another way to start selecting:
  /// [DragSelectController.enterSelectionMode], or a [DragSelectTap] that
  /// selects at any time.
  final bool onlyWhenSelecting;

  final DragSelectGesture _gesture;

  @override
  bool operator ==(Object other) =>
      other is DragSelectTrigger &&
      other._gesture == _gesture &&
      other.onlyWhenSelecting == onlyWhenSelecting;

  @override
  int get hashCode => Object.hash(_gesture, onlyWhenSelecting);
}

/// What the finger does to start a drag, whenever that works.
///
/// Internal to the package: it must not be exported.
enum DragSelectGesture {
  /// See [DragSelectTrigger.longPress].
  longPress,

  /// See [DragSelectTrigger.crossAxis].
  crossAxis,
}

/// Which gestures start a drag.
///
/// Internal to the package: it must not be exported.
extension DragSelectTriggers on List<DragSelectTrigger> {
  /// Whether any of them starts a drag with [gesture] now.
  bool allow(DragSelectGesture gesture, {required bool isSelecting}) => any(
        (trigger) =>
            trigger._gesture == gesture &&
            (isSelecting || !trigger.onlyWhenSelecting),
      );
}
