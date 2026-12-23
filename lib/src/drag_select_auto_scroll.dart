/// @docImport 'drag_select_view.dart';
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// How dragging near an edge scrolls.
///
/// It scrolls what's between the dragged item and the [DragSelectView], never
/// something outside the view, and it needs no `ScrollController`.
///
/// It starts when the finger moves to less than [hotspotExtent] from an edge,
/// or beyond it. When the finger leaves the edge or is lifted, it slows down
/// and stops within a third of a second. The selection follows the finger until
/// it's lifted, and doesn't change after that. Anything else that scrolls stops
/// it sooner, and so does touching the view once the finger was lifted.
@immutable
final class DragSelectAutoScroll {
  /// Scrolls at the same [speed] the whole time.
  const DragSelectAutoScroll.steady({this.hotspotExtent = 64, this.speed = 500})
      : assert(hotspotExtent >= 0, 'The hotspotExtent must not be negative.'),
        assert(
          speed > 0 && speed < double.infinity,
          'The speed must be positive and finite.',
        ),
        maxSpeed = speed;

  /// Scrolls faster the longer the finger stays at the edge.
  ///
  /// It starts at [speed] and stays so for about a second, so that going just a
  /// few lines further is easy. Then it speeds up little by little, until it's
  /// at [maxSpeed] about 5 seconds after it started. Moving the finger along
  /// the edge doesn't change the speed. To slow down, move the finger away from
  /// the edge and back: it starts at [speed] again each time that the finger
  /// left the edge or went to the opposite one.
  ///
  /// Prefer it for long grids and lists, where selecting far beyond what's on
  /// the screen would take too long at a steady speed.
  const DragSelectAutoScroll.accelerating({
    this.hotspotExtent = 64,
    this.speed = 500,
    this.maxSpeed = 2000,
  })  : assert(hotspotExtent >= 0, 'The hotspotExtent must not be negative.'),
        assert(
          speed > 0 && speed < double.infinity,
          'The speed must be positive and finite.',
        ),
        assert(
          maxSpeed >= speed && maxSpeed < double.infinity,
          'The maxSpeed must be finite, and not below the speed.',
        );

  /// How far from an edge, inside the visible part of what scrolls, the finger
  /// makes it scroll.
  ///
  /// It's a height if it scrolls vertically, and a width if horizontally. With
  /// 0, auto-scroll is off.
  final double hotspotExtent;

  /// How fast it scrolls at the start, in logical pixels per second.
  final double speed;

  /// How fast it gets, in logical pixels per second.
  ///
  /// The same as [speed] with [DragSelectAutoScroll.steady].
  final double maxSpeed;

  @override
  bool operator ==(Object other) =>
      other is DragSelectAutoScroll &&
      other.hotspotExtent == hotspotExtent &&
      other.speed == speed &&
      other.maxSpeed == maxSpeed;

  @override
  int get hashCode => Object.hash(hotspotExtent, speed, maxSpeed);
}

/// How auto-scroll speeds up.
///
/// Internal to the package: it must not be exported.
extension DragSelectAutoScrollSpeed on DragSelectAutoScroll {
  /// How long it stays at [speed].
  static const _secondsBeforeGrowing = 1;

  /// How long it then takes to get to [maxSpeed], evenly.
  static const _secondsGrowing = 4;

  /// How fast it scrolls after [time] at an edge, in logical pixels per second.
  double speedAfter(Duration time) =>
      speed + (maxSpeed - speed) * _growingSeconds(time) / _secondsGrowing;

  /// How far it scrolls in the first [time] at an edge, in logical pixels.
  ///
  /// A distance instead of a speed, so that what a frame scrolls, which is the
  /// difference between two of them, adds up to the same at any frame rate.
  double distanceAfter(Duration time) {
    final seconds = _secondsOf(time);
    final growing = _growingSeconds(time);
    final atMaxSpeed = math.max(
      0,
      seconds - _secondsBeforeGrowing - _secondsGrowing,
    );
    // While it grows, the average of what's on top of the initial speed is half
    // of what it got to.
    final onTop = growing * (growing / _secondsGrowing) / 2 + atMaxSpeed;
    return speed * seconds + (maxSpeed - speed) * onTop;
  }

  static double _growingSeconds(Duration time) =>
      (_secondsOf(time) - _secondsBeforeGrowing)
          .clamp(0, _secondsGrowing)
          .toDouble();

  static double _secondsOf(Duration time) =>
      time.inMicroseconds / Duration.microsecondsPerSecond;
}
