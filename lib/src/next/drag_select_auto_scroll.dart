import 'package:flutter/foundation.dart';

/// How dragging near an edge scrolls.
///
/// It scrolls what's between the dragged item and the `DragSelectView`, never
/// something outside the view, and it needs no `ScrollController`.
@immutable
final class DragSelectAutoScroll {
  /// Scrolls at the same speed the whole time.
  ///
  /// It starts when the finger moves to less than [hotspotExtent] from an edge,
  /// or beyond it, and stops as soon as the finger leaves. A [hotspotExtent] of
  /// 0 turns auto-scroll off.
  const DragSelectAutoScroll.steady({this.hotspotExtent = 64})
      : assert(hotspotExtent >= 0, 'The hotspotExtent must not be negative.'),
        _kind = _AutoScrollKind.steady;

  /// How far from an edge, inside the visible part of what scrolls, the finger
  /// makes it scroll.
  ///
  /// It's a height if it scrolls vertically, and a width if horizontally.
  final double hotspotExtent;

  final _AutoScrollKind _kind;

  @override
  bool operator ==(Object other) =>
      other is DragSelectAutoScroll &&
      other._kind == _kind &&
      other.hotspotExtent == hotspotExtent;

  @override
  int get hashCode => Object.hash(_kind, hotspotExtent);
}

enum _AutoScrollKind { steady }

/// How fast each kind of auto-scroll is.
///
/// Internal to the package: it must not be exported.
extension DragSelectAutoScrollSpeed on DragSelectAutoScroll {
  /// The speed, in logical pixels per second.
  double get speed => switch (_kind) { _AutoScrollKind.steady => 500 };
}
