import 'package:drag_select_grid_view/drag_select_grid_view.dart';
import 'package:drag_select_grid_view/src/drag_select_controller.dart'
    show DragSelectControllerGestures;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 4,
  mainAxisExtent: 100,
);

/// The items are found by this key, whatever they show.
Finder _item(int index) => find.byKey(ValueKey(index));

Widget _createItem(int index, {Widget? child}) => DragSelectItem(
      key: ValueKey(index),
      index: index,
      builder: (_, isSelected) =>
          child ?? SizedBox.expand(child: Text("$index")),
    );

SliverGrid _createSection(int firstIndex, int count) => SliverGrid.builder(
      gridDelegate: _gridDelegate,
      itemCount: count,
      itemBuilder: (_, i) => _createItem(firstIndex + i),
    );

void main() {
  late DragSelectController controller;
  late int notifications;

  void createController([Set<int> selectedIndexes = const {}]) {
    controller = DragSelectController(selectedIndexes: selectedIndexes);
    notifications = 0;
    controller.addListener(() => notifications++);
  }

  setUp(createController);

  Widget createApp(
    Widget home, {
    TextDirection textDirection = TextDirection.ltr,
  }) =>
      MaterialApp(
        home: Directionality(textDirection: textDirection, child: home),
      );

  /// A grid with 4 columns of items 200 wide and 100 tall.
  Widget createGrid({
    int itemCount = 12,
    bool reverse = false,
    Axis scrollDirection = Axis.vertical,
    Widget? itemChild,
  }) =>
      GridView.builder(
        gridDelegate: _gridDelegate,
        reverse: reverse,
        scrollDirection: scrollDirection,
        itemCount: itemCount,
        itemBuilder: (_, i) => _createItem(i, child: itemChild),
      );

  Widget createView({
    DragSelectController? otherController,
    bool Function(int)? canSelect,
    DragSelectTap tapBehavior = const DragSelectTap.toggleWhenSelecting(),
    DragSelectDrag dragBehavior = const DragSelectDrag.select(),
    List<DragSelectTrigger> dragTriggers = const [
      DragSelectTrigger.longPress(),
    ],
    DragSelectAutoScroll autoScroll = const DragSelectAutoScroll.steady(),
    Widget? child,
  }) =>
      createApp(
        DragSelectView(
          controller: otherController ?? controller,
          canSelect: canSelect,
          tapBehavior: tapBehavior,
          dragBehavior: dragBehavior,
          dragTriggers: dragTriggers,
          autoScroll: autoScroll,
          child: child ?? createGrid(),
        ),
      );

  Future<void> tapItem(WidgetTester tester, int index) async {
    await tester.tap(_item(index));
    await tester.pump();
  }

  Future<TestGesture> longPressAt(WidgetTester tester, Offset position) async {
    final gesture = await tester.startGesture(position);
    await tester.pump(const Duration(seconds: 1));
    return gesture;
  }

  Future<TestGesture> longPressItem(WidgetTester tester, int index) =>
      longPressAt(tester, tester.getCenter(_item(index)));

  Future<void> moveTo(
    WidgetTester tester,
    TestGesture gesture,
    Offset position,
  ) async {
    await gesture.moveTo(position);
    await tester.pump();
  }

  Future<void> moveToItem(
    WidgetTester tester,
    TestGesture gesture,
    int index,
  ) =>
      moveTo(tester, gesture, tester.getCenter(_item(index)));

  Future<void> release(WidgetTester tester, TestGesture gesture) async {
    await gesture.up();
    await tester.pump();
  }

  group("Tapping.", () {
    testWidgets("Selects nothing by default when not selecting.",
        (tester) async {
      await tester.pumpWidget(createView());
      await tapItem(tester, 1);
      expect(controller.selectedIndexes, isEmpty);
    });

    testWidgets("Selects and unselects while selecting.", (tester) async {
      createController({0});
      await tester.pumpWidget(createView());
      await tapItem(tester, 5);
      expect(controller.selectedIndexes, {0, 5});
      await tapItem(tester, 0);
      expect(controller.selectedIndexes, {5});
      expect(notifications, 2);
    });

    testWidgets("Selects after entering the selection mode.", (tester) async {
      await tester.pumpWidget(createView());
      controller.enterSelectionMode();
      await tester.pump();
      await tapItem(tester, 5);
      expect(controller.selectedIndexes, {5});
    });

    testWidgets("Asks canSelect.", (tester) async {
      createController({0});
      await tester.pumpWidget(createView(canSelect: (i) => i.isEven));
      await tapItem(tester, 1);
      await tapItem(tester, 2);
      expect(controller.selectedIndexes, {0, 2});
    });

    testWidgets("`toggle` starts a selection.", (tester) async {
      await tester.pumpWidget(
        createView(tapBehavior: const DragSelectTap.toggle()),
      );
      await tapItem(tester, 1);
      expect(controller.selectedIndexes, {1});
    });

    testWidgets("`replace` swaps the selected item.", (tester) async {
      await tester.pumpWidget(
        createView(
          tapBehavior: const DragSelectTap.replace(),
          canSelect: (_) => controller.selectedIndexes.isEmpty,
        ),
      );
      await tapItem(tester, 1);
      await tapItem(tester, 2);
      expect(controller.selectedIndexes, {2});
    });

    testWidgets("Does nothing where there's no item.", (tester) async {
      createController({0});
      await tester.pumpWidget(createView());
      await tester.tapAt(const Offset(100, 450));
      expect(controller.selectedIndexes, {0});
    });

    testWidgets("A new tapBehavior and canSelect apply right away.",
        (tester) async {
      await tester.pumpWidget(createView());
      await tapItem(tester, 1);
      expect(controller.selectedIndexes, isEmpty);

      await tester.pumpWidget(
        createView(
          tapBehavior: const DragSelectTap.toggle(),
          canSelect: (i) => i == 1,
        ),
      );
      await tapItem(tester, 1);
      await tapItem(tester, 2);
      expect(controller.selectedIndexes, {1});
    });

    group("The app's own tap handler.", () {
      late int taps;
      late Widget tile;

      setUp(() {
        taps = 0;
        tile = Material(child: InkWell(onTap: () => taps++));
      });

      testWidgets("Gets the tap only when it wouldn't select.", (tester) async {
        await tester.pumpWidget(createView(child: createGrid(itemChild: tile)));
        await tapItem(tester, 1);
        expect(taps, 1);
        expect(controller.selectedIndexes, isEmpty);

        controller.enterSelectionMode();
        await tester.pump();
        await tapItem(tester, 1);
        expect(taps, 1);
        expect(controller.selectedIndexes, {1});

        controller.clear();
        await tester.pump();
        await tapItem(tester, 1);
        expect(taps, 2);
        expect(controller.selectedIndexes, isEmpty);
      });

      testWidgets("Never gets it if taps always select.", (tester) async {
        await tester.pumpWidget(
          createView(
            tapBehavior: const DragSelectTap.toggle(),
            child: createGrid(itemChild: tile),
          ),
        );
        await tapItem(tester, 1);
        expect(taps, 0);
        expect(controller.selectedIndexes, {1});
      });

      testWidgets("Around an item, gets the tap only when it wouldn't select.",
          (tester) async {
        await tester.pumpWidget(
          createView(
            child: ListView(
              itemExtent: 100,
              children: [
                GestureDetector(onTap: () => taps++, child: _createItem(0)),
              ],
            ),
          ),
        );
        await tapItem(tester, 0);
        expect(taps, 1);
        expect(controller.selectedIndexes, isEmpty);

        controller.enterSelectionMode();
        await tester.pump();
        await tapItem(tester, 0);
        expect(taps, 1);
        expect(controller.selectedIndexes, {0});
      });

      testWidgets("Works outside the items while selecting.", (tester) async {
        createController({1});
        await tester.pumpWidget(
          createView(
            child: Column(
              children: [
                SizedBox(height: 100, child: tile),
                Expanded(child: createGrid()),
              ],
            ),
          ),
        );
        await tester.tap(find.byType(InkWell));
        expect(taps, 1);
        expect(controller.selectedIndexes, {1});
      });
    });
  });

  group("Dragging.", () {
    testWidgets("A long press selects the item right away.", (tester) async {
      await tester.pumpWidget(createView());
      final gesture = await longPressItem(tester, 1);
      expect(controller.selectedIndexes, {1});
      await release(tester, gesture);
      expect(controller.selectedIndexes, {1});
    });

    testWidgets("Selects up to the finger, and restores when pulling back.",
        (tester) async {
      createController({0, 2, 4});
      await tester.pumpWidget(createView());
      final gesture = await longPressItem(tester, 1);
      await moveToItem(tester, gesture, 7);
      expect(controller.selectedIndexes, {0, 1, 2, 3, 4, 5, 6, 7});
      await moveToItem(tester, gesture, 1);
      expect(controller.selectedIndexes, {0, 1, 2, 4});
      await moveToItem(tester, gesture, 0);
      expect(controller.selectedIndexes, {0, 1, 2, 4});
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0, 1, 2, 4});
    });

    testWidgets("Selects nothing more after lifting the finger.",
        (tester) async {
      await tester.pumpWidget(createView());
      await release(tester, await longPressItem(tester, 1));
      final gesture = await tester.startGesture(tester.getCenter(_item(1)));
      await moveToItem(tester, gesture, 6);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {1});
    });

    testWidgets("`selectOrUnselect` unselects from a selected item.",
        (tester) async {
      createController({1, 2, 3});
      await tester.pumpWidget(
        createView(dragBehavior: const DragSelectDrag.selectOrUnselect()),
      );
      final gesture = await longPressItem(tester, 1);
      await moveToItem(tester, gesture, 2);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {3});
    });

    testWidgets("Asks canSelect, which can set a limit.", (tester) async {
      await tester.pumpWidget(
        createView(canSelect: (_) => controller.selectedIndexes.length < 3),
      );
      final gesture = await longPressItem(tester, 11);
      await moveToItem(tester, gesture, 0);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {11, 10, 9});
    });

    testWidgets("Works in a list.", (tester) async {
      await tester.pumpWidget(
        createView(
          child: ListView.builder(
            itemExtent: 100,
            itemBuilder: (_, i) => _createItem(i),
          ),
        ),
      );
      final gesture = await longPressItem(tester, 1);
      await moveToItem(tester, gesture, 3);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {1, 2, 3});
    });

    for (final textDirection in TextDirection.values) {
      for (final scrollDirection in Axis.values) {
        for (final reverse in [false, true]) {
          testWidgets(
              "Works with ${textDirection.name}, ${scrollDirection.name} and "
              "reverse: $reverse.", (tester) async {
            await tester.pumpWidget(
              createApp(
                textDirection: textDirection,
                DragSelectView(
                  controller: controller,
                  child: createGrid(
                    scrollDirection: scrollDirection,
                    reverse: reverse,
                  ),
                ),
              ),
            );
            final gesture = await longPressItem(tester, 1);
            await moveToItem(tester, gesture, 6);
            expect(controller.selectedIndexes, {1, 2, 3, 4, 5, 6});
            await moveToItem(tester, gesture, 0);
            await release(tester, gesture);
            expect(controller.selectedIndexes, {0, 1});
            await tapItem(tester, 11);
            expect(controller.selectedIndexes, {0, 1, 11});
          });
        }
      }
    }
  });

  group("What canSelect decides.", () {
    bool isBelowLimit(int limit) => controller.selectedIndexes.length < limit;

    testWidgets("Is asked from the start on, only about unselected items.",
        (tester) async {
      createController({4});
      final asked = <int>[];
      final seen = <Set<int>>[];
      await tester.pumpWidget(
        createView(
          canSelect: (i) {
            asked.add(i);
            seen.add({...controller.selectedIndexes});
            return i != 3;
          },
        ),
      );
      final gesture = await longPressItem(tester, 5);
      await moveToItem(tester, gesture, 2);
      expect(asked, [5, 3, 2]);
      expect(seen, [
        {4},
        {4, 5},
        {4, 5},
      ]);
      expect(controller.selectedIndexes, {2, 4, 5});
      // Once for the long press and once for the move.
      expect(notifications, 2);
      await release(tester, gesture);
    });

    testWidgets("Isn't asked to unselect.", (tester) async {
      createController({1, 2, 3});
      await tester.pumpWidget(
        createView(
          dragBehavior: const DragSelectDrag.selectOrUnselect(),
          canSelect: (_) => fail("Shouldn't be asked."),
        ),
      );
      await tapItem(tester, 3);
      expect(controller.selectedIndexes, {1, 2});
      final gesture = await longPressItem(tester, 1);
      await moveToItem(tester, gesture, 2);
      await release(tester, gesture);
      expect(controller.selectedIndexes, isEmpty);
    });

    testWidgets("A limit never drops what was selected before.",
        (tester) async {
      createController({0, 1, 8});
      await tester.pumpWidget(createView(canSelect: (_) => isBelowLimit(2)));
      final gesture = await longPressItem(tester, 5);
      await moveToItem(tester, gesture, 9);
      await moveToItem(tester, gesture, 0);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0, 1, 8});
    });

    testWidgets("If it throws, the selection stays as it was.", (tester) async {
      createController({0});
      await tester.pumpWidget(
        // Only once 6 was already added.
        createView(canSelect: (i) => i == 7 ? throw StateError("") : true),
      );
      final gesture = await longPressItem(tester, 4);
      await moveToItem(tester, gesture, 5);
      notifications = 0;
      await moveToItem(tester, gesture, 7);
      expect(tester.takeException(), isStateError);
      expect(controller.selectedIndexes, {0, 4, 5});
      expect(notifications, 0);
      await release(tester, gesture);
    });

    testWidgets("If it refuses the item, `replace` keeps the selection.",
        (tester) async {
      createController({1});
      await tester.pumpWidget(
        createView(
          tapBehavior: const DragSelectTap.replace(),
          canSelect: (i) => i != 2 && isBelowLimit(1),
        ),
      );
      await tapItem(tester, 2);
      expect(controller.selectedIndexes, {1});
      await tapItem(tester, 3);
      expect(controller.selectedIndexes, {3});
    });
  });

  group("Where there's no item.", () {
    testWidgets("The drag goes up to the last item after the end.",
        (tester) async {
      await tester.pumpWidget(createView(child: createGrid(itemCount: 10)));
      final gesture = await longPressItem(tester, 5);
      // Below the items,
      await moveTo(tester, gesture, const Offset(100, 500));
      expect(controller.selectedIndexes, {5, 6, 7, 8, 9});
      // outside the view,
      await moveTo(tester, gesture, const Offset(-50, 700));
      expect(controller.selectedIndexes, {5, 6, 7, 8, 9});
      // and the drag goes on when it's back on an item.
      await moveToItem(tester, gesture, 6);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {5, 6});
    });

    testWidgets("The drag stays at the last item between items.",
        (tester) async {
      await tester.pumpWidget(
        createView(
          child: GridView.count(
            crossAxisCount: 4,
            crossAxisSpacing: 40,
            children: [for (var i = 0; i < 4; i++) _createItem(i)],
          ),
        ),
      );
      final gesture = await longPressItem(tester, 0);
      await moveToItem(tester, gesture, 1);
      await moveTo(
        tester,
        gesture,
        tester.getTopRight(_item(1)) + const Offset(20, 20),
      );
      expect(controller.selectedIndexes, {0, 1});
      await release(tester, gesture);
    });

    testWidgets("A long press there starts nothing.", (tester) async {
      await tester.pumpWidget(createView());
      final gesture = await longPressAt(tester, const Offset(100, 450));
      await moveToItem(tester, gesture, 1);
      await release(tester, gesture);
      expect(controller.selectedIndexes, isEmpty);
    });
  });

  group("Finding the item.", () {
    testWidgets("A drag goes from one section to the next, over its header.",
        (tester) async {
      await tester.pumpWidget(
        createView(
          child: CustomScrollView(
            slivers: [
              _createSection(0, 6),
              const SliverToBoxAdapter(
                child: SizedBox(height: 50, child: Text("Header")),
              ),
              _createSection(6, 8),
            ],
          ),
        ),
      );
      final gesture = await longPressItem(tester, 1);
      await moveToItem(tester, gesture, 4);
      await moveTo(tester, gesture, tester.getCenter(find.text("Header")));
      expect(controller.selectedIndexes, {1, 2, 3, 4});
      await moveToItem(tester, gesture, 7);
      expect(controller.selectedIndexes, {1, 2, 3, 4, 5, 6, 7});
      await release(tester, gesture);
    });

    testWidgets("A pinned header hides the items behind it.", (tester) async {
      await tester.pumpWidget(
        createView(
          // While it scrolls, a drag over the header goes on below it.
          autoScroll: const DragSelectAutoScroll.steady(hotspotExtent: 0),
          child: CustomScrollView(
            slivers: [
              const PinnedHeaderSliver(
                child: ColoredBox(
                  key: ValueKey("header"),
                  color: Color(0xFF000000),
                  child: SizedBox(height: 100, width: double.infinity),
                ),
              ),
              _createSection(0, 80),
            ],
          ),
        ),
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -220));
      await tester.pumpAndSettle();
      final behindHeader =
          tester.getCenter(find.byKey(const ValueKey("header")));
      final hidden = tester
          .widgetList<DragSelectItem>(find.byType(DragSelectItem))
          .where((item) =>
              tester.getRect(find.byWidget(item)).contains(behindHeader));
      expect(hidden, isNotEmpty);

      var gesture = await longPressAt(tester, behindHeader);
      await release(tester, gesture);
      expect(controller.selectedIndexes, isEmpty);

      gesture = await longPressItem(tester, 21);
      await moveTo(tester, gesture, behindHeader);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {21});

      await tester.tapAt(behindHeader);
      expect(controller.selectedIndexes, {21});
    });

    testWidgets("An item kept alive after scrolling away is never found.",
        (tester) async {
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);
      await tester.pumpWidget(
        createView(
          child: ListView.builder(
            controller: scrollController,
            itemExtent: 100,
            itemCount: 100,
            itemBuilder: (_, i) =>
                i == 0 ? const _KeptAliveItem() : _createItem(i),
          ),
        ),
      );
      scrollController.jumpTo(3000);
      await tester.pump();
      expect(find.byType(_KeptAliveItem, skipOffstage: false), findsOneWidget);

      final gesture = await longPressAt(tester, const Offset(400, 50));
      expect(controller.selectedIndexes, {30});
      await moveTo(tester, gesture, const Offset(400, 250));
      await release(tester, gesture);
      expect(controller.selectedIndexes, {30, 31, 32});
    });

    testWidgets("Nested views each find their own items.", (tester) async {
      final inner = DragSelectController();
      await tester.pumpWidget(
        createView(
          child: ListView(
            itemExtent: 200,
            children: [
              for (var i = 0; i < 2; i++)
                DragSelectItem(
                  index: i,
                  builder: (_, __) => Column(
                    children: [
                      SizedBox(height: 100, child: Text("Album $i")),
                      SizedBox(
                        height: 100,
                        child: i == 0
                            ? DragSelectView(
                                controller: inner,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  itemExtent: 100,
                                  children: [
                                    for (var j = 10; j < 13; j++)
                                      _createItem(j),
                                  ],
                                ),
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );

      // From an inner item, only the inner view selects: up to its end, when
      // the finger leaves it past its last item.
      var gesture = await longPressItem(tester, 10);
      await moveToItem(tester, gesture, 11);
      await moveTo(tester, gesture, tester.getCenter(find.text("Album 1")));
      await release(tester, gesture);
      expect(inner.selectedIndexes, {10, 11, 12});
      expect(controller.selectedIndexes, isEmpty);

      // From an outer one, only the outer view does, even over an inner item.
      gesture = await longPressAt(
        tester,
        tester.getCenter(find.text("Album 1")),
      );
      await moveToItem(tester, gesture, 12);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0, 1});
      expect(inner.selectedIndexes, {10, 11, 12});
    });

    testWidgets("A drag finds the outer item under an inner one.",
        (tester) async {
      final inner = DragSelectController();
      await tester.pumpWidget(
        createView(
          child: DragSelectItem(
            index: 3,
            builder: (_, __) => DragSelectView(
              controller: inner,
              dragTriggers: const [],
              child: createGrid(),
            ),
          ),
        ),
      );
      await release(tester, await longPressItem(tester, 7));
      expect(controller.selectedIndexes, {3});
      expect(inner.selectedIndexes, isEmpty);
    });
  });

  group("Several views with one controller.", () {
    Widget createTwoViews() => createApp(
          Column(
            children: [
              for (final firstIndex in [0, 4])
                SizedBox(
                  height: 100,
                  child: DragSelectView(
                    controller: controller,
                    child: CustomScrollView(
                      slivers: [_createSection(firstIndex, 4)],
                    ),
                  ),
                ),
            ],
          ),
        );

    testWidgets("Share the selection.", (tester) async {
      await tester.pumpWidget(createTwoViews());
      await release(tester, await longPressItem(tester, 1));
      await tapItem(tester, 6);
      expect(controller.selectedIndexes, {1, 6});
    });

    testWidgets("A drag that leaves its view stops at its end.",
        (tester) async {
      await tester.pumpWidget(createTwoViews());
      var gesture = await longPressItem(tester, 1);
      await moveToItem(tester, gesture, 6);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {1, 2, 3});

      controller.clear();
      await tester.pump();
      gesture = await longPressItem(tester, 6);
      await moveToItem(tester, gesture, 1);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {4, 5, 6});
    });

    testWidgets("A drag that starts in one ends the other's.", (tester) async {
      await tester.pumpWidget(createTwoViews());
      final first = await longPressItem(tester, 0);
      final second = await longPressItem(tester, 4);
      await moveToItem(tester, first, 2);
      expect(controller.selectedIndexes, {0, 4});

      // Lifting the first finger doesn't end the second one's drag.
      await release(tester, first);
      await moveToItem(tester, second, 5);
      expect(controller.selectedIndexes, {0, 4, 5});
      await release(tester, second);
    });

    testWidgets("A drag ends even if the other one changes nothing.",
        (tester) async {
      createController({4});
      await tester.pumpWidget(createTwoViews());
      final first = await longPressItem(tester, 0);
      notifications = 0;
      final second = await longPressItem(tester, 4);
      expect(notifications, 0);
      await moveToItem(tester, first, 2);
      expect(controller.selectedIndexes, {0, 4});
      await release(tester, first);
      await release(tester, second);
    });
  });

  group("While a finger drags.", () {
    testWidgets("Setting another selection ends the drag.", (tester) async {
      await tester.pumpWidget(createView());
      final gesture = await longPressItem(tester, 1);
      controller.selectedIndexes = {8};
      await tester.pump();
      await moveToItem(tester, gesture, 3);
      expect(controller.selectedIndexes, {8});
      await release(tester, gesture);
      expect(controller.selectedIndexes, {8});
    });

    testWidgets("Setting the same selection doesn't.", (tester) async {
      await tester.pumpWidget(createView());
      final gesture = await longPressItem(tester, 1);
      notifications = 0;
      controller.selectedIndexes = {1};
      expect(notifications, 0);
      await moveToItem(tester, gesture, 3);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {1, 2, 3});
    });

    testWidgets("A selection read during it doesn't change later.",
        (tester) async {
      await tester.pumpWidget(createView());
      final gesture = await longPressItem(tester, 1);
      await moveToItem(tester, gesture, 3);
      final duringDrag = controller.selectedIndexes;
      await moveToItem(tester, gesture, 5);
      await release(tester, gesture);
      expect(duringDrag, {1, 2, 3});
      expect(() => duringDrag.add(9), throwsUnsupportedError);
    });

    testWidgets("Clearing ends the drag.", (tester) async {
      await tester.pumpWidget(createView());
      final gesture = await longPressItem(tester, 1);
      controller.clear();
      await tester.pump();
      await moveToItem(tester, gesture, 3);
      await release(tester, gesture);
      expect(controller.selectedIndexes, isEmpty);
    });

    testWidgets("Rebuilding with the same values doesn't end it.",
        (tester) async {
      await tester.pumpWidget(createView());
      final gesture = await longPressItem(tester, 1);
      // Not const, as when the app creates the list in its build method.
      await tester.pumpWidget(
        createView(dragTriggers: [const DragSelectTrigger.longPress()]),
      );
      await moveToItem(tester, gesture, 3);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {1, 2, 3});
    });

    testWidgets("A new canSelect applies from the next item on.",
        (tester) async {
      await tester.pumpWidget(createView());
      final gesture = await longPressItem(tester, 1);
      await tester.pumpWidget(createView(canSelect: (i) => i.isOdd));
      await moveToItem(tester, gesture, 3);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {1, 3});
    });

    testWidgets("A new dragBehavior applies from the next drag on.",
        (tester) async {
      createController({1, 2});
      await tester.pumpWidget(createView());
      var gesture = await longPressItem(tester, 1);
      await tester.pumpWidget(
        createView(dragBehavior: const DragSelectDrag.selectOrUnselect()),
      );
      await moveToItem(tester, gesture, 3);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {1, 2, 3});

      gesture = await longPressItem(tester, 1);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {2, 3});
    });

    testWidgets("Removing the trigger applies from the next drag on.",
        (tester) async {
      await tester.pumpWidget(createView());
      var gesture = await longPressItem(tester, 1);
      await tester.pumpWidget(createView(dragTriggers: const []));
      await moveToItem(tester, gesture, 3);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {1, 2, 3});

      gesture = await longPressItem(tester, 5);
      await moveToItem(tester, gesture, 7);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {1, 2, 3});
      await tapItem(tester, 5);
      expect(controller.selectedIndexes, {1, 2, 3, 5});
    });

    testWidgets("A new controller ends the drag.", (tester) async {
      final other = DragSelectController();
      await tester.pumpWidget(createView());
      final gesture = await longPressItem(tester, 1);
      await tester.pumpWidget(createView(otherController: other));
      await moveToItem(tester, gesture, 3);
      expect(controller.selectedIndexes, {1});
      expect(other.selectedIndexes, isEmpty);
      await release(tester, gesture);

      // From then on, only the new one counts.
      controller.selectedIndexes = {1, 2};
      await tapItem(tester, 5);
      expect(other.selectedIndexes, isEmpty);
      other.enterSelectionMode();
      await tester.pump();
      await tapItem(tester, 5);
      expect(other.selectedIndexes, {5});
    });

    testWidgets("A view that's gone follows none of its controllers.",
        (tester) async {
      final otherController = DragSelectController();
      addTearDown(otherController.dispose);
      await tester.pumpWidget(createView());
      await tester.pumpWidget(createView(otherController: otherController));
      await tester.pumpWidget(const SizedBox());
      // A view that still listened would fail to rebuild.
      controller.selectedIndexes = {1};
      otherController.selectedIndexes = {2};
      expect(tester.takeException(), isNull);
    });

    testWidgets("Removing the view ends the drag.", (tester) async {
      await tester.pumpWidget(createView());
      final gesture = await longPressItem(tester, 1);
      expect(controller.hasActiveDrag, isTrue);
      await tester.pumpWidget(createApp(const SizedBox()));
      expect(controller.hasActiveDrag, isFalse);
      await gesture.moveTo(const Offset(700, 50));
      await gesture.up();
      expect(controller.selectedIndexes, {1});

      // The view doesn't listen to the controller anymore.
      controller.selectedIndexes = {2};
      expect(tester.takeException(), isNull);
    });

    testWidgets("A canceled gesture ends the drag, and the next one works.",
        (tester) async {
      await tester.pumpWidget(createView());
      var gesture = await longPressItem(tester, 1);
      await gesture.cancel();
      await tester.pump();
      expect(controller.selectedIndexes, {1});

      await tapItem(tester, 3);
      expect(controller.selectedIndexes, {1, 3});
      gesture = await longPressItem(tester, 5);
      await moveToItem(tester, gesture, 6);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {1, 3, 5, 6});
    });

    testWidgets("A second finger can't scroll until the drag ends.",
        (tester) async {
      await tester.pumpWidget(createView(child: createGrid(itemCount: 100)));
      final position =
          tester.state<ScrollableState>(find.byType(Scrollable)).position;
      final gesture = await longPressItem(tester, 1);
      await tester.dragFrom(const Offset(500, 500), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(position.pixels, 0);

      await release(tester, gesture);
      await tester.dragFrom(const Offset(500, 500), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(0));
    });
  });

  group("With a long press only while selecting.", () {
    const whenSelecting = DragSelectTrigger.longPress(onlyWhenSelecting: true);

    /// Two items in a list, with long-press handlers of the app everywhere, or
    /// only [aroundView].
    Widget createHandledView(
      List<String> longPresses, {
      List<DragSelectTrigger> dragTriggers = const [whenSelecting],
      bool aroundItem = true,
      bool insideItem = true,
    }) {
      Widget handle(String name, Widget child, {required bool isOn}) => isOn
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: () => longPresses.add(name),
              child: child,
            )
          : child;
      return createApp(
        handle(
          "view",
          isOn: true,
          DragSelectView(
            controller: controller,
            dragTriggers: dragTriggers,
            child: ListView(
              itemExtent: 100,
              children: [
                for (var i = 0; i < 6; i++)
                  handle(
                    "around $i",
                    isOn: aroundItem,
                    _createItem(
                      i,
                      child: handle(
                        "inside $i",
                        isOn: insideItem,
                        const SizedBox.expand(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    testWidgets("While not selecting, it's left to the app.", (tester) async {
      final longPresses = <String>[];
      for (final (inside, around) in [
        (true, true),
        (false, true),
        (false, false),
      ]) {
        await tester.pumpWidget(
          createHandledView(
            longPresses,
            insideItem: inside,
            aroundItem: around,
          ),
        );
        final gesture = await longPressItem(tester, 0);
        await moveToItem(tester, gesture, 2);
        await release(tester, gesture);
      }
      expect(longPresses, ["inside 0", "around 0", "view"]);
      expect(controller.selectedIndexes, isEmpty);
      expect(notifications, 0);
    });

    testWidgets("While selecting, only one around the item goes before it.",
        (tester) async {
      createController({5});
      final longPresses = <String>[];
      await tester.pumpWidget(createHandledView(longPresses));
      var gesture = await longPressItem(tester, 0);
      await moveToItem(tester, gesture, 2);
      await release(tester, gesture);
      expect(longPresses, ["around 0"]);
      expect(controller.selectedIndexes, {5});

      await tester.pumpWidget(
        createHandledView(longPresses, aroundItem: false),
      );
      gesture = await longPressItem(tester, 0);
      await moveToItem(tester, gesture, 2);
      await release(tester, gesture);
      expect(longPresses, ["around 0"]);
      expect(controller.selectedIndexes, {0, 1, 2, 5});
    });

    testWidgets("At any time, it only goes first before one around the view.",
        (tester) async {
      final longPresses = <String>[];
      for (final (inside, around) in [
        (true, true),
        (false, true),
        (false, false),
      ]) {
        await tester.pumpWidget(
          createHandledView(
            longPresses,
            dragTriggers: const [DragSelectTrigger.longPress()],
            insideItem: inside,
            aroundItem: around,
          ),
        );
        expect(controller.isSelecting, isFalse);
        await release(tester, await longPressItem(tester, 0));
      }
      expect(longPresses, ["inside 0", "around 0"]);
      expect(controller.selectedIndexes, {0});
    });

    testWidgets("Where there's no item, one around the view gets it only then.",
        (tester) async {
      final longPresses = <String>[];
      // Below the 6 items, which are 100 tall.
      tester.view.physicalSize = const Size(800, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Future<void> longPressBelow(DragSelectTrigger trigger) async {
        await tester.pumpWidget(
          createHandledView(longPresses, dragTriggers: [trigger]),
        );
        await tester.longPressAt(const Offset(400, 800));
        await tester.pump();
      }

      await longPressBelow(const DragSelectTrigger.longPress());
      expect(longPresses, isEmpty);
      await longPressBelow(whenSelecting);
      expect(longPresses, ["view"]);

      controller.enterSelectionMode();
      await longPressBelow(whenSelecting);
      expect(longPresses, ["view"]);
      expect(controller.selectedIndexes, isEmpty);
    });

    testWidgets("Twice, it works whenever either allows it.", (tester) async {
      const always = DragSelectTrigger.longPress();
      for (final dragTriggers in [
        [whenSelecting, always],
        [always, whenSelecting],
      ]) {
        await tester.pumpWidget(createView(dragTriggers: dragTriggers));
        controller.clear();
        await tester.pump();
        final gesture = await longPressItem(tester, 1);
        await moveToItem(tester, gesture, 2);
        await release(tester, gesture);
        expect(controller.selectedIndexes, {1, 2});
      }
    });

    testWidgets("A finger that came down before selecting does nothing.",
        (tester) async {
      await tester.pumpWidget(createView(dragTriggers: const [whenSelecting]));
      var gesture = await tester.startGesture(tester.getCenter(_item(1)));
      controller.enterSelectionMode();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await moveToItem(tester, gesture, 3);
      await release(tester, gesture);
      expect(controller.selectedIndexes, isEmpty);

      gesture = await longPressItem(tester, 1);
      await moveToItem(tester, gesture, 3);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {1, 2, 3});
    });

    for (final isBuilt in [true, false]) {
      testWidgets(
          "Clearing before it starts leaves it alone, "
          "${isBuilt ? "once" : "even before"} the view is built again.",
          (tester) async {
        createController({5});
        final longPresses = <String>[];
        await tester.pumpWidget(
          createHandledView(longPresses, aroundItem: false),
        );
        final gesture = await tester.startGesture(tester.getCenter(_item(1)));
        await tester.pump(const Duration(milliseconds: 400));
        controller.clear();
        if (isBuilt) await tester.pump();
        // The long press is due before the next frame.
        await tester.pump(const Duration(milliseconds: 200));
        await moveToItem(tester, gesture, 3);
        await release(tester, gesture);
        expect(controller.selectedIndexes, isEmpty);
        expect(controller.hasActiveDrag, isFalse);
        if (isBuilt) expect(longPresses, ["view"]);

        // Nothing got stuck.
        controller.selectedIndexes = {5};
        await tester.pump();
        final next = await longPressItem(tester, 1);
        await release(tester, next);
        expect(controller.selectedIndexes, {1, 5});
      });
    }

    testWidgets("A drag that unselects everything goes on.", (tester) async {
      createController({1, 2});
      await tester.pumpWidget(
        createView(
          dragBehavior: const DragSelectDrag.selectOrUnselect(),
          dragTriggers: const [whenSelecting],
        ),
      );
      final gesture = await longPressItem(tester, 1);
      await moveToItem(tester, gesture, 2);
      expect(controller.isSelecting, isFalse);
      await moveToItem(tester, gesture, 1);
      expect(controller.selectedIndexes, {2});
      await moveToItem(tester, gesture, 2);
      await release(tester, gesture);
      expect(controller.selectedIndexes, isEmpty);
      expect(controller.hasActiveDrag, isFalse);
    });

    testWidgets("Changing it applies from the next drag on.", (tester) async {
      await tester.pumpWidget(createView());
      var gesture = await longPressItem(tester, 1);
      await tester.pumpWidget(createView(dragTriggers: const [whenSelecting]));
      await moveToItem(tester, gesture, 2);
      expect(controller.selectedIndexes, {1, 2});
      controller.clear();
      await tester.pump();
      await moveToItem(tester, gesture, 3);
      await release(tester, gesture);
      expect(controller.selectedIndexes, isEmpty);

      gesture = await longPressItem(tester, 1);
      await release(tester, gesture);
      expect(controller.selectedIndexes, isEmpty);

      await tester.pumpWidget(createView());
      gesture = await longPressItem(tester, 1);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {1});
    });
  });

  group("With no dragTriggers.", () {
    testWidgets("Dragging selects nothing.", (tester) async {
      await tester.pumpWidget(createView(dragTriggers: const []));
      final gesture = await longPressItem(tester, 1);
      await moveToItem(tester, gesture, 3);
      await release(tester, gesture);
      expect(controller.selectedIndexes, isEmpty);
    });

    testWidgets("The app can handle long presses, inside or around the view.",
        (tester) async {
      final longPresses = <String>[];
      await tester.pumpWidget(
        createApp(
          GestureDetector(
            onLongPress: () => longPresses.add("view"),
            child: DragSelectView(
              controller: controller,
              dragTriggers: const [],
              child: ListView(
                itemExtent: 100,
                children: [
                  _createItem(
                    0,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onLongPress: () => longPresses.add("item"),
                    ),
                  ),
                  _createItem(1),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.longPress(_item(0));
      await tester.longPress(_item(1));
      expect(longPresses, ["item", "view"]);
    });

    testWidgets("The app can handle them around an item while selecting.",
        (tester) async {
      createController({1});
      var longPresses = 0;
      await tester.pumpWidget(
        createView(
          dragTriggers: const [],
          child: ListView(
            itemExtent: 100,
            children: [
              GestureDetector(
                onLongPress: () => longPresses++,
                child: _createItem(0),
              ),
            ],
          ),
        ),
      );
      await tester.longPress(_item(0));
      expect(longPresses, 1);
      await tapItem(tester, 0);
      expect(controller.selectedIndexes, {0, 1});
    });
  });

  group("The warning about having no items.", () {
    /// Long-presses the center of [view] twice, and returns what was printed.
    Future<List<String>> longPressTwice(
      WidgetTester tester,
      Widget view,
    ) async {
      final printed = <String>[];
      final originalDebugPrint = debugPrint;
      debugPrint = (message, {wrapWidth}) => printed.add(message!);
      try {
        await tester.pumpWidget(view);
        for (var i = 0; i < 2; i++) {
          await release(
            tester,
            await longPressAt(tester, const Offset(400, 300)),
          );
        }
      } finally {
        debugPrint = originalDebugPrint;
      }
      return printed;
    }

    testWidgets("Is printed once, and an empty-list message doesn't fail.",
        (tester) async {
      final printed = await longPressTwice(
        tester,
        createView(child: const Center(child: Text("No photos"))),
      );
      expect(printed, [contains("it has no DragSelectItem")]);
      expect(tester.takeException(), isNull);
      expect(controller.selectedIndexes, isEmpty);
    });

    testWidgets("Isn't printed away from the items, if there are some.",
        (tester) async {
      final printed = await longPressTwice(
        tester,
        createView(child: createGrid(itemCount: 1)),
      );
      expect(printed, isEmpty);
    });

    testWidgets("Isn't printed if long presses are the app's.", (tester) async {
      final printed = await longPressTwice(
        tester,
        createView(
          dragTriggers: const [],
          child: const Center(child: Text("No photos")),
        ),
      );
      expect(printed, isEmpty);
    });
  });
}

class _KeptAliveItem extends StatefulWidget {
  const _KeptAliveItem();

  @override
  State<_KeptAliveItem> createState() => _KeptAliveItemState();
}

class _KeptAliveItemState extends State<_KeptAliveItem>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return _createItem(0);
  }
}
