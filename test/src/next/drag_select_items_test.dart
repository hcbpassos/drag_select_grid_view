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
