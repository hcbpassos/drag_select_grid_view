import 'package:drag_select_grid_view/drag_select_grid_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Only imports what apps do, so it doesn't compile if something is missing.
void main() {
  testWidgets("The package exports all that an app needs.", (tester) async {
    final DragSelectController controller =
        DragSelectController(selectedIndexes: {1});
    addTearDown(controller.dispose);

    for (final (tapBehavior, dragBehavior, autoScroll) in const [
      (
        DragSelectTap.toggleWhenSelecting(),
        DragSelectDrag.select(),
        DragSelectAutoScroll.steady(),
      ),
      (
        DragSelectTap.toggle(),
        DragSelectDrag.selectOrUnselect(),
        DragSelectAutoScroll.accelerating(hotspotExtent: 32),
      ),
      (
        DragSelectTap.replace(),
        DragSelectDrag.select(),
        DragSelectAutoScroll.steady(hotspotExtent: 0),
      ),
    ]) {
      const dragTriggers = [
        DragSelectTrigger.longPress(),
        DragSelectTrigger.crossAxis(),
      ];
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              Expanded(
                child: DragSelectView(
                  controller: controller,
                  canSelect: (index) => index != 0,
                  tapBehavior: tapBehavior,
                  dragBehavior: dragBehavior,
                  dragTriggers: dragTriggers,
                  autoScroll: autoScroll,
                  impliesAppBarDismissal: false,
                  child: ListView.builder(
                    itemCount: 3,
                    itemBuilder: (_, i) => DragSelectItem(
                      index: i,
                      builder: (_, isSelected) => Text("list $i $isSelected"),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: DragSelectGridView(
                  controller: controller,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                  ),
                  itemCount: 3,
                  itemBuilder: (_, i, isSelected) =>
                      Text("grid $i $isSelected"),
                ),
              ),
            ],
          ),
        ),
      );
      expect(find.text("list 1 true"), findsOneWidget);
      expect(find.text("grid 1 true"), findsOneWidget);
      expect(find.text("grid 2 false"), findsOneWidget);
    }
  });
}
