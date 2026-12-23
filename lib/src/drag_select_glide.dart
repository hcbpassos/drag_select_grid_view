import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// How auto-scroll slows down before it stops.
///
/// It starts at the speed that auto-scroll had, so that nothing jolts, and
/// slows down evenly.
///
/// Internal to the package: it must not be exported.
@immutable
class DragSelectGlide {
  /// A glide that starts at [speed], in logical pixels per second.
  const DragSelectGlide(this.speed);

  /// The speed at the start.
  final double speed;

  static const _longestSeconds = 0.3;

  /// From a higher speed than what gets this far in [_longestSeconds], it takes
  /// less time instead of going further.
  static const _longestDistance = 150;

  // Slowing down evenly, it goes half as far as it would at the full speed.
  double get _seconds =>
      math.min(_longestSeconds, 2 * _longestDistance / speed);

  /// Whether it stopped, [time] after it started.
  bool isOverAfter(Duration time) => _secondsOf(time) >= _seconds;

  /// How far it goes in the first [time], in logical pixels.
  ///
  /// As with auto-scroll itself, it's a distance so that it adds up to the same
  /// at any frame rate.
  double distanceAfter(Duration time) {
    final seconds = math.min(_secondsOf(time), _seconds);
    return speed * seconds * (1 - seconds / _seconds / 2);
  }

  static double _secondsOf(Duration time) =>
      time.inMicroseconds / Duration.microsecondsPerSecond;
}
