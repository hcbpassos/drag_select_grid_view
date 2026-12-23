import 'package:drag_select_grid_view/src/next/drag_select_trigger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Not const, so that equal ones aren't the same object.
  // ignore: prefer_const_constructors
  DragSelectTrigger create() => DragSelectTrigger.longPress();

  test("Compares by value.", () {
    expect(create(), isNot(same(create())));
    expect(create(), create());
    expect(create().hashCode, create().hashCode);
    expect(create(), isNot(const DragSelectTrigger.crossAxis()));
  });
}
