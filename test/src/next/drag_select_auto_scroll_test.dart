import 'package:drag_select_grid_view/src/next/drag_select_auto_scroll.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final constructors =
      <String, DragSelectAutoScroll Function({double hotspotExtent})>{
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
      });

      test("The hotspot is 64 by default.", () {
        expect(create().hotspotExtent, 64);
      });

      test("The hotspot can't be negative.", () {
        expect(() => create(hotspotExtent: -1), throwsAssertionError);
      });
    });
  }

  test("Each kind is different with the same hotspot.", () {
    expect(
      const DragSelectAutoScroll.accelerating(),
      isNot(const DragSelectAutoScroll.steady()),
    );
  });
}
