import 'package:drag_select_grid_view/src/next/drag_select_tap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Not const, so that equal values aren't the same object.
  List<DragSelectTap> createAll() => [
        DragSelectTap.toggleWhenSelecting(),
        DragSelectTap.toggle(),
        DragSelectTap.replace(),
      ];

  test("Compares by value.", () {
    final all = createAll();
    final again = createAll();

    for (var i = 0; i < all.length; i++) {
      for (var j = 0; j < all.length; j++) {
        expect(all[i] == again[j], i == j, reason: "$i and $j");
      }
      expect(all[i].hashCode, again[i].hashCode);
    }
  });
}
