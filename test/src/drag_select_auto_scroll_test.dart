import 'package:drag_select_grid_view/drag_select_grid_view.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final constructors = <String,
      DragSelectAutoScroll Function({double hotspotExtent, double speed})>{
    "steady": DragSelectAutoScroll.steady,
    "accelerating": DragSelectAutoScroll.accelerating,
  };
  for (final MapEntry(key: name, value: create) in constructors.entries) {
    group("With $name.", () {
      test("Compares by value.", () {
        // Not const, so that equal values aren't the same object.
        final value = create(hotspotExtent: 10);
        final equal = create(hotspotExtent: 10);
        expect(value, equal);
        expect(value.hashCode, equal.hashCode);
        expect(value, isNot(create(hotspotExtent: 11)));
        expect(value, isNot(create(hotspotExtent: 10, speed: 501)));
      });

      test("The hotspot is 64 by default.", () {
        expect(create().hotspotExtent, 64);
      });

      test("The hotspot can't be negative.", () {
        expect(() => create(hotspotExtent: -1), throwsAssertionError);
      });

      test("The speed is 500 by default.", () {
        expect(create().speed, 500);
      });

      test("The speed must be positive and finite.", () {
        for (final speed in [0.0, -1.0, double.infinity, double.nan]) {
          expect(() => create(speed: speed), throwsAssertionError);
        }
      });
    });
  }

  test("The maximum speed is 2000 by default, and part of the value.", () {
    expect(const DragSelectAutoScroll.accelerating().maxSpeed, 2000);
    expect(
      const DragSelectAutoScroll.accelerating(maxSpeed: 1000),
      isNot(const DragSelectAutoScroll.accelerating()),
    );
  });

  test("The maximum speed must be finite, and not below the speed.", () {
    DragSelectAutoScroll create(double maxSpeed) =>
        DragSelectAutoScroll.accelerating(speed: 600, maxSpeed: maxSpeed);
    for (final maxSpeed in [599.0, double.infinity, double.nan]) {
      expect(() => create(maxSpeed), throwsAssertionError);
    }
    expect(create(600).maxSpeed, 600);
  });

  test("With steady, the maximum speed is the speed.", () {
    expect(const DragSelectAutoScroll.steady(speed: 700).maxSpeed, 700);
  });

  test("Each kind is different with the same hotspot.", () {
    expect(
      const DragSelectAutoScroll.accelerating(),
      isNot(const DragSelectAutoScroll.steady()),
    );
  });
}
