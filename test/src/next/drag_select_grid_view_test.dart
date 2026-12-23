import 'package:drag_select_grid_view/src/next/drag_select_auto_scroll.dart';
import 'package:drag_select_grid_view/src/next/drag_select_controller.dart';
import 'package:drag_select_grid_view/src/next/drag_select_drag.dart';
import 'package:drag_select_grid_view/src/next/drag_select_grid_view.dart';
import 'package:drag_select_grid_view/src/next/drag_select_item.dart';
import 'package:drag_select_grid_view/src/next/drag_select_tap.dart';
import 'package:drag_select_grid_view/src/next/drag_select_trigger.dart';
import 'package:drag_select_grid_view/src/next/drag_select_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// 4 columns of items 200 wide and 100 tall.
const _gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 4,
  mainAxisExtent: 100,
);

Finder _item(int index) => find.byKey(ValueKey(index));

Widget _createTile(int index, bool isSelected) => SizedBox.expand(
      key: ValueKey(index),
      child: Text("$index: $isSelected"),
    );

/// What selects is tested with [DragSelectView]: this is about what the grid
/// adds to it.
void main() {
  late DragSelectController controller;

  setUp(() => controller = DragSelectController());

  Future<void> pumpGrid(WidgetTester tester, DragSelectGridView grid) =>
      tester.pumpWidget(MaterialApp(home: grid));

  DragSelectGridView createGrid({
    int? itemCount = 12,
    bool Function(int)? canSelect,
    ScrollController? scrollController,
    Widget? Function(BuildContext, int, bool)? itemBuilder,
  }) =>
      DragSelectGridView(
        controller: controller,
        canSelect: canSelect,
        scrollController: scrollController,
        gridDelegate: _gridDelegate,
        itemCount: itemCount,
        itemBuilder:
            itemBuilder ?? (_, i, isSelected) => _createTile(i, isSelected),
      );

  Future<TestGesture> longPress(WidgetTester tester, int index) async {
    final gesture = await tester.startGesture(tester.getCenter(_item(index)));
    await tester.pump(const Duration(seconds: 1));
    return gesture;
  }

  Future<void> moveTo(
    WidgetTester tester,
    TestGesture gesture,
    Offset position,
  ) async {
    await gesture.moveTo(position);
    await tester.pump();
  }

  testWidgets("Selects by dragging and tapping.", (tester) async {
    await pumpGrid(tester, createGrid());
    final gesture = await longPress(tester, 1);
    await moveTo(tester, gesture, tester.getCenter(_item(4)));
    await gesture.up();
    await tester.pump();
    expect(controller.selectedIndexes, {1, 2, 3, 4});
    expect(find.text("4: true"), findsOneWidget);

    await tester.tap(_item(4), warnIfMissed: false);
    await tester.pump();
    expect(controller.selectedIndexes, {1, 2, 3});
    expect(find.text("4: false"), findsOneWidget);
  });

  testWidgets("Shows what's already selected.", (tester) async {
    controller.selectedIndexes = {2};
    await pumpGrid(tester, createGrid());
    expect(find.text("2: true"), findsOneWidget);
    expect(find.text("3: false"), findsOneWidget);
  });

  group("Its parameters.", () {
    testWidgets("Have the defaults of DragSelectView and GridView.",
        (tester) async {
      await pumpGrid(tester, createGrid());
      final view = tester.widget<DragSelectView>(find.byType(DragSelectView));
      final viewDefaults =
          DragSelectView(controller: controller, child: const SizedBox());
      expect(view.controller, controller);
      expect(view.canSelect, viewDefaults.canSelect);
      expect(view.tapBehavior, viewDefaults.tapBehavior);
      expect(view.dragBehavior, viewDefaults.dragBehavior);
      expect(view.dragTriggers, viewDefaults.dragTriggers);
      expect(view.autoScroll, viewDefaults.autoScroll);
      expect(view.impliesAppBarDismissal, viewDefaults.impliesAppBarDismissal);

      final grid = tester.widget<GridView>(find.byType(GridView));
      final gridDefaults = GridView.builder(
        gridDelegate: _gridDelegate,
        itemBuilder: (_, __) => null,
      );
      expect(grid.controller, gridDefaults.controller);
      expect(grid.scrollDirection, gridDefaults.scrollDirection);
      expect(grid.reverse, gridDefaults.reverse);
      expect(grid.physics, gridDefaults.physics);
      expect(grid.shrinkWrap, gridDefaults.shrinkWrap);
      expect(grid.padding, gridDefaults.padding);
    });

    testWidgets("Are all passed on.", (tester) async {
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);
      bool canSelect(int index) => index.isEven;
      await pumpGrid(
        tester,
        DragSelectGridView(
          controller: controller,
          canSelect: canSelect,
          tapBehavior: const DragSelectTap.replace(),
          dragBehavior: const DragSelectDrag.selectOrUnselect(),
          dragTriggers: const <DragSelectTrigger>[],
          autoScroll: const DragSelectAutoScroll.steady(hotspotExtent: 10),
          impliesAppBarDismissal: false,
          scrollController: scrollController,
          scrollDirection: Axis.horizontal,
          reverse: true,
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          padding: const EdgeInsets.all(8),
          gridDelegate: _gridDelegate,
          itemCount: 3,
          itemBuilder: (_, i, isSelected) => _createTile(i, isSelected),
        ),
      );

      final view = tester.widget<DragSelectView>(find.byType(DragSelectView));
      expect(view.controller, controller);
      expect(view.canSelect == canSelect, isTrue);
      expect(view.tapBehavior, const DragSelectTap.replace());
      expect(view.dragBehavior, const DragSelectDrag.selectOrUnselect());
      expect(view.dragTriggers, isEmpty);
      expect(
        view.autoScroll,
        const DragSelectAutoScroll.steady(hotspotExtent: 10),
      );
      expect(view.impliesAppBarDismissal, isFalse);

      final grid = tester.widget<GridView>(find.byType(GridView));
      expect(grid.controller, scrollController);
      expect(grid.scrollDirection, Axis.horizontal);
      expect(grid.reverse, isTrue);
      expect(grid.physics, const NeverScrollableScrollPhysics());
      expect(grid.shrinkWrap, isTrue);
      expect(grid.padding, const EdgeInsets.all(8));
      expect(grid.gridDelegate, _gridDelegate);
      expect(find.byType(DragSelectItem), findsNWidgets(3));
    });
  });

  group("Where the grid ends.", () {
    testWidgets("With no items, it shows nothing.", (tester) async {
      await pumpGrid(tester, createGrid(itemCount: 0));
      expect(tester.takeException(), isNull);
      expect(find.byType(DragSelectItem), findsNothing);
    });

    for (final itemCount in [null, 100]) {
      testWidgets("Is where itemBuilder returns null, with $itemCount items.",
          (tester) async {
        await pumpGrid(
          tester,
          createGrid(
            itemCount: itemCount,
            itemBuilder: (_, i, isSelected) =>
                i < 6 ? _createTile(i, isSelected) : null,
          ),
        );
        expect(find.byType(DragSelectItem), findsNWidgets(6));
        final gesture = await longPress(tester, 1);
        await moveTo(tester, gesture, const Offset(700, 400));
        await gesture.up();
        await tester.pump();
        expect(controller.selectedIndexes, {1, 2, 3, 4, 5});
      });
    }

    testWidgets("Is never, with no itemCount and no null.", (tester) async {
      await pumpGrid(tester, createGrid(itemCount: null));
      final gesture = await longPress(tester, 1);
      await moveTo(tester, gesture, const Offset(100, 590));
      for (var i = 0; i < 50; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final position =
          tester.state<ScrollableState>(find.byType(Scrollable)).position;
      expect(position.pixels, 2500);
      expect(controller.selectedIndexes, {for (var i = 1; i <= 120; i++) i});
      await gesture.up();
    });
  });

  group("itemBuilder.", () {
    late List<(int, bool)> builds;

    setUp(() => builds = []);

    Widget? buildAndCount(BuildContext context, int index, bool isSelected) {
      builds.add((index, isSelected));
      return index < 3 ? _createTile(index, isSelected) : null;
    }

    testWidgets("Is called once per item, also when the app rebuilds.",
        (tester) async {
      controller.selectedIndexes = {1};
      for (var i = 0; i < 2; i++) {
        builds.clear();
        await pumpGrid(
          tester,
          createGrid(itemCount: 3, itemBuilder: buildAndCount),
        );
        expect(builds, [(0, false), (1, true), (2, false)]);
      }
    });

    testWidgets("Is only called again for the items whose selection changes.",
        (tester) async {
      await pumpGrid(
        tester,
        createGrid(itemCount: null, itemBuilder: buildAndCount),
      );
      for (final (selection, expected) in [
        ({0, 1}, [(0, true), (1, true)]),
        // Back to how it was at first, which isn't kept: what the item is built
        // from may have changed.
        ({1}, [(0, false)]),
        ({1, 2}, [(2, true)]),
      ]) {
        builds.clear();
        controller.selectedIndexes = selection;
        await tester.pump();
        expect(builds, unorderedEquals(expected));
      }
    });

    testWidgets("Is called for all when the selection and the grid change.",
        (tester) async {
      Widget create() => createGrid(itemCount: 3, itemBuilder: buildAndCount);
      await tester.pumpWidget(MaterialApp(home: create()));
      builds.clear();
      controller.selectedIndexes = {1};
      await tester.pumpWidget(MaterialApp(home: create()));
      expect(builds, unorderedEquals([(0, false), (1, true), (2, false)]));
      expect(find.text("1: true"), findsOneWidget);
    });

    testWidgets("Follows the theme, whether or not it's selected.",
        (tester) async {
      Widget create(Brightness brightness) => MaterialApp(
            theme: ThemeData(brightness: brightness),
            themeAnimationDuration: Duration.zero,
            home: createGrid(
              itemCount: 2,
              itemBuilder: (context, i, isSelected) =>
                  Text("$i: $isSelected, ${Theme.of(context).brightness.name}"),
            ),
          );
      await tester.pumpWidget(create(Brightness.light));
      controller.selectedIndexes = {1};
      await tester.pump();
      await tester.pumpWidget(create(Brightness.dark));
      expect(find.text("0: false, dark"), findsOneWidget);
      expect(find.text("1: true, dark"), findsOneWidget);
    });

    testWidgets(
        "Can return null for an item it built, until the grid rebuilds.",
        (tester) async {
      var count = 3;
      await pumpGrid(
        tester,
        createGrid(
          itemCount: null,
          itemBuilder: (_, i, isSelected) =>
              i < count ? _createTile(i, isSelected) : null,
        ),
      );
      count = 2;
      controller.selectedIndexes = {2};
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(_item(2), findsNothing);
    });
  });

  group("When the list gets shorter during a drag.", () {
    /// Shows [photos] in a grid whose `canSelect` reads them.
    Future<void> pumpPhotos(
      WidgetTester tester,
      List<String> photos, {
      required bool hasItemCount,
    }) =>
        pumpGrid(
          tester,
          createGrid(
            itemCount: hasItemCount ? photos.length : null,
            canSelect: (i) => photos[i] != "locked",
            itemBuilder: (_, i, isSelected) =>
                i < photos.length ? _createTile(i, isSelected) : null,
          ),
        );

    for (final hasItemCount in [true, false]) {
      final name = hasItemCount ? "itemCount" : "a null at the end";

      testWidgets("Stops at the new end, with $name.", (tester) async {
        final photos = List.filled(20, "photo", growable: true);
        await pumpPhotos(tester, photos, hasItemCount: hasItemCount);
        final gesture = await longPress(tester, 1);
        await moveTo(tester, gesture, tester.getCenter(_item(14)));
        photos.length = 6;
        await pumpPhotos(tester, photos, hasItemCount: hasItemCount);
        expect(controller.selectedIndexes, {1, 2, 3, 4, 5});
        await gesture.up();
      });

      testWidgets("Below where it started, asks nothing past it, with $name.",
          (tester) async {
        final photos = List.filled(20, "photo", growable: true);
        await pumpPhotos(tester, photos, hasItemCount: hasItemCount);
        final gesture = await longPress(tester, 14);
        photos.length = 6;
        await pumpPhotos(tester, photos, hasItemCount: hasItemCount);
        await moveTo(tester, gesture, tester.getCenter(_item(3)));
        expect(controller.selectedIndexes, {3, 4, 5, 14});
        await gesture.up();
      });
    }

    testWidgets("Below where it started, keeps the start without a canSelect.",
        (tester) async {
      await pumpGrid(tester, createGrid(itemCount: 20));
      final gesture = await longPress(tester, 14);
      await pumpGrid(tester, createGrid(itemCount: 6));
      await moveTo(tester, gesture, tester.getCenter(_item(3)));
      expect(controller.selectedIndexes, {3, 4, 5, 14});
      await gesture.up();
    });

    testWidgets("Deleting the selected items and clearing at once works.",
        (tester) async {
      final photos = [for (var i = 0; i < 20; i++) "photo $i"];
      late StateSetter setAppState;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (_, setState) {
              setAppState = setState;
              return createGrid(
                itemCount: photos.length,
                canSelect: (i) => photos[i] != "locked",
                itemBuilder: (_, i, isSelected) => SizedBox.expand(
                  key: ValueKey(i),
                  child: Text("${photos[i]}: $isSelected"),
                ),
              );
            },
          ),
        ),
      );
      void deleteSelected() => setAppState(() {
            final selected = controller.selectedIndexes.toList()..sort();
            selected.reversed.forEach(photos.removeAt);
            controller.clear();
          });

      // While a finger drags,
      final gesture = await longPress(tester, 18);
      await moveTo(tester, gesture, tester.getCenter(_item(12)));
      deleteSelected();
      await tester.pump();
      await moveTo(tester, gesture, tester.getCenter(_item(2)));
      expect(controller.selectedIndexes, isEmpty);
      expect(photos, hasLength(13));
      expect(find.text("photo 19: false"), findsOneWidget);
      await gesture.up();
      await tester.pump();

      // and with none.
      controller.selectedIndexes = {0, 12};
      await tester.pump();
      deleteSelected();
      await tester.pump();
      expect(photos, hasLength(11));
      expect(find.text("photo 1: false"), findsOneWidget);
      expect(find.textContaining("true"), findsNothing);
    });
  });

  group("The scroll controller.", () {
    testWidgets("Is the page's if none is given, as in a GridView.",
        (tester) async {
      await pumpGrid(tester, createGrid(itemCount: 100));
      final scrollController =
          PrimaryScrollController.of(tester.element(find.byType(GridView)));
      expect(scrollController.hasClients, isTrue);

      final gesture = await longPress(tester, 1);
      await moveTo(tester, gesture, const Offset(100, 590));
      await tester.pump(const Duration(milliseconds: 100));
      expect(scrollController.offset, 50);
      await gesture.up();
      await tester.pump();

      await pumpGrid(tester, createGrid(itemCount: 100));
      expect(scrollController.offset, 50);
    });

    testWidgets("Isn't disposed if it's the app's.", (tester) async {
      final scrollController = ScrollController();
      await pumpGrid(tester, createGrid(scrollController: scrollController));
      expect(scrollController.hasClients, isTrue);
      await tester.pumpWidget(const SizedBox());
      expect(scrollController.hasClients, isFalse);
      // Throws if it was disposed before.
      scrollController.dispose();
    });
  });
}
