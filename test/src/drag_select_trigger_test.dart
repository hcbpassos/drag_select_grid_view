import 'package:drag_select_grid_view/drag_select_grid_view.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final constructors =
      <String, DragSelectTrigger Function({bool onlyWhenSelecting})>{
    "longPress": DragSelectTrigger.longPress,
    "crossAxis": DragSelectTrigger.crossAxis,
  };
  for (final MapEntry(key: name, value: create) in constructors.entries) {
    group("With $name.", () {
      test("Compares by value.", () {
        // Not const, so that equal ones aren't the same object.
        expect(create(), isNot(same(create())));
        expect(create(), create());
        expect(create().hashCode, create().hashCode);
        expect(
          create(onlyWhenSelecting: true),
          create(onlyWhenSelecting: true),
        );
        expect(create(onlyWhenSelecting: true), isNot(create()));
      });

      test("Works at any time by default.", () {
        expect(create().onlyWhenSelecting, isFalse);
      });
    });
  }

  test("Each gesture is different.", () {
    expect(
      const DragSelectTrigger.longPress(),
      isNot(const DragSelectTrigger.crossAxis()),
    );
  });
}
