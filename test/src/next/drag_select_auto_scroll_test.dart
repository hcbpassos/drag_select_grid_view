import 'package:drag_select_grid_view/src/next/drag_select_auto_scroll.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("Compares by value.", () {
    // Not const, so that equal values aren't the same object.
    final value = DragSelectAutoScroll.steady(hotspotExtent: 10);
    final equal = DragSelectAutoScroll.steady(hotspotExtent: 10);
    expect(value, equal);
    expect(value.hashCode, equal.hashCode);
    expect(value, isNot(DragSelectAutoScroll.steady(hotspotExtent: 11)));
  });

  test("The hotspot is 64 by default.", () {
    expect(const DragSelectAutoScroll.steady().hotspotExtent, 64);
  });

  test("The hotspot can't be negative.", () {
    expect(
      () => DragSelectAutoScroll.steady(hotspotExtent: -1),
      throwsAssertionError,
    );
  });
}
