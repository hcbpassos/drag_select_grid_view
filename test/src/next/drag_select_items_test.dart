import 'package:drag_select_grid_view/src/next/drag_select_auto_scroll.dart';
import 'package:drag_select_grid_view/src/next/drag_select_controller.dart';
import 'package:drag_select_grid_view/src/next/drag_select_item.dart';
import 'package:drag_select_grid_view/src/next/drag_select_view.dart';
// Newer versions of Flutter also export it from widgets, but 3.47 doesn't.
// ignore: unnecessary_import
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Dragging to where there's no item. The rest of the gestures are tested with
/// the view.
void main() {
  late DragSelectController controller;

  setUp(() => controller = DragSelectController());

  // While it scrolls, a drag beyond the edge goes on at the edge.
  const noAutoScroll = DragSelectAutoScroll.steady(hotspotExtent: 0);

  Finder item(int index) => find.byKey(ValueKey(index));

  Widget createItem(int index) => DragSelectItem(
        key: ValueKey(index),
        index: index,
        builder: (_, __) => SizedBox.expand(child: Text("$index")),
      );

  Widget createView(Widget child) => MaterialApp(
        home: DragSelectView(
          controller: controller,
          autoScroll: noAutoScroll,
          child: child,
        ),
      );

  /// A grid with 4 items per line, so that 10 items leave the last line with
  /// only the items 8 and 9.
  Widget createGrid({
    int itemCount = 10,
    Axis scrollDirection = Axis.vertical,
    bool reverse = false,
    double spacing = 0,
    EdgeInsets padding = EdgeInsets.zero,
  }) =>
      GridView.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          mainAxisExtent: 100,
          mainAxisSpacing: spacing,
          crossAxisSpacing: spacing,
        ),
        padding: padding,
        scrollDirection: scrollDirection,
        reverse: reverse,
        itemCount: itemCount,
        itemBuilder: (_, i) => createItem(i),
      );

  Set<int> range(int first, int last) =>
      {for (var i = first; i <= last; i++) i};

  /// Long-presses the item at [index], goes straight to each of [positions],
  /// and returns what was selected at each one.
  Future<List<Set<int>>> dragFrom(
    WidgetTester tester,
    int index,
    List<Offset> positions,
  ) async {
    final gesture = await tester.startGesture(tester.getCenter(item(index)));
    await tester.pump(const Duration(seconds: 1));
    final selections = <Set<int>>[];
    for (final position in positions) {
      await gesture.moveTo(position);
      await tester.pump();
      selections.add(controller.selectedIndexes);
    }
    await gesture.up();
    await tester.pump();
    return selections;
  }

  group("Dragging to empty space in a partial last row.", () {
    testWidgets("Beside the last item, selects up to it.", (tester) async {
      await tester.pumpWidget(createView(createGrid()));
      expect(
        await dragFrom(tester, 0, [const Offset(500, 250)]),
        [range(0, 9)],
      );
    });

    testWidgets("Beside the last item, from its row, selects up to it.",
        (tester) async {
      await tester.pumpWidget(createView(createGrid()));
      expect(
        await dragFrom(tester, 8, [const Offset(500, 250)]),
        [
          {8, 9},
        ],
      );
    });

    testWidgets("Below all items, selects up to the last one.", (tester) async {
      await tester.pumpWidget(createView(createGrid()));
      expect(
        await dragFrom(tester, 5, [const Offset(100, 400)]),
        [range(5, 9)],
      );
    });

    testWidgets("Above all items, selects up to the first one.",
        (tester) async {
      await tester.pumpWidget(createView(createGrid()));
      expect(
        await dragFrom(tester, 9, [const Offset(300, -50)]),
        [range(0, 9)],
      );
    });

    testWidgets("Coming back pulls the drag back.", (tester) async {
      await tester.pumpWidget(createView(createGrid()));
      expect(
        await dragFrom(tester, 5, [
          const Offset(700, 250),
          tester.getCenter(item(6)),
        ]),
        [range(5, 9), range(5, 6)],
      );
    });
  });

  group("Dragging to empty space along the grid's axes.", () {
    for (final textDirection in TextDirection.values) {
      for (final scrollDirection in Axis.values) {
        for (final reverse in [false, true]) {
          testWidgets(
              "Works with ${textDirection.name}, ${scrollDirection.name} and "
              "reverse: $reverse.", (tester) async {
            // Inside the view, because what counts is the grid's direction.
            await tester.pumpWidget(
              createView(
                Directionality(
                  textDirection: textDirection,
                  child: createGrid(
                    scrollDirection: scrollDirection,
                    reverse: reverse,
                    padding: const EdgeInsets.all(20),
                    spacing: 10,
                  ),
                ),
              ),
            );
            Offset centerOf(int index) => tester.getCenter(item(index));
            final toNextLine = centerOf(5) - centerOf(1);
            final toNextInLine = centerOf(1) - centerOf(0);

            expect(
              await dragFrom(tester, 5, [
                // Past the last line, level with its first item,
                centerOf(8) + toNextLine,
                // between two items of the second line,
                centerOf(6) + toNextInLine / 2,
                // back on the item,
                centerOf(5),
                // in the last line, beside the last item,
                centerOf(9) + toNextInLine * 2,
                centerOf(5),
                // in the padding before the first line, level with its last
                // item,
                centerOf(3) - toNextLine * 0.55,
              ]),
              [
                range(5, 9),
                range(5, 9),
                {5},
                range(5, 9),
                {5},
                range(0, 5),
              ],
            );
          });
        }
      }
    }

    testWidgets("Between two items, stays at the last one it reached.",
        (tester) async {
      await tester.pumpWidget(
        createView(createGrid(scrollDirection: Axis.horizontal, spacing: 20)),
      );
      final gap = (tester.getCenter(item(2)) + tester.getCenter(item(3))) / 2;
      expect(
        await dragFrom(tester, 0, [tester.getCenter(item(1)), gap]),
        [
          {0, 1},
          {0, 1},
        ],
      );
    });
  });

  testWidgets("Only the two ends count with several sections.", (tester) async {
    SliverGrid createSection(int firstIndex, int count) => SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisExtent: 100,
          ),
          itemCount: count,
          itemBuilder: (_, i) => createItem(firstIndex + i),
        );
    Widget createHeader(String text) => SliverToBoxAdapter(
          child: SizedBox(height: 50, child: Text(text)),
        );
    await tester.pumpWidget(
      createView(
        CustomScrollView(
          slivers: [
            createHeader("First"),
            createSection(0, 6),
            createHeader("Second"),
            createSection(6, 5),
            createHeader("End"),
          ],
        ),
      ),
    );
    expect(
      await dragFrom(tester, 1, [
        tester.getCenter(find.text("Second")),
        // Beside the last item of the first section.
        tester.getCenter(item(5)) + const Offset(300, 0),
        tester.getCenter(find.text("End")),
        tester.getCenter(find.text("First")),
      ]),
      [
        {1},
        {1},
        range(1, 10),
        {0, 1},
      ],
    );
  });

  testWidgets("Rows that scroll sideways count as lines.", (tester) async {
    await tester.pumpWidget(
      createView(
        ListView(
          itemExtent: 100,
          children: [
            for (final (firstIndex, count) in [(0, 2), (2, 3)])
              ListView(
                scrollDirection: Axis.horizontal,
                itemExtent: 100,
                children: [
                  for (var i = 0; i < count; i++) createItem(firstIndex + i),
                ],
              ),
          ],
        ),
      ),
    );
    expect(
      await dragFrom(tester, 0, [
        // Beside the first row's last item, beside the second's, and below.
        const Offset(700, 50),
        const Offset(700, 150),
        const Offset(50, 50),
        const Offset(50, 400),
      ]),
      [
        {0},
        range(0, 4),
        {0},
        range(0, 4),
      ],
    );
  });

  group("Items that aren't in sight.", () {
    testWidgets("Aren't reached from outside the view.", (tester) async {
      final scrollController = ScrollController(initialScrollOffset: 1000);
      addTearDown(scrollController.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              height: 300,
              child: DragSelectView(
                controller: controller,
                autoScroll: noAutoScroll,
                child: GridView.count(
                  controller: scrollController,
                  crossAxisCount: 4,
                  childAspectRatio: 2,
                  // They end within what's laid out beyond the visible area.
                  children: [for (var i = 0; i < 56; i++) createItem(i)],
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.byKey(const ValueKey(55), skipOffstage: false), findsOne);
      expect(
        await dragFrom(tester, 45, [
          const Offset(300, 599),
          const Offset(300, 1),
        ]),
        [
          {45},
          {45},
        ],
      );
    });

    testWidgets("Aren't reached from a bar over or below the grid.",
        (tester) async {
      await tester.pumpWidget(
        createView(
          Column(
            children: [
              SizedBox(height: 150, child: createGrid()),
              const Expanded(child: Center(child: Text("Bar"))),
            ],
          ),
        ),
      );
      // The last line, from 200 to 300, is laid out behind the bar.
      expect(
        await dragFrom(tester, 1, [const Offset(500, 450)]),
        [
          {1},
        ],
      );
    });

    testWidgets("Aren't reached when their line starts at the edge.",
        (tester) async {
      await tester.pumpWidget(
        createView(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(height: 200, child: createGrid()),
          ),
        ),
      );

      // Items 8 and 9 are laid out right below the edge.
      expect(
        await dragFrom(tester, 1, [const Offset(500, 400)]),
        [
          {1},
        ],
      );
    });

    testWidgets("Don't count as an end in a hidden section.", (tester) async {
      Widget createSection(int firstIndex) => SliverFixedExtentList.builder(
            itemExtent: 50,
            itemCount: 3,
            itemBuilder: (_, i) => createItem(firstIndex + i),
          );

      // The hidden section repeats an index, which only visible items can't do.
      await tester.pumpWidget(
        createView(
          CustomScrollView(
            slivers: [
              createSection(0),
              SliverOffstage(sliver: createSection(2)),
            ],
          ),
        ),
      );
      final gesture = await tester.startGesture(const Offset(300, 75));
      await tester.pump(const Duration(seconds: 1));
      await gesture.moveTo(const Offset(300, 500));
      expect(controller.selectedIndexes, {1, 2});
      await gesture.up();
      await tester.pump();
    });

    testWidgets("Don't count as an end when they're kept alive.",
        (tester) async {
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);
      await tester.pumpWidget(
        createView(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              height: 300,
              child: ListView.builder(
                controller: scrollController,
                scrollCacheExtent: const ScrollCacheExtent.pixels(0),
                itemExtent: 100,
                itemCount: 100,
                itemBuilder: (_, i) => i == 0 || i == 99
                    ? _KeptAlive(child: createItem(i))
                    : createItem(i),
              ),
            ),
          ),
        ),
      );
      scrollController.jumpTo(scrollController.position.maxScrollExtent);
      await tester.pump();
      scrollController.jumpTo(1000);
      await tester.pump();
      for (final keptAlive in [0, 99]) {
        expect(
          find.byKey(ValueKey(keptAlive), skipOffstage: false),
          findsOne,
        );
      }

      // Only 10, 11 and 12 are laid out, so they're the ends.
      expect(
        await dragFrom(tester, 11, [
          const Offset(300, 500),
          const Offset(300, -50),
        ]),
        [
          {11, 12},
          {10, 11},
        ],
      );
    });
  });

  group("When the list gets shorter during a drag.", () {
    late List<bool> isLocked;
    late ScrollController scrollController;
    late StateSetter setAppState;

    void setCount(int count) => isLocked = List.filled(count, false);

    setUp(() {
      setCount(100);
      scrollController = ScrollController();
      addTearDown(scrollController.dispose);
    });

    SliverGrid createSliver({int firstIndex = 0, int? count}) =>
        SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisExtent: 100,
          ),
          itemCount: count ?? isLocked.length,
          itemBuilder: (_, i) => createItem(firstIndex + i),
        );

    /// Shows what [createSlivers] returns, or the items in 4 columns.
    ///
    /// Its `canSelect` reads the list, so it fails past the end of it.
    Future<void> pumpList(
      WidgetTester tester, {
      List<Widget> Function()? createSlivers,
      DragSelectAutoScroll autoScroll = noAutoScroll,
      double offset = 0,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DragSelectView(
            controller: controller,
            autoScroll: autoScroll,
            canSelect: (i) => !isLocked[i],
            child: StatefulBuilder(
              builder: (_, setState) {
                setAppState = setState;
                return CustomScrollView(
                  controller: scrollController,
                  slivers: createSlivers?.call() ?? [createSliver()],
                );
              },
            ),
          ),
        ),
      );
      scrollController.jumpTo(offset);
      await tester.pump();
    }

    Future<void> resize(WidgetTester tester, int count) async {
      setAppState(() => setCount(count));
      await tester.pump();
    }

    Future<TestGesture> longPress(WidgetTester tester, int index) async {
      final gesture = await tester.startGesture(tester.getCenter(item(index)));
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

    Future<void> moveToItem(
      WidgetTester tester,
      TestGesture gesture,
      int index,
    ) =>
        moveTo(tester, gesture, tester.getCenter(item(index)));

    testWidgets("Forwards, stops at the new end with the finger still.",
        (tester) async {
      setCount(20);
      await pumpList(tester);
      final gesture = await longPress(tester, 1);
      await moveToItem(tester, gesture, 14);
      expect(controller.selectedIndexes, range(1, 14));

      await resize(tester, 6);
      expect(controller.selectedIndexes, range(1, 5));
      await moveToItem(tester, gesture, 4);
      expect(controller.selectedIndexes, range(1, 4));
      await gesture.up();
    });

    testWidgets("Goes on over the items that are added later.", (tester) async {
      setCount(20);
      await pumpList(tester);
      final gesture = await longPress(tester, 1);
      await moveToItem(tester, gesture, 14);
      await resize(tester, 6);
      await resize(tester, 20);
      expect(controller.selectedIndexes, range(1, 14));
      await moveToItem(tester, gesture, 17);
      expect(controller.selectedIndexes, range(1, 17));
      await gesture.up();
    });

    testWidgets("Backwards, doesn't ask again about a start that's gone.",
        (tester) async {
      setCount(20);
      await pumpList(tester);
      final gesture = await longPress(tester, 18);
      await moveToItem(tester, gesture, 14);
      await resize(tester, 6);
      // Up to the last item, over the ones in between, which are gone. What the
      // drag had selected stays.
      expect(controller.selectedIndexes, {5, ...range(14, 18)});
      await moveToItem(tester, gesture, 2);
      expect(controller.selectedIndexes, {...range(2, 5), ...range(14, 18)});
      await gesture.up();
    });

    testWidgets("Below where it started, before the finger moved.",
        (tester) async {
      setCount(20);
      await pumpList(tester);
      final gesture = await longPress(tester, 14);
      await resize(tester, 6);
      expect(controller.selectedIndexes, {14});
      await moveToItem(tester, gesture, 3);
      expect(controller.selectedIndexes, {3, 4, 5, 14});
      await gesture.up();
    });

    testWidgets("Below where it started, after going forwards from there.",
        (tester) async {
      setCount(20);
      await pumpList(tester);
      final gesture = await longPress(tester, 12);
      await moveToItem(tester, gesture, 18);
      await resize(tester, 6);
      await moveToItem(tester, gesture, 3);
      expect(controller.selectedIndexes, {3, 4, 5, 12});
      await gesture.up();
    });

    testWidgets("Where it can't be seen, below where it started.",
        (tester) async {
      await pumpList(tester, offset: 1900);
      final gesture = await longPress(tester, 90);
      await moveToItem(tester, gesture, 81);
      scrollController.jumpTo(0);
      await tester.pump();
      final selected = controller.selectedIndexes;
      expect(selected, contains(90));

      // Only what can be scrolled changes.
      await resize(tester, 60);
      await moveToItem(tester, gesture, 1);
      expect(controller.selectedIndexes, range(1, 90));
      await gesture.up();
    });

    testWidgets("Before a tall footer, so that there's still more to scroll.",
        (tester) async {
      setCount(20);
      await pumpList(
        tester,
        createSlivers: () => [
          createSliver(),
          const SliverToBoxAdapter(child: SizedBox(height: 2000)),
        ],
      );
      final gesture = await longPress(tester, 18);
      await moveToItem(tester, gesture, 14);
      await resize(tester, 6);
      expect(scrollController.position.extentAfter, greaterThan(0));
      await moveToItem(tester, gesture, 2);
      expect(controller.selectedIndexes, {...range(2, 5), ...range(14, 18)});
      await gesture.up();
    });

    testWidgets("In several sections, with the finger on a header.",
        (tester) async {
      setCount(20);
      await pumpList(
        tester,
        createSlivers: () => [
          createSliver(count: 4),
          const SliverToBoxAdapter(
            child: SizedBox(height: 100, child: Text("Header")),
          ),
          createSliver(firstIndex: 4, count: isLocked.length - 4),
        ],
      );
      final gesture = await longPress(tester, 1);
      await moveToItem(tester, gesture, 14);
      await moveTo(tester, gesture, tester.getCenter(find.text("Header")));
      expect(controller.selectedIndexes, range(1, 14));

      await resize(tester, 7);
      expect(controller.selectedIndexes, range(1, 6));
      // On the header, without the second section.
      await resize(tester, 4);
      expect(controller.selectedIndexes, range(1, 3));
      await gesture.up();
    });

    testWidgets("In a list that doesn't scroll.", (tester) async {
      late StateSetter setCountState;
      setCount(6);
      await tester.pumpWidget(
        MaterialApp(
          home: DragSelectView(
            controller: controller,
            canSelect: (i) => !isLocked[i],
            child: StatefulBuilder(
              builder: (_, setState) {
                setCountState = setState;
                return Column(
                  children: [
                    for (var i = 0; i < isLocked.length; i++)
                      SizedBox(height: 100, child: createItem(i)),
                  ],
                );
              },
            ),
          ),
        ),
      );
      final gesture = await longPress(tester, 5);
      await moveToItem(tester, gesture, 4);
      setCountState(() => setCount(3));
      await tester.pump();
      await moveToItem(tester, gesture, 1);
      expect(controller.selectedIndexes, {1, 2, 4, 5});
      await gesture.up();
    });

    testWidgets("To nothing, and then grows to fewer items.", (tester) async {
      await pumpList(tester, offset: 1900);
      final gesture = await longPress(tester, 90);
      await moveToItem(tester, gesture, 85);
      await resize(tester, 0);
      expect(controller.selectedIndexes, range(85, 90));
      await moveTo(tester, gesture, const Offset(300, 150));
      expect(controller.selectedIndexes, range(85, 90));

      // More than what fits, so the end isn't in sight.
      await resize(tester, 60);
      expect(controller.selectedIndexes, isNot(contains(60)));
      await moveToItem(tester, gesture, 1);
      expect(controller.selectedIndexes, containsAll(range(1, 20)));
      expect(controller.selectedIndexes, isNot(contains(60)));
      await gesture.up();
    });

    testWidgets("While auto-scrolling, below where it started.",
        (tester) async {
      await pumpList(
        tester,
        offset: 1000,
        autoScroll: const DragSelectAutoScroll.steady(),
      );
      final gesture = await longPress(tester, 53);
      await moveTo(tester, gesture, const Offset(700, 590));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final offset = scrollController.offset;
      expect(offset, greaterThan(1000));

      // It's now scrolled far beyond the end, from where it settles.
      setAppState(() => setCount(30));
      await tester.pumpAndSettle();
      expect(scrollController.offset, 200);
      expect(controller.selectedIndexes, {29, 53});
      await moveToItem(tester, gesture, 25);
      expect(controller.selectedIndexes, {...range(25, 29), 53});
      await gesture.up();
    });

    testWidgets("While auto-scrolling to the start.", (tester) async {
      await pumpList(
        tester,
        offset: 1000,
        autoScroll: const DragSelectAutoScroll.steady(),
      );
      final gesture = await longPress(tester, 53);
      await moveTo(tester, gesture, const Offset(300, 10));
      await tester.pump(const Duration(milliseconds: 100));
      setAppState(() => setCount(30));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(scrollController.offset, 0);
      expect(controller.selectedIndexes, containsAll(range(1, 29)));
      expect(controller.selectedIndexes, isNot(contains(30)));
      await gesture.up();
    });

    testWidgets("While auto-scrolling, to nothing, and then grows again.",
        (tester) async {
      await pumpList(
        tester,
        offset: 1900,
        autoScroll: const DragSelectAutoScroll.steady(),
      );
      final gesture = await longPress(tester, 90);
      await moveTo(tester, gesture, const Offset(300, 10));
      for (final count in [0, 60]) {
        setAppState(() => setCount(count));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await moveToItem(tester, gesture, 1);
      expect(controller.selectedIndexes, containsAll([1, 90]));
      expect(controller.selectedIndexes, isNot(contains(60)));
      await gesture.up();
    });

    testWidgets("Keeps what was selected before the drag, even past the end.",
        (tester) async {
      setCount(20);
      controller.selectedIndexes = {0, 17};
      await pumpList(tester);
      final gesture = await longPress(tester, 2);
      await moveToItem(tester, gesture, 18);
      await resize(tester, 6);
      expect(controller.selectedIndexes, {0, ...range(2, 5), 17});
      await gesture.up();
    });

    testWidgets("The app can delete the selected items and clear at once.",
        (tester) async {
      setCount(20);
      await pumpList(tester);
      var gesture = await longPress(tester, 18);
      await moveToItem(tester, gesture, 9);
      setAppState(() {
        setCount(isLocked.length - controller.selectedIndexes.length);
        controller.clear();
      });
      await tester.pump();
      expect(isLocked, hasLength(10));
      await moveToItem(tester, gesture, 2);
      expect(controller.selectedIndexes, isEmpty);
      await gesture.up();
      await tester.pump();

      // The next drag starts over.
      gesture = await longPress(tester, 9);
      await moveToItem(tester, gesture, 7);
      expect(controller.selectedIndexes, {7, 8, 9});
      await gesture.up();
    });

    testWidgets("Other items in the same number change nothing.",
        (tester) async {
      setCount(20);
      await pumpList(tester);
      final gesture = await longPress(tester, 1);
      await moveToItem(tester, gesture, 6);
      await resize(tester, 20);
      expect(controller.selectedIndexes, range(1, 6));
      await moveToItem(tester, gesture, 9);
      expect(controller.selectedIndexes, range(1, 9));
      await gesture.up();
    });
  });

  group("Items that are only scrolled away aren't gone.", () {
    late ScrollController scrollController;

    setUp(() => scrollController = ScrollController());
    tearDown(() => scrollController.dispose());

    /// 20 items, a header of [headerHeight], and 40 more, all in the same lazy
    /// list, so that nothing after the header is built until it's close.
    Widget createList(double headerHeight) => ListView.builder(
          controller: scrollController,
          itemCount: 61,
          itemBuilder: (_, i) => SizedBox(
            height: i == 20 ? headerHeight : 100,
            child: i == 20 ? null : createItem(i < 20 ? i : i - 1),
          ),
        );

    testWidgets("A jump over some selects them too.", (tester) async {
      await tester.pumpWidget(createView(createList(100)));
      scrollController.jumpTo(4000);
      await tester.pump();
      final gesture = await tester.startGesture(const Offset(300, 350));
      await tester.pump(const Duration(seconds: 1));
      final start = controller.selectedIndexes.single;
      await gesture.moveTo(const Offset(300, 250));
      scrollController.jumpTo(500);
      await tester.pump();
      expect(controller.selectedIndexes, range(7, start));
      await gesture.up();
    });

    testWidgets("So does one to before a tall header.", (tester) async {
      await tester.pumpWidget(createView(createList(1500)));
      scrollController.jumpTo(3700);
      await tester.pump();
      final gesture = await tester.startGesture(const Offset(300, 350));
      await tester.pump(const Duration(seconds: 1));
      expect(controller.selectedIndexes, {25});
      await gesture.moveTo(const Offset(300, 450));
      await tester.pump();

      // The header is under the finger, and nothing after it is built.
      scrollController.jumpTo(1700);
      await tester.pump();
      expect(find.byKey(const ValueKey(20), skipOffstage: false), findsNothing);
      expect(controller.selectedIndexes, {25, 26});
      await gesture.moveTo(const Offset(300, 460));
      await tester.pump();
      expect(controller.selectedIndexes, {25, 26});

      await gesture.moveTo(tester.getCenter(item(18)));
      await tester.pump();
      expect(controller.selectedIndexes, range(18, 25));
      await gesture.up();
    });

    testWidgets("Nor are the ones that go when the view gets smaller.",
        (tester) async {
      Widget create(double height) => createView(
            Align(
              alignment: Alignment.topLeft,
              child: SizedBox(height: height, child: createList(100)),
            ),
          );
      await tester.pumpWidget(create(600));
      final gesture = await tester.startGesture(tester.getCenter(item(5)));
      await tester.pump(const Duration(seconds: 1));

      await tester.pumpWidget(create(150));
      expect(find.byKey(const ValueKey(5), skipOffstage: false), findsNothing);
      await gesture.moveTo(tester.getCenter(item(0)));
      await tester.pump();
      expect(controller.selectedIndexes, range(0, 5));
      await gesture.up();
    });

    testWidgets("Nor are the ones that were hidden, once they're shown.",
        (tester) async {
      Widget create({required bool isSecondHidden}) => createView(
            Column(
              children: [
                for (final (firstIndex, isHidden) in [
                  (0, false),
                  (3, isSecondHidden),
                ])
                  Offstage(
                    offstage: isHidden,
                    child: Column(
                      children: [
                        for (var i = 0; i < 3; i++)
                          SizedBox(
                            height: 100,
                            child: createItem(firstIndex + i),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          );
      await tester.pumpWidget(create(isSecondHidden: true));
      final gesture = await tester.startGesture(tester.getCenter(item(1)));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(create(isSecondHidden: false));
      await gesture.moveTo(tester.getCenter(item(4)));
      await tester.pump();
      expect(controller.selectedIndexes, range(1, 4));
      await gesture.up();
    });

    testWidgets("Going up past a tall header, one isn't reached too early.",
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DragSelectView(
            controller: controller,
            child: createList(1500),
          ),
        ),
      );
      scrollController.jumpTo(3400);
      await tester.pump();
      // From 21, and up to 20, the first one after the header.
      final gesture = await tester.startGesture(const Offset(300, 250));
      await tester.pump(const Duration(seconds: 1));
      expect(controller.selectedIndexes, {21});
      await gesture.moveTo(const Offset(300, 10));
      await tester.pump();

      while (scrollController.offset > 2000) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(controller.selectedIndexes, {20, 21});
      }
      while (scrollController.offset > 1900) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump();
      expect(controller.selectedIndexes, contains(19));
      await gesture.up();
    });
  });
}

class _KeptAlive extends StatefulWidget {
  const _KeptAlive({required this.child});

  final Widget child;

  @override
  State<_KeptAlive> createState() => _KeptAliveState();
}

class _KeptAliveState extends State<_KeptAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
