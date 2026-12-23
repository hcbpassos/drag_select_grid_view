/// @docImport 'drag_select_view.dart';
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// How dragging near an edge scrolls.
///
/// It scrolls what's between the dragged item and the [DragSelectView], never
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

  /// Scrolls faster the longer the finger stays at the edge.
  ///
  /// It starts as slowly as [DragSelectAutoScroll.steady] and stays so for
  /// about a second, so that going just a few lines further is as easy. Then it
  /// speeds up little by little, until it's 4 times as fast about 5 seconds
  /// after it started. Moving the finger along the edge doesn't change the
  /// speed. To slow down, move the finger away from the edge and back: it
  /// starts slowly again each time that it stopped or turned around.
  ///
  /// Prefer it for long grids and lists, where selecting far beyond what's on
  /// the screen would take too long at a steady speed.
  ///
  /// The [hotspotExtent] works as in [DragSelectAutoScroll.steady].
  const DragSelectAutoScroll.accelerating({this.hotspotExtent = 64})
      : assert(hotspotExtent >= 0, 'The hotspotExtent must not be negative.'),
        _kind = _AutoScrollKind.accelerating;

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

enum _AutoScrollKind { steady, accelerating }

/// How fast each kind of auto-scroll is.
///
/// Internal to the package: it must not be exported.
extension DragSelectAutoScrollSpeed on DragSelectAutoScroll {
  /// How far it scrolls in the first [time] at an edge, in logical pixels.
  ///
  /// A distance instead of a speed, so that what a frame scrolls, which is the
  /// difference between two of them, adds up to the same at any frame rate.
  double distanceAfter(Duration time) {
    const speed = 500; // Logical pixels per second.
    final seconds = time.inMicroseconds / Duration.microsecondsPerSecond;
    switch (_kind) {
      case _AutoScrollKind.steady:
        return speed * seconds;
      case _AutoScrollKind.accelerating:
        // The speed grows evenly from the 1st second to the 5th, up to 3 times
        // the initial one on top of it. While it grows, the average of what's
        // on top is half of what it got to.
        final growing = (seconds - 1).clamp(0, 4);
        final atFullSpeed = math.max(0, seconds - 5);
        final onTop = 3 * (growing * (growing / 4) / 2 + atFullSpeed);
        return speed * (seconds + onTop);
    }
  }
}
