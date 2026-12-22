import 'package:drag_select_grid_view/drag_select_grid_view.dart';
import 'package:drag_select_grid_view/src/auto_scroll/auto_scroll.dart';
import 'package:drag_select_grid_view/src/drag_select_grid_view/drag_select_grid_view.dart';
import 'package:material_ui/material_ui.dart' hide SelectionChangedCallback;
import 'package:flutter_test/flutter_test.dart';

import '../test_utils.dart';

void main() {
  final gridFinder = find.byType(DragSelectGridView);
  final emptySpaceFinder = find.byKey(const ValueKey('empty-space'));

  final firstItemFinder = find.byKey(const ValueKey('grid-item-0'));
  final lastItemFinder = find.byKey(const ValueKey('grid-item-11'));

  late DragSelectGridViewState dragSelectState;

  late Offset mainAxisItemsDistance;
  late Offset crossAxisItemsDistance;

  /// Creates a [DragSelectGridView] with 4 columns and 3 lines, based on
  /// [screenHeight] and [screenWidth].
  Widget createWidget({
    DragSelectGridViewController? gridController,
    Axis? scrollDirection,
    bool? reverse,
    bool? triggerSelectionOnTap,
  }) {
    return MaterialApp(
      home: Row(
        children: [
          const SizedBox(
            key: ValueKey('empty-space'),
            height: double.infinity,
            width: 10,
          ),
          Expanded(
            child: DragSelectGridView(
              gridController: gridController,
              scrollDirection: scrollDirection ?? Axis.vertical,
              reverse: reverse ?? false,
              itemCount: 12,
              itemBuilder: (_, index, __) => Container(
                key: ValueKey('grid-item-$index'),
              ),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
              ),
              triggerSelectionOnTap: triggerSelectionOnTap ?? false,
            ),
          )
        ],
      ),
    );
  }

  /// Notice that this is not a call to the the native [setUp] function.
  /// I could not use it because I need [WidgetTester] as a parameter to avoid
  /// creating the widget at every single [testWidgets].
  /// I get access to [WidgetTester], but in counterpart I have to call [setUp]
  /// manually at the initialization of every [testWidgets].
  Future<void> setUp(
    WidgetTester tester, {
    DragSelectGridViewController? gridController,
    Axis? scrollDirection,
    bool? reverse,
    bool? triggerSelectionOnTap,
  }) async {
    final widget = createWidget(
      gridController: gridController,
      scrollDirection: scrollDirection,
      reverse: reverse,
      triggerSelectionOnTap: triggerSelectionOnTap,
    );

    await tester.pumpWidget(widget);
    dragSelectState = tester.state(gridFinder);

    final secondItemFinder = find.byKey(const ValueKey('grid-item-1'));
    mainAxisItemsDistance =
        tester.getCenter(secondItemFinder) - tester.getCenter(firstItemFinder);

    final fifthItemFinder = find.byKey(const ValueKey('grid-item-4'));
    crossAxisItemsDistance =
        tester.getCenter(fifthItemFinder) - tester.getCenter(firstItemFinder);
  }

  testWidgets(
    "When DragSelectGridView is created with zero items, "
    "then it renders without errors.",
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DragSelectGridView(
            itemCount: 0,
            itemBuilder: (_, index, __) => Container(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
            ),
          ),
        ),
      );

      expect(find.byType(DragSelectGridView), findsOneWidget);
    },
  );

  testWidgets(
    "When DragSelectGridView is created with a single item, "
    "then tapping it selects it.",
    (tester) async {
      final controller = DragSelectGridViewController();

      await tester.pumpWidget(
        MaterialApp(
          home: DragSelectGridView(
            gridController: controller,
            triggerSelectionOnTap: true,
            itemCount: 1,
            itemBuilder: (_, index, __) => Container(
              key: ValueKey('item-$index'),
            ),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
            ),
          ),
        ),
      );

      final state = tester.state(find.byType(DragSelectGridView))
          as DragSelectGridViewState;

      expect(state.isSelecting, isFalse);

      await tester.tap(
        find.byKey(const ValueKey('item-0')),
        warnIfMissed: false,
      );
      await tester.pump();

      expect(state.isSelecting, isTrue);
      expect(state.selectedIndexes, {0});
    },
  );

  testWidgets(
    "When DragSelectGridView is initiated, "
    "then it starts listening to the controller.",
    (tester) async {
      final controller = DragSelectGridViewController();

      // Initially, the controller is not listened to.
      // ignore: invalid_use_of_protected_member
      expect(controller.hasListeners, isFalse);

      // When DragSelectGridView is initiated,
      await setUp(tester, gridController: controller);

      // then it starts listening to the controller.
      // ignore: invalid_use_of_protected_member
      expect(controller.hasListeners, isTrue);
    },
    skip: false,
  );

  testWidgets(
    "When DragSelectGridView is created without a ScrollController, "
    "then the internally created ScrollController is disposed "
    "when the widget is removed from the tree.",
    (tester) async {
      await setUp(tester);

      // Grab the internally created ScrollController.
      final internalScrollController = dragSelectState.scrollController;

      // Initially, the controller has clients (is attached).
      expect(internalScrollController.hasClients, isTrue);

      // When DragSelectGridView is removed from the tree,
      await tester.pumpWidget(Container());

      // then the internally created ScrollController should be disposed.
      // Adding a listener on a disposed ChangeNotifier throws.
      expect(
        () => internalScrollController.addListener(() {}),
        throwsFlutterError,
      );
    },
  );

  testWidgets(
    "When DragSelectGridView is created with an external ScrollController, "
    "then the external ScrollController is NOT disposed "
    "when the widget is removed from the tree.",
    (tester) async {
      final externalController = ScrollController();

      await tester.pumpWidget(
        MaterialApp(
          home: DragSelectGridView(
            scrollController: externalController,
            itemCount: 12,
            itemBuilder: (_, index, __) => Container(
              key: ValueKey('grid-item-$index'),
            ),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
            ),
          ),
        ),
      );

      // When DragSelectGridView is removed from the tree,
      await tester.pumpWidget(Container());

      // then the external ScrollController should NOT be disposed.
      // We can still safely access it without throwing.
      expect(() => externalController.hasClients, returnsNormally);

      // Clean up.
      externalController.dispose();
    },
  );

  testWidgets(
    "When DragSelectGridView is disposed, "
    "then it stops listening to the controller.",
    (tester) async {
      final controller = DragSelectGridViewController();
      await setUp(tester, gridController: controller);

      // Initially, the controller is listened to.
      // ignore: invalid_use_of_protected_member
      expect(controller.hasListeners, isTrue);

      // When DragSelectGridView is disposed,
      await tester.pumpWidget(Container());

      // then it stops listening to the controller.
      // ignore: invalid_use_of_protected_member
      expect(controller.hasListeners, isFalse);
    },
    skip: false,
  );

  group("Drag-select-grid-view integration tests.", () {
    group("Select by pressing.", () {
      testWidgets(
        "Given that `triggerSelectionOnTap` is false, "
        "when an item of DragSelectGridView is long-pressed down, "
        "then `isSelecting` and `isDragging` become true.",
        (tester) async {
          await setUp(tester);

          // Initially, `isSelecting` and `isDragging` are false.
          expect(dragSelectState.isSelecting, isFalse);
          expect(dragSelectState.isDragging, isFalse);

          // Given that `triggerSelectionOnTap` is false,
          expect(dragSelectState.widget.triggerSelectionOnTap, isFalse);

          // When an item of DragSelectGridView is long-pressed down,
          await longPressDown(tester: tester, finder: gridFinder);
          await tester.pump();

          // then `isSelecting` and `isDragging` become true.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.isDragging, isTrue);
        },
        skip: false,
      );

      testWidgets(
        "Given that `triggerSelectionOnTap` is true, "
        "when an item of DragSelectGridView is tapped, "
        "then `isSelecting` becomes true "
        "and `isDragging` continues false.",
        (tester) async {
          await setUp(tester, triggerSelectionOnTap: true);

          // Initially, `isSelecting` and `isDragging` are false.
          expect(dragSelectState.isSelecting, isFalse);
          expect(dragSelectState.isDragging, isFalse);

          // Given that `triggerSelectionOnTap` is true,
          expect(dragSelectState.widget.triggerSelectionOnTap, isTrue);

          // When an item of DragSelectGridView is tapped,
          await tester.tap(gridFinder);
          await tester.pump();

          // then `isSelecting` becomes true
          expect(dragSelectState.isSelecting, isTrue);

          // and `isDragging` continues false.
          expect(dragSelectState.isDragging, isFalse);
        },
        skip: false,
      );

      testWidgets(
        "Given that an item of DragSelectGridView was long-pressed down, "
        "when the item is long-pressed up, "
        "then `isDragging` becomes false.",
        (tester) async {
          await setUp(tester);

          // Given that an item of DragSelectGridView was long-pressed down,
          final gesture =
              await longPressDown(tester: tester, finder: gridFinder);
          await tester.pump();

          // when the item is long-pressed up,
          await gesture.up();
          await tester.pump();

          // then `isDragging` becomes false.
          expect(dragSelectState.isDragging, isFalse);
        },
        skip: false,
      );

      testWidgets(
        "When an empty space of DragSelectGridView is long-pressed, "
        "then `isDragging` doesn't change.",
        (tester) async {
          await setUp(tester);

          // Initially, `isDragging` is false.
          expect(dragSelectState.isDragging, isFalse);

          // When an empty space of DragSelectGridView is long-pressed.
          await tester.longPress(emptySpaceFinder, warnIfMissed: false);
          await tester.pump();

          // then `isDragging` doesn't change.
          expect(dragSelectState.isDragging, isFalse);
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the first item of the grid is UNSELECTED, "
        ""
        "when the first item of the grid is long-pressed, "
        ""
        "then the item gets selected, "
        "and we get notified about selection change.",
        (tester) async {
          var selectionChangeCount = 0;

          final gridController = DragSelectGridViewController()
            ..addListener(() => selectionChangeCount++);

          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester, gridController: gridController);

          // and that the first item of the grid is UNSELECTED,
          expect(dragSelectState.selectedIndexes, <int>{});

          // when the first item of the grid is long-pressed,
          await tester.longPress(firstItemFinder, warnIfMissed: false);
          await tester.pump();

          // then the item gets selected.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {0});

          // and we get notified about selection change.
          expect(selectionChangeCount, 1);
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the first item of the grid is UNSELECTED, "
        ""
        "when the first item of the grid is tapped, "
        ""
        "then the item stills UNSELECTED.",
        (tester) async {
          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester);

          // and that the first item of the grid is UNSELECTED,
          expect(dragSelectState.selectedIndexes, <int>{});

          // when the first item of the grid is tapped,
          await tester.tap(firstItemFinder, warnIfMissed: false);
          await tester.pump();

          // then the item stills UNSELECTED.
          expect(dragSelectState.isSelecting, isFalse);
          expect(dragSelectState.selectedIndexes, <int>{});
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the first item of the grid is selected, "
        ""
        "when the first item is long-pressed, "
        ""
        "then the item stills selected.",
        (tester) async {
          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester);

          // and that the first item of the grid is selected,
          await tester.longPress(firstItemFinder, warnIfMissed: false);
          await tester.pump();

          // when the first item is long-pressed,
          await tester.longPress(firstItemFinder, warnIfMissed: false);
          await tester.pump();

          // then the item stills selected.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {0});
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the first item of the grid is selected, "
        ""
        "when the item is tapped, "
        ""
        "then the item gets UNSELECTED.",
        (tester) async {
          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester);

          // and that the first item of the grid is selected,
          await tester.longPress(firstItemFinder, warnIfMissed: false);
          await tester.pump();

          // when the item is tapped,
          await tester.tap(firstItemFinder, warnIfMissed: false);
          await tester.pump();

          // then the item stills selected.
          expect(dragSelectState.isSelecting, isFalse);
          expect(dragSelectState.selectedIndexes, <int>{});
        },
        skip: false,
      );
    });

    group("Select by dragging forward.", () {
      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the first item was long-pressed and selected, "
        ""
        "when dragging to the second item (at the right), "
        ""
        "then the second item gets selected, "
        "and the first item stills selected, "
        "and we get notified about selection changes.",
        (tester) async {
          var selectionChangeCount = 0;

          final gridController = DragSelectGridViewController()
            ..addListener(() => selectionChangeCount++);

          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester, gridController: gridController);

          // and that the first item was long-pressed and selected,
          var gesture = await longPressDown(
            tester: tester,
            finder: firstItemFinder,
          );
          await tester.pump();

          // when dragging to the second item (at the right),
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: mainAxisItemsDistance,
          );
          await gesture.up();
          await tester.pump();

          // then the second item gets selected,
          // and the first item stills selected.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {0, 1});

          // and we get notified about selection changes.
          expect(selectionChangeCount, 2);
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the first item was long-pressed and selected, "
        "and that the second item was selected by dragging, "
        ""
        "when dragging back to the first item, "
        ""
        "then the second item gets UNSELECTED, "
        "and the first item stills selected.",
        (tester) async {
          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester);

          // and that the first item was long-pressed and selected,
          var gesture = await longPressDown(
            tester: tester,
            finder: firstItemFinder,
          );
          await tester.pump();

          // and that the second item was selected by dragging,
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: mainAxisItemsDistance,
          );
          await tester.pump();

          // when dragging back to the first item,
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: -mainAxisItemsDistance,
          );
          await gesture.up();
          await tester.pump();

          // then the second item gets UNSELECTED,
          // and the first item stills selected.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {0});
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the first item was long-pressed and selected, "
        ""
        "when dragging to the third item, passing through the second item, "
        ""
        "then the second and the third item get selected, "
        "and the first item stills selected.",
        (tester) async {
          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester);

          // and that the first item was long-pressed and selected,
          var gesture = await longPressDown(
            tester: tester,
            finder: firstItemFinder,
          );
          await tester.pump();

          // when dragging to the third item, passing through the second item,

          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: mainAxisItemsDistance,
          );
          await tester.pump();

          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: mainAxisItemsDistance,
          );
          await gesture.up();
          await tester.pump();

          // then the second and the third item get selected,
          // and the first item stills selected.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {0, 1, 2});
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the first item was long-pressed and selected, "
        "and that the second and third items were selected by dragging, "
        ""
        "when dragging back to the first item, "
        "passing through the second item, "
        ""
        "then the third and the second item get UNSELECTED, "
        "and the first item stills selected.",
        (tester) async {
          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester);

          // and that the first item was long-pressed and selected,
          var gesture = await longPressDown(
            tester: tester,
            finder: firstItemFinder,
          );
          await tester.pump();

          // and that the second and third items were selected by dragging,
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: mainAxisItemsDistance * 2,
          );
          await tester.pump();

          // when dragging back to the first item,
          // passing through the second item,

          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: -mainAxisItemsDistance,
          );
          await tester.pump();

          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: -mainAxisItemsDistance,
          );
          await gesture.up();
          await tester.pump();

          // then the third and the second item get UNSELECTED,
          // and the first item stills selected.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {0});
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the first item was long-pressed and selected, "
        ""
        "when dragging to the fifth item (at the bottom), "
        ""
        "then all items from the second to the fifth get selected, "
        "and the first item stills selected.",
        (tester) async {
          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester);

          // and that the first item was long-pressed and selected,
          var gesture = await longPressDown(
            tester: tester,
            finder: firstItemFinder,
          );
          await tester.pump();

          // when dragging to the fifth item (at the bottom),
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: crossAxisItemsDistance,
          );
          await gesture.up();
          await tester.pump();

          // then all items from the second to the fifth get selected,
          // and the first item stills selected.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {0, 1, 2, 3, 4});
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the first item was long-pressed and selected, "
        "and that all items from the second to the fifth "
        "were selected by dragging, "
        ""
        "when dragging back to the first item, "
        ""
        "then all items from the fifth to the second get UNSELECTED, "
        "and the first item stills selected.",
        (tester) async {
          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester);

          // and that the first item was long-pressed and selected,
          var gesture = await longPressDown(
            tester: tester,
            finder: firstItemFinder,
          );
          await tester.pump();

          // and that all items from the second to the fifth
          // were selected by dragging,
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: crossAxisItemsDistance,
          );
          await tester.pump();

          // when dragging back to the first item,
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: -crossAxisItemsDistance,
          );
          await gesture.up();
          await tester.pump();

          // then all items from the fifth to the second get UNSELECTED,
          // and the first item stills selected.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {0});
        },
        skip: false,
      );

      testWidgets(
        "When directly modifying the set of selected indexes "
        "of the grid-state, "
        "then and UnsupportedError is thrown, "
        "and the modifications are not materialized.",
        (tester) async {
          await setUp(tester);

          // When directly modifying the set of selected indexes
          // of the grid-state,
          // then and UnsupportedError is thrown,
          expect(
            () => dragSelectState.selectedIndexes.add(5),
            throwsUnsupportedError,
          );

          // and the modifications are not materialized.
          expect(dragSelectState.selectedIndexes, <int>{});
        },
        skip: false,
      );

      testWidgets(
        "Given that the first, third and fifth items are selected, "
        "and that the second item was long-pressed, "
        "and that the third and fourth items were dragged by, "
        ""
        "when dragging back to the second item, "
        ""
        "then the fourth item gets UNSELECTED, "
        "and the third item stills selected, as before the drag.",
        (tester) async {
          // Given that the first, third and fifth items are selected,
          final controller = DragSelectGridViewController(
            Selection(const {0, 2, 4}),
          );
          addTearDown(controller.dispose);
          await setUp(tester, gridController: controller);

          // and that the second item was long-pressed,
          var gesture = await longPressDown(
            tester: tester,
            finder: find.byKey(const ValueKey('grid-item-1')),
          );
          await tester.pump();

          // and that the third and fourth items were dragged by,
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: mainAxisItemsDistance * 2,
          );
          await tester.pump();
          expect(dragSelectState.selectedIndexes, {0, 1, 2, 3, 4});

          // when dragging back to the second item,
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: -mainAxisItemsDistance * 2,
          );
          await gesture.up();
          await tester.pump();

          // then the fourth item gets UNSELECTED,
          // and the third item stills selected, as before the drag.
          expect(dragSelectState.selectedIndexes, {0, 1, 2, 4});
          expect(controller.value, Selection(const {0, 1, 2, 4}));
        },
        skip: false,
      );
    });

    group("Select by dragging backward.", () {
      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the last item was long-pressed and selected, "
        ""
        "when dragging to the second to last item (at the left), "
        ""
        "then the second to last item gets selected, "
        "and the last item stills selected, "
        "and we get notified about selection changes.",
        (tester) async {
          var selectionChangeCount = 0;

          final gridController = DragSelectGridViewController()
            ..addListener(() => selectionChangeCount++);

          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester, gridController: gridController);

          // and that the last item was long-pressed and selected,
          var gesture = await longPressDown(
            tester: tester,
            finder: lastItemFinder,
          );
          await tester.pump();

          // when dragging to the second to last item (at the left),
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: -mainAxisItemsDistance,
          );
          await gesture.up();
          await tester.pump();

          // then the second to last item gets selected,
          // and the last item stills selected.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {10, 11});

          // and we get notified about selection changes.
          expect(selectionChangeCount, 2);
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the last item was long-pressed and selected, "
        "and that the second to last item was selected by dragging, "
        ""
        "when dragging back to the last item, "
        ""
        "then the second to last item gets UNSELECTED, "
        "and the last item stills selected.",
        (tester) async {
          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester);

          // and that the last item was long-pressed and selected,
          var gesture = await longPressDown(
            tester: tester,
            finder: lastItemFinder,
          );
          await tester.pump();

          // and that the second to last item was selected by dragging,
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: -mainAxisItemsDistance,
          );
          await tester.pump();

          // when dragging back to the last item,
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: mainAxisItemsDistance,
          );
          await gesture.up();
          await tester.pump();

          // then the second to last item gets UNSELECTED,
          // and the last item stills selected.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {11});
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the last item was long-pressed and selected, "
        ""
        "when dragging to the third to last item, "
        "passing through the second to last item, "
        ""
        "then the second to last and the third to last item get selected, "
        "and the last item stills selected.",
        (tester) async {
          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester);

          // and that the last item was long-pressed and selected,
          var gesture =
              await longPressDown(tester: tester, finder: lastItemFinder);
          await tester.pump();

          // when dragging to the third to last item,
          // passing through the second to last item,

          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: -mainAxisItemsDistance,
          );
          await tester.pump();

          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: -mainAxisItemsDistance,
          );
          await gesture.up();
          await tester.pump();

          // then the second to last and the third to last item get selected,
          // and the last item stills selected.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {9, 10, 11});
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the last item was long-pressed and selected, "
        "and that the second to last and third to last item "
        "were selected by dragging, "
        ""
        "when dragging back to the last item, "
        "passing through the second to last item, "
        ""
        "then the third to last and the second to last item get UNSELECTED, "
        "and the last item stills selected.",
        (tester) async {
          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester);

          // and that the last item was long-pressed and selected,
          var gesture = await longPressDown(
            tester: tester,
            finder: lastItemFinder,
          );
          await tester.pump();

          // and that the second to last and third to last item
          // were selected by dragging,

          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: -mainAxisItemsDistance * 2,
          );
          await tester.pump();

          // when dragging back to the last item,
          // passing through the second to last item,

          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: mainAxisItemsDistance,
          );
          await tester.pump();

          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: mainAxisItemsDistance,
          );
          await gesture.up();
          await tester.pump();

          // then the third to last and the second to last item get UNSELECTED,
          // and the last item stills selected.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {11});
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the last item was long-pressed and selected, "
        ""
        "when dragging to the fifth to last item (at the top), "
        ""
        "then all items from the second to last to the fifth to last "
        "get selected, "
        "and the last item stills selected.",
        (tester) async {
          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester);

          // and that the last item was long-pressed and selected,
          var gesture = await longPressDown(
            tester: tester,
            finder: lastItemFinder,
          );
          await tester.pump();

          // when dragging to the fifth to last item (at the top),
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: -crossAxisItemsDistance,
          );
          await gesture.up();
          await tester.pump();

          // then all items from the second to last to the fifth to last
          // get selected,
          // and the last item stills selected.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {7, 8, 9, 10, 11});
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the last item was long-pressed and selected, "
        "and that all items from the second to last to the fifth to last "
        "were selected by dragging, "
        ""
        "when dragging back to the last item, "
        ""
        "then all items from the fifth to last to the second to last "
        "get UNSELECTED, "
        "and the last item stills selected.",
        (tester) async {
          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester);

          // and that the last item was long-pressed and selected,
          var gesture = await longPressDown(
            tester: tester,
            finder: lastItemFinder,
          );
          await tester.pump();

          // and that all items from the second to last to the fifth to last
          // were selected by dragging,
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: -crossAxisItemsDistance,
          );
          await tester.pump();

          // when dragging back to the last item,
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: crossAxisItemsDistance,
          );
          await gesture.up();
          await tester.pump();

          // then all items from the fifth to last to the second to last
          // get UNSELECTED,
          // and the last item stills selected.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {11});
        },
        skip: false,
      );
    });

    group('Selecting through grid-controller.', () {
      testWidgets(
        "When selecting the items 0 and 1 through the grid-controller, "
        "then the items 0 and 1 get selected in the grid-state.",
        (tester) async {
          final gridController = DragSelectGridViewController();
          await setUp(tester, gridController: gridController);

          // When selecting the items 0 and 1 through the grid-controller,
          gridController.value = Selection(const {0, 1});
          await tester.pump();

          // then the items 0 and 1 get selected in the grid-state.
          expect(dragSelectState.isDragging, isFalse);
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {0, 1});
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has 4 columns and 3 lines, "
        "and that the first item was long-pressed and selected, "
        "and that the second item was selected by dragging, "
        ""
        "when selecting the items 2 and 3 through the grid-controller, "
        ""
        "then the drag gets interrupted, "
        "then the items 0 and 1 get UNSELECTED in the grid-state, "
        "and the items 2 and 3 get selected in the grid-state.",
        (tester) async {
          final gridController = DragSelectGridViewController();

          // Given that the grid has 4 columns and 3 lines,
          await setUp(tester, gridController: gridController);

          // and that the first item was long-pressed and selected,
          var gesture = await longPressDown(
            tester: tester,
            finder: firstItemFinder,
          );
          await tester.pump();

          // and that the second item was selected by dragging,
          gesture = await dragDown(
            tester: tester,
            previousGesture: gesture,
            offset: mainAxisItemsDistance,
          );
          await tester.pump();

          // when selecting the items 2 and 3 through the grid-controller,
          expect(dragSelectState.isDragging, isTrue);
          gridController.value = Selection(const {2, 3});
          await tester.pump();

          // then the drag gets interrupted,
          // then the items 0 and 1 get UNSELECTED in the grid-state,
          // and the items 2 and 3 get selected in the grid-state."
          expect(dragSelectState.isDragging, isFalse);
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {2, 3});
        },
        skip: false,
      );

      testWidgets(
        "When creating a grid with pre-selected items, "
        "then the pre-selected items get selected in the grid-state, "
        "and LocalHistory entry is created.",
        (tester) async {
          // When creating a grid with pre-selected items,
          final gridController =
              DragSelectGridViewController(Selection(const {0, 1}));
          await setUp(tester, gridController: gridController);

          // then the pre-selected items get selected in the grid-state,
          expect(dragSelectState.isDragging, isFalse);
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {0, 1});

          // and LocalHistory entry is created.
          final route = ModalRoute.of(tester.element(gridFinder));
          expect(route!.canPop, isTrue);
        },
        skip: false,
      );

      testWidgets(
        "Given a grid with a gridController, "
        "and selection is already active, "
        "when the user updates the selection controller, "
        "then the grid-state is updated accordingly.",
        (tester) async {
          // Given a grid with a gridController
          final gridController = DragSelectGridViewController(
            Selection(const {0}),
          );
          await setUp(tester, gridController: gridController);

          // and selection is already active
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {0});

          // when the user updates the selection controller,
          gridController.value = Selection(const {1, 3});
          await tester.pumpAndSettle();

          // then the grid-state is updated accordingly.
          expect(dragSelectState.isSelecting, isTrue);
          expect(dragSelectState.selectedIndexes, {1, 3});
          expect(dragSelectState.selectedIndexes, isNot(contains(0)));
          expect(dragSelectState.selectedIndexes, contains(1));
          expect(dragSelectState.selectedIndexes, contains(3));
        },
      );
    });

    group("Replacing the grid-controller.", () {
      testWidgets(
        "Given a grid created with controller A, "
        "when it's rebuilt with controller B, "
        "then the grid shows B's selection, "
        "and follows B's changes.",
        (tester) async {
          // Given a grid created with controller A,
          final controllerA = DragSelectGridViewController(
            Selection(const {0}),
          );
          final controllerB = DragSelectGridViewController(
            Selection(const {1}),
          );
          addTearDown(controllerA.dispose);
          addTearDown(controllerB.dispose);
          await setUp(tester, gridController: controllerA);
          expect(dragSelectState.selectedIndexes, {0});

          // when it's rebuilt with controller B,
          await tester.pumpWidget(createWidget(gridController: controllerB));

          // then the grid shows B's selection,
          expect(tester.state(gridFinder), same(dragSelectState));
          expect(dragSelectState.selectedIndexes, {1});

          // and follows B's changes.
          controllerB.value = Selection(const {2, 3});
          await tester.pump();
          expect(dragSelectState.selectedIndexes, {2, 3});
        },
      );

      testWidgets(
        "Given a grid created with controller A, "
        "and rebuilt with controller B, "
        "when the grid is removed, "
        "then it no longer listens to either controller.",
        (tester) async {
          // Given a grid created with controller A,
          final controllerA = DragSelectGridViewController();
          final controllerB = DragSelectGridViewController();
          addTearDown(controllerA.dispose);
          addTearDown(controllerB.dispose);
          await setUp(tester, gridController: controllerA);

          // and rebuilt with controller B,
          await tester.pumpWidget(createWidget(gridController: controllerB));

          // when the grid is removed,
          await tester.pumpWidget(const SizedBox());

          // then it no longer listens to either controller.
          // ignore: invalid_use_of_protected_member
          expect(controllerA.hasListeners, isFalse);
          // ignore: invalid_use_of_protected_member
          expect(controllerB.hasListeners, isFalse);
        },
      );

      testWidgets(
        "Given a grid created without a controller, "
        "when it's rebuilt with a controller that has a selection, "
        "then the grid shows that selection, "
        "and the user's taps reach the controller.",
        (tester) async {
          // Given a grid created without a controller,
          final gridController = DragSelectGridViewController(
            Selection(const {0}),
          );
          addTearDown(gridController.dispose);
          await setUp(tester);
          expect(dragSelectState.isSelecting, isFalse);

          // when it's rebuilt with a controller that has a selection,
          await tester.pumpWidget(createWidget(gridController: gridController));

          // then the grid shows that selection,
          expect(dragSelectState.selectedIndexes, {0});

          // and the user's taps reach the controller.
          await tester.tap(find.byKey(const ValueKey('grid-item-1')));
          await tester.pump();
          expect(gridController.value.selectedIndexes, {0, 1});
        },
      );
    });

    group("Local history.", () {
      testWidgets(
        "Given that the grid has an item selected, "
        "when trying to pop the route, "
        "then the item gets UNSELECTED.",
        (tester) async {
          await setUp(tester);

          // Given that the grid has an item selected,
          await tester.longPress(firstItemFinder, warnIfMissed: false);
          await tester.pump();

          // when trying to pop the route,
          await tester.binding.handlePopRoute();

          // then the item gets UNSELECTED.
          expect(dragSelectState.isSelecting, isFalse);
          expect(dragSelectState.selectedIndexes, <int>{});
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has an item selected, "
        "when clearing the selection through the controller, "
        "then the widget removes the local history entry.",
        (tester) async {
          final controller = DragSelectGridViewController();
          await setUp(tester, gridController: controller);

          // Given that the grid has an item selected,
          await tester.longPress(firstItemFinder, warnIfMissed: false);
          await tester.pump();

          // when clearing the selection through the controller,
          controller.clear();

          // then the widget removes the local history entry.
          final route = ModalRoute.of(dragSelectState.context);
          expect(route!.willHandlePopInternally, isFalse);
        },
        skip: false,
      );

      testWidgets(
        "Given that the grid has an item selected, "
        "when the grid is removed from the tree, "
        "then the widget removes the local history entry, "
        "and the next back press pops the route.",
        (tester) async {
          final controller = DragSelectGridViewController();
          addTearDown(controller.dispose);
          var showGrid = true;
          late StateSetter setShowGrid;

          await tester.pumpWidget(
            const MaterialApp(home: Text('home')),
          );
          final navigator =
              tester.state<NavigatorState>(find.byType(Navigator));
          navigator.push(
            MaterialPageRoute<void>(
              builder: (_) => StatefulBuilder(
                builder: (context, setState) {
                  setShowGrid = setState;
                  if (!showGrid) return const Text('no grid');
                  return DragSelectGridView(
                    gridController: controller,
                    itemCount: 12,
                    itemBuilder: (_, index, __) => Container(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                    ),
                  );
                },
              ),
            ),
          );
          await tester.pumpAndSettle();
          final route = ModalRoute.of(tester.element(gridFinder))!;

          // Given that the grid has an item selected,
          controller.value = Selection(const {0});
          await tester.pump();
          expect(route.willHandlePopInternally, isTrue);

          // when the grid is removed from the tree,
          setShowGrid(() => showGrid = false);
          await tester.pump();

          // then the widget removes the local history entry,
          expect(route.willHandlePopInternally, isFalse);

          // and the next back press pops the route.
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('no grid'), findsNothing);
          expect(find.text('home'), findsOneWidget);
        },
        skip: false,
      );
    });
  });

  group("Dragging to empty space in partial last row.", () {
    late DragSelectGridViewState partialRowState;
    late Offset partialRowMainAxisDist;
    late Offset partialRowCrossAxisDist;

    /// Creates a [DragSelectGridView] with 4 columns and 10 items,
    /// resulting in 2 full rows and 1 partial row with 2 items.
    Future<void> setUpPartialRow(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DragSelectGridView(
            itemCount: 10,
            itemBuilder: (_, index, __) => Container(
              key: ValueKey('grid-item-$index'),
            ),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
            ),
          ),
        ),
      );

      partialRowState = tester.state(gridFinder);

      final firstItem = find.byKey(const ValueKey('grid-item-0'));
      final secondItem = find.byKey(const ValueKey('grid-item-1'));
      final fifthItem = find.byKey(const ValueKey('grid-item-4'));

      partialRowMainAxisDist =
          tester.getCenter(secondItem) - tester.getCenter(firstItem);
      partialRowCrossAxisDist =
          tester.getCenter(fifthItem) - tester.getCenter(firstItem);
    }

    testWidgets(
      "Given a grid with 10 items in 4 columns (partial last row), "
      "and the first item was long-pressed, "
      ""
      "when dragging to the empty space in the last row, "
      ""
      "then all items get selected.",
      (tester) async {
        await setUpPartialRow(tester);

        final firstItem = find.byKey(const ValueKey('grid-item-0'));
        final lastItem = find.byKey(const ValueKey('grid-item-9'));

        // Long-press the first item.
        var gesture = await longPressDown(
          tester: tester,
          finder: firstItem,
        );
        await tester.pump();

        // Drag to the empty space (one cell to the right of the last item).
        final emptySpacePos =
            tester.getCenter(lastItem) + partialRowMainAxisDist;
        final offset = emptySpacePos - tester.getCenter(firstItem);

        gesture = await dragDown(
          tester: tester,
          previousGesture: gesture,
          offset: offset,
        );
        await gesture.up();
        await tester.pump();

        expect(partialRowState.isSelecting, isTrue);
        expect(
          partialRowState.selectedIndexes,
          {0, 1, 2, 3, 4, 5, 6, 7, 8, 9},
        );
      },
      skip: false,
    );

    testWidgets(
      "Given a grid with 10 items in 4 columns (partial last row), "
      "and the first item in the last row was long-pressed, "
      ""
      "when dragging to the empty space in the last row, "
      ""
      "then the remaining item in the last row gets selected.",
      (tester) async {
        await setUpPartialRow(tester);

        final item8 = find.byKey(const ValueKey('grid-item-8'));

        // Long-press item 8 (first in the last row).
        var gesture = await longPressDown(
          tester: tester,
          finder: item8,
        );
        await tester.pump();

        // Drag to the empty space (two cells to the right of item 8,
        // which is past item 9).
        gesture = await dragDown(
          tester: tester,
          previousGesture: gesture,
          offset: partialRowMainAxisDist * 2,
        );
        await gesture.up();
        await tester.pump();

        expect(partialRowState.isSelecting, isTrue);
        expect(partialRowState.selectedIndexes, {8, 9});
      },
      skip: false,
    );

    testWidgets(
      "Given a grid with 10 items in 4 columns (partial last row), "
      "and the first item was long-pressed, "
      ""
      "when dragging below all items, "
      ""
      "then all items get selected.",
      (tester) async {
        await setUpPartialRow(tester);

        final firstItem = find.byKey(const ValueKey('grid-item-0'));

        // Long-press the first item.
        var gesture = await longPressDown(
          tester: tester,
          finder: firstItem,
        );
        await tester.pump();

        // Drag below all items (3 rows down + extra).
        gesture = await dragDown(
          tester: tester,
          previousGesture: gesture,
          offset: partialRowCrossAxisDist * 3,
        );
        await gesture.up();
        await tester.pump();

        expect(partialRowState.isSelecting, isTrue);
        expect(
          partialRowState.selectedIndexes,
          {0, 1, 2, 3, 4, 5, 6, 7, 8, 9},
        );
      },
      skip: false,
    );

    testWidgets(
      "Given a grid with 10 items in 4 columns (partial last row), "
      "and the last item was long-pressed, "
      ""
      "when dragging above all items, "
      ""
      "then all items get selected.",
      (tester) async {
        await setUpPartialRow(tester);

        final lastItem = find.byKey(const ValueKey('grid-item-9'));
        final firstItem = find.byKey(const ValueKey('grid-item-0'));

        // Long-press the last item.
        var gesture = await longPressDown(
          tester: tester,
          finder: lastItem,
        );
        await tester.pump();

        // Drag above all items (from last item to above the first item).
        final offset = tester.getCenter(firstItem) -
            tester.getCenter(lastItem) -
            partialRowCrossAxisDist;

        gesture = await dragDown(
          tester: tester,
          previousGesture: gesture,
          offset: offset,
        );
        await gesture.up();
        await tester.pump();

        expect(partialRowState.isSelecting, isTrue);
        expect(
          partialRowState.selectedIndexes,
          {0, 1, 2, 3, 4, 5, 6, 7, 8, 9},
        );
      },
      skip: false,
    );
  });

  group("Dragging to empty space along the grid's axes.", () {
    final item0 = find.byKey(const ValueKey('grid-item-0'));

    /// Creates a [DragSelectGridView] with 10 items, 4 per line across the
    /// main axis, so the last line holds only items 8 and 9.
    Future<DragSelectGridViewState> setUpGrid(
      WidgetTester tester, {
      Axis scrollDirection = Axis.vertical,
      bool reverse = false,
      TextDirection textDirection = TextDirection.ltr,
      double spacing = 0,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: textDirection,
            child: DragSelectGridView(
              itemCount: 10,
              scrollDirection: scrollDirection,
              reverse: reverse,
              itemBuilder: (_, index, __) => Container(
                key: ValueKey('grid-item-$index'),
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: spacing,
                crossAxisSpacing: spacing,
              ),
            ),
          ),
        ),
      );
      return tester.state(gridFinder);
    }

    /// Long-presses item 0, drags to [target] and lifts the finger.
    Future<void> dragFromItem0To(WidgetTester tester, Offset target) async {
      final gesture = await longPressDown(tester: tester, finder: item0);
      await tester.pump();
      await dragDown(
        tester: tester,
        previousGesture: gesture,
        offset: target - tester.getCenter(item0),
      );
      await gesture.up();
      await tester.pump();
    }

    Rect itemRect(WidgetTester tester, int index) =>
        tester.getRect(find.byKey(ValueKey('grid-item-$index')));

    testWidgets(
      "Given a horizontal grid with spacing, "
      "and the first item was long-pressed, "
      ""
      "when dragging to the gap between items 2 and 3 in the first column, "
      ""
      "then no item past item 2 gets selected.",
      (tester) async {
        final state = await setUpGrid(
          tester,
          scrollDirection: Axis.horizontal,
          spacing: 20,
        );

        final gap = Offset(
          itemRect(tester, 2).center.dx,
          (itemRect(tester, 2).bottom + itemRect(tester, 3).top) / 2,
        );
        await dragFromItem0To(tester, gap);

        expect(state.isSelecting, isTrue);
        expect(state.selectedIndexes, contains(0));
        expect(state.selectedIndexes, everyElement(lessThanOrEqualTo(2)));
      },
    );

    testWidgets(
      "Given a horizontal grid, "
      "and the first item was long-pressed, "
      ""
      "when dragging right of the last column, level with the first row, "
      ""
      "then all items get selected.",
      (tester) async {
        final state = await setUpGrid(tester, scrollDirection: Axis.horizontal);

        final lastItem = itemRect(tester, 9);
        final target = Offset(
          lastItem.right + lastItem.width / 2,
          itemRect(tester, 0).center.dy,
        );
        await dragFromItem0To(tester, target);

        expect(state.selectedIndexes, {0, 1, 2, 3, 4, 5, 6, 7, 8, 9});
      },
    );

    testWidgets(
      "Given a horizontal grid, "
      "and the first item was long-pressed, "
      ""
      "when dragging below the last item, in the last column, "
      ""
      "then all items get selected.",
      (tester) async {
        final state = await setUpGrid(tester, scrollDirection: Axis.horizontal);

        final lastItem = itemRect(tester, 9);
        await dragFromItem0To(
          tester,
          lastItem.center + Offset(0, lastItem.height),
        );

        expect(state.selectedIndexes, {0, 1, 2, 3, 4, 5, 6, 7, 8, 9});
      },
    );

    testWidgets(
      "Given a right-to-left horizontal grid, "
      "and the first item was long-pressed, "
      ""
      "when dragging left of the last column, level with the first row, "
      ""
      "then all items get selected.",
      (tester) async {
        final state = await setUpGrid(
          tester,
          scrollDirection: Axis.horizontal,
          textDirection: TextDirection.rtl,
        );

        final lastItem = itemRect(tester, 9);
        final target = Offset(
          lastItem.left - lastItem.width / 2,
          itemRect(tester, 0).center.dy,
        );
        await dragFromItem0To(tester, target);

        expect(state.selectedIndexes, {0, 1, 2, 3, 4, 5, 6, 7, 8, 9});
      },
    );

    testWidgets(
      "Given a right-to-left vertical grid, "
      "and the first item was long-pressed, "
      ""
      "when dragging to the empty space left of the last item, "
      ""
      "then all items get selected.",
      (tester) async {
        final state = await setUpGrid(
          tester,
          textDirection: TextDirection.rtl,
        );

        final lastItem = itemRect(tester, 9);
        await dragFromItem0To(
          tester,
          lastItem.center - Offset(lastItem.width, 0),
        );

        expect(state.selectedIndexes, {0, 1, 2, 3, 4, 5, 6, 7, 8, 9});
      },
    );

    testWidgets(
      "Given a reversed vertical grid, "
      "and the first item was long-pressed, "
      ""
      "when dragging above all items, "
      ""
      "then all items get selected.",
      (tester) async {
        final state = await setUpGrid(tester, reverse: true);

        final lastItem = itemRect(tester, 9);
        await dragFromItem0To(
          tester,
          lastItem.center - Offset(0, lastItem.height),
        );

        expect(state.selectedIndexes, {0, 1, 2, 3, 4, 5, 6, 7, 8, 9});
      },
    );
  });

  group("Horizontal auto-scrolling integration tests.", () {
    testWidgets(
      "Given a horizontal scroll direction, "
      "when there's a long-press and drag to the left-hotspot, "
      "then backward auto-scroll is triggered.",
      (tester) async {
        await setUp(tester, scrollDirection: Axis.horizontal);

        expect(dragSelectState.autoScroll, AutoScroll.stopped());

        await longPressDownAndDrag(
          tester: tester,
          finder: gridFinder,
          offset: Offset(-(dragSelectState.context.size!.width / 2) + 1, 0),
        );
        await tester.pump();

        expect(
          dragSelectState.autoScroll.direction,
          AutoScrollDirection.backward,
        );
      },
      skip: false,
    );

    testWidgets(
      "Given a horizontal scroll direction and reversed, "
      "when there's a long-press and drag to the left-hotspot, "
      "then forward auto-scroll is triggered.",
      (tester) async {
        await setUp(
          tester,
          scrollDirection: Axis.horizontal,
          reverse: true,
        );

        await longPressDownAndDrag(
          tester: tester,
          finder: gridFinder,
          offset: Offset(-(dragSelectState.context.size!.width / 2) + 1, 0),
        );
        await tester.pump();

        expect(
          dragSelectState.autoScroll.direction,
          AutoScrollDirection.forward,
        );
      },
      skip: false,
    );

    testWidgets(
      "Given a horizontal scroll direction, "
      "when there's a long-press and drag to the right-hotspot, "
      "then forward auto-scroll is triggered.",
      (tester) async {
        await setUp(tester, scrollDirection: Axis.horizontal);

        await longPressDownAndDrag(
          tester: tester,
          finder: gridFinder,
          offset: Offset(dragSelectState.context.size!.width / 2, 0),
        );
        await tester.pump();

        expect(
          dragSelectState.autoScroll.direction,
          AutoScrollDirection.forward,
        );
      },
      skip: false,
    );

    testWidgets(
      "Given a horizontal scroll direction and reversed, "
      "when there's a long-press and drag to the right-hotspot, "
      "then backward auto-scroll is triggered.",
      (tester) async {
        await setUp(
          tester,
          scrollDirection: Axis.horizontal,
          reverse: true,
        );

        await longPressDownAndDrag(
          tester: tester,
          finder: gridFinder,
          offset: Offset(dragSelectState.context.size!.width / 2, 0),
        );
        await tester.pump();

        expect(
          dragSelectState.autoScroll.direction,
          AutoScrollDirection.backward,
        );
      },
      skip: false,
    );

    testWidgets(
      "Given a horizontal scroll direction, "
      "given that there were a long-press and drag to the left-hotspot, "
      "when the long-press is released, "
      "then the auto-scroll is disabled with `AutoScrollDirection.backward` "
      "and stop-event unconsumed.",
      (tester) async {
        await setUp(tester, scrollDirection: Axis.horizontal);

        final gesture = await longPressDownAndDrag(
          tester: tester,
          finder: gridFinder,
          offset: Offset(-(dragSelectState.context.size!.width / 2) + 1, 0),
        );
        await tester.pump();
        expect(
          dragSelectState.autoScroll.direction,
          AutoScrollDirection.backward,
        );

        await gesture.up();
        await tester.pump();

        expect(
          dragSelectState.autoScroll,
          AutoScroll.stopped(direction: AutoScrollDirection.backward),
        );
      },
      skip: false,
    );

    testWidgets(
      "Given a horizontal scroll direction, "
      "given that there were a long-press and drag to the right-hotspot, "
      "when dragged out of the right-hotspot, "
      "then the auto-scroll is disabled with `AutoScrollDirection.forward` "
      "and stop-event unconsumed.",
      (tester) async {
        await setUp(tester, scrollDirection: Axis.horizontal);

        final gesture = await longPressDownAndDrag(
          tester: tester,
          finder: gridFinder,
          offset: Offset(dragSelectState.context.size!.width / 2, 0),
        );
        await tester.pump();
        expect(
          dragSelectState.autoScroll.direction,
          AutoScrollDirection.forward,
        );

        await gesture.moveTo(tester.getCenter(gridFinder));
        await tester.pump();

        expect(
          dragSelectState.autoScroll,
          AutoScroll.stopped(direction: AutoScrollDirection.forward),
        );
      },
      skip: false,
    );
  });

  group("Auto-scrolling integration tests.", () {
    testWidgets(
      "When there's a long-press and drag to the upper-hotspot, "
      "then backward auto-scroll is triggered.",
      (tester) async {
        await setUp(tester);

        // Initially, autoScroll is stopped.
        expect(dragSelectState.autoScroll, AutoScroll.stopped());

        // When there's a long-press and drag to the upper-hotspot,
        await longPressDownAndDrag(
          tester: tester,
          finder: gridFinder,
          offset: Offset(0, -(dragSelectState.context.size!.height / 2) + 1),
        );
        await tester.pump();

        // then backward auto-scroll is triggered.
        expect(
          dragSelectState.autoScroll.direction,
          AutoScrollDirection.backward,
        );
      },
      skip: false,
    );

    testWidgets(
      "Given that the scroll is reversed, "
      "when there's a long-press and drag to the upper-hotspot, "
      "then forward auto-scroll is triggered.",
      (tester) async {
        // Given that the scroll is reversed,
        await setUp(tester, reverse: true);

        // when there's a long-press and drag to the upper-hotspot,
        await longPressDownAndDrag(
          tester: tester,
          finder: gridFinder,
          offset: Offset(0, -(dragSelectState.context.size!.height / 2) + 1),
        );
        await tester.pump();

        // then forward auto-scroll is triggered.
        expect(
          dragSelectState.autoScroll.direction,
          AutoScrollDirection.forward,
        );
      },
      skip: false,
    );

    testWidgets(
      "When there's a long-press and drag to the lower-hotspot, "
      "then forward auto-scroll is triggered.",
      (tester) async {
        await setUp(tester);

        // When there's a long-press and drag to the lower-hotspot,
        await longPressDownAndDrag(
          tester: tester,
          finder: gridFinder,
          offset: Offset(0, (dragSelectState.context.size!.height / 2)),
        );
        await tester.pump();

        // then forward auto-scroll is triggered.
        expect(
          dragSelectState.autoScroll.direction,
          AutoScrollDirection.forward,
        );
      },
      skip: false,
    );

    testWidgets(
      "Given that the scroll is reversed, "
      "when there's a long-press and drag to the lower-hotspot, "
      "then backward auto-scroll is triggered.",
      (tester) async {
        // Given that the scroll is reversed,
        await setUp(tester, reverse: true);

        // When there's a long-press and drag to the lower-hotspot,
        await longPressDownAndDrag(
          tester: tester,
          finder: gridFinder,
          offset: Offset(0, (dragSelectState.context.size!.height / 2)),
        );
        await tester.pump();

        // then backward auto-scroll is triggered.
        expect(
          dragSelectState.autoScroll.direction,
          AutoScrollDirection.backward,
        );
      },
      skip: false,
    );

    testWidgets(
      "Given that there were a long-press and drag to the upper-hotspot, "
      "when the long-press is released, "
      "then the auto-scroll is disabled with `AutoScrollDirection.backward` "
      "and stop-event unconsumed.",
      (tester) async {
        await setUp(tester);

        // Given that there were a long-press and drag to the upper-hotspot,
        final gesture = await longPressDownAndDrag(
          tester: tester,
          finder: gridFinder,
          offset: Offset(0, -(dragSelectState.context.size!.height / 2) + 1),
        );
        await tester.pump();
        expect(
          dragSelectState.autoScroll.direction,
          AutoScrollDirection.backward,
        );

        // when the long-press is released,
        await gesture.up();
        await tester.pump();

        // then the auto-scroll is disabled with `AutoScrollDirection.backward`
        // and stop-event unconsumed.
        expect(
          dragSelectState.autoScroll,
          AutoScroll.stopped(direction: AutoScrollDirection.backward),
        );
      },
      skip: false,
    );

    testWidgets(
      "Given that there were a long-press and drag to the lower-hotspot, "
      "when the long-press is released, "
      "then the auto-scroll is disabled with `AutoScrollDirection.forward` "
      "and stop-event unconsumed.",
      (tester) async {
        await setUp(tester);

        // Given that there were a long-press and drag to the lower-hotspot,
        final gesture = await longPressDownAndDrag(
          tester: tester,
          finder: gridFinder,
          offset: Offset(0, dragSelectState.context.size!.height / 2),
        );
        await tester.pump();
        expect(
          dragSelectState.autoScroll.direction,
          AutoScrollDirection.forward,
        );

        // when the long-press is released,
        await gesture.up();
        await tester.pump();

        // then the auto-scroll is disabled with `AutoScrollDirection.forward`
        // and stop-event unconsumed.
        expect(
          dragSelectState.autoScroll,
          AutoScroll.stopped(direction: AutoScrollDirection.forward),
        );
      },
      skip: false,
    );

    testWidgets(
      "Given that there were a long-press and drag to the lower-hotspot, "
      "when dragged out of the lower-hotspot, "
      "then the auto-scroll is disabled with `AutoScrollDirection.forward` "
      "and stop-event unconsumed.",
      (tester) async {
        await setUp(tester);

        // Given that there were a long-press and drag to the lower-hotspot,
        final gesture = await longPressDownAndDrag(
          tester: tester,
          finder: gridFinder,
          offset: Offset(0, dragSelectState.context.size!.height / 2),
        );
        await tester.pump();
        expect(
          dragSelectState.autoScroll.direction,
          AutoScrollDirection.forward,
        );

        // when dragged out of the lower-hotspot,
        await gesture.moveTo(tester.getCenter(gridFinder));
        await tester.pump();

        // then the auto-scroll is disabled with `AutoScrollDirection.forward`
        // and stop-event unconsumed.
        expect(
          dragSelectState.autoScroll,
          AutoScroll.stopped(direction: AutoScrollDirection.forward),
        );
      },
      skip: false,
    );

    group("Drag ended by something other than the finger.", () {
      late DragSelectGridViewController controller;
      late ScrollController scrollController;

      /// Creates [controller] and [scrollController], which [beforePump] may
      /// set up further, pumps a grid long enough to auto-scroll with them,
      /// then long-presses its first item and drags into the lower hotspot.
      ///
      /// Returns the gesture, still down.
      Future<TestGesture> pumpGridAndDragIntoLowerHotspot(
        WidgetTester tester, {
        void Function()? beforePump,
      }) async {
        controller = DragSelectGridViewController();
        scrollController = ScrollController();
        addTearDown(controller.dispose);
        addTearDown(scrollController.dispose);
        beforePump?.call();

        await tester.pumpWidget(
          MaterialApp(
            home: DragSelectGridView(
              gridController: controller,
              scrollController: scrollController,
              itemCount: 200,
              itemBuilder: (_, index, __) => Container(
                key: ValueKey('grid-item-$index'),
              ),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
              ),
            ),
          ),
        );
        dragSelectState = tester.state(gridFinder);

        final gesture = await longPressDownAndDrag(
          tester: tester,
          finder: firstItemFinder,
          offset: Offset(
            0,
            dragSelectState.context.size!.height -
                tester.getCenter(firstItemFinder).dy -
                1,
          ),
        );
        for (var frame = 0; frame < 20; frame++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        return gesture;
      }

      /// Drags into the lower hotspot, as [pumpGridAndDragIntoLowerHotspot],
      /// and checks that forward auto-scroll runs.
      ///
      /// Returns the gesture, still down.
      Future<TestGesture> dragIntoLowerHotspot(WidgetTester tester) async {
        final gesture = await pumpGridAndDragIntoLowerHotspot(tester);
        expect(
          dragSelectState.autoScroll.direction,
          AutoScrollDirection.forward,
        );
        expect(dragSelectState.autoScroll.isScrolling, isTrue);
        expect(scrollController.offset, greaterThan(0));
        return gesture;
      }

      /// Expects the grid's scroll offset to settle and stay put while the
      /// finger is still down in the hotspot.
      Future<void> expectScrollingStopped(WidgetTester tester) async {
        expect(dragSelectState.isDragging, isFalse);
        expect(dragSelectState.autoScroll.isScrolling, isFalse);

        // Let the short overscroll that follows a stop finish.
        for (var frame = 0; frame < 20; frame++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        final offsetAfterStop = scrollController.offset;

        for (var frame = 0; frame < 20; frame++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(scrollController.offset, offsetAfterStop);
      }

      testWidgets(
        "Given that forward auto-scroll runs while dragging, "
        "when the selection is set through the grid-controller, "
        "then the auto-scroll stops while the finger is still down.",
        (tester) async {
          // Given that forward auto-scroll runs while dragging,
          final gesture = await dragIntoLowerHotspot(tester);

          // when the selection is set through the grid-controller,
          controller.value = Selection(const {0});
          await tester.pump();

          // then the auto-scroll stops while the finger is still down.
          await expectScrollingStopped(tester);

          await gesture.up();
          await tester.pump();
        },
      );

      testWidgets(
        "Given that the grid-controller's listener limits the selection "
        "to one item, "
        "when dragging from the first item into the lower hotspot, "
        "then the grid doesn't auto-scroll.",
        (tester) async {
          // Given that the grid-controller's listener limits the selection
          // to one item, when dragging from the first item into the lower
          // hotspot,
          final gesture = await pumpGridAndDragIntoLowerHotspot(
            tester,
            beforePump: () => controller.addListener(() {
              if (controller.value.amount > 1) {
                controller.value = Selection(const {0});
              }
            }),
          );

          // then the grid doesn't auto-scroll.
          expect(dragSelectState.selectedIndexes, {0});
          expect(dragSelectState.autoScroll.isScrolling, isFalse);
          expect(scrollController.offset, 0);

          await gesture.up();
          await tester.pump();
        },
      );

      testWidgets(
        "Given that forward auto-scroll runs while dragging, "
        "when the route is popped, which clears the selection, "
        "then the auto-scroll stops while the finger is still down.",
        (tester) async {
          // Given that forward auto-scroll runs while dragging,
          final gesture = await dragIntoLowerHotspot(tester);

          // when the route is popped, which clears the selection,
          await tester.binding.handlePopRoute();
          await tester.pump();
          expect(dragSelectState.isSelecting, isFalse);

          // then the auto-scroll stops while the finger is still down.
          await expectScrollingStopped(tester);

          await gesture.up();
          await tester.pump();
        },
      );
    });
  });
}
