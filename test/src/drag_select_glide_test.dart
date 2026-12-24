import 'package:drag_select_grid_view/src/drag_select_glide.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (speed, milliseconds, distance) in [
    (1.0, 300, 0.15),
    (500.0, 300, 75.0),
    (1000.0, 300, 150.0),
    (2000.0, 150, 150.0),
    (30000.0, 10, 150.0),
  ]) {
    test("From $speed, it goes $distance in $milliseconds ms.", () {
      final glide = DragSelectGlide(speed);
      final end = Duration(milliseconds: milliseconds);
      const microsecond = Duration(microseconds: 1);
      expect(glide.isOverAfter(end - microsecond), isFalse);
      expect(glide.isOverAfter(end), isTrue);
      expect(glide.distanceAfter(Duration.zero), 0);
      expect(glide.distanceAfter(end ~/ 2), moreOrLessEquals(distance * 3 / 4));
      expect(glide.distanceAfter(end), moreOrLessEquals(distance));
      expect(glide.distanceAfter(end * 10), moreOrLessEquals(distance));

      // It starts at that speed.
      final start = end ~/ 1000;
      final seconds = start.inMicroseconds / Duration.microsecondsPerSecond;
      expect(
        glide.distanceAfter(start) / seconds,
        moreOrLessEquals(speed, epsilon: speed / 1000),
      );
    });
  }
}
