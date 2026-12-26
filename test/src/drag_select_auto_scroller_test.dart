import 'dart:math' as math;

import 'package:drag_select_grid_view/drag_select_grid_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 4,
  mainAxisExtent: 100,
);

/// The screen is 800 wide and 600 tall, so these are in its first column, near
/// its edges.
const _atTop = Offset(100, 10);
const _atBottom = Offset(100, 590);
const _atCenter = Offset(100, 310);

/// What a tenth of a second scrolls.
const _step = 50.0;

Widget _createItem(int index) => DragSelectItem(
      key: ValueKey(index),
      index: index,
      builder: (_, __) => SizedBox.expand(child: Text("$index")),
    );

SliverGrid _createSection(int firstIndex, int count) => SliverGrid.builder(
      gridDelegate: _gridDelegate,
      itemCount: count,
      itemBuilder: (_, i) => _createItem(firstIndex + i),
    );

Widget _createHeader({double height = 100}) =>
    SliverToBoxAdapter(child: SizedBox(height: height));

Set<int> _range(int first, int last) => {for (var i = first; i <= last; i++) i};

/// The index of the item that's at [position] on the screen.
int? _itemAt(WidgetTester tester, Offset position) {
  for (final element in find.byType(DragSelectItem).evaluate()) {
    final item = find.byWidget(element.widget);
    if (tester.getRect(item).contains(position)) {
      return (element.widget as DragSelectItem).index;
    }
  }
  return null;
}

void main() {
  late DragSelectController controller;
  late ScrollController scrollController;

  setUp(() {
    controller = DragSelectController();
    scrollController = ScrollController();
    addTearDown(scrollController.dispose);
  });

  void startAt(double offset) {
    scrollController = ScrollController(initialScrollOffset: offset);
    addTearDown(scrollController.dispose);
  }

  /// A grid with 4 columns of items 200 wide and 100 tall. With 100 items, it
  /// scrolls up to 1900.
  Widget createGrid({
    int itemCount = 100,
    Axis scrollDirection = Axis.vertical,
    bool reverse = false,
    bool shrinkWrap = false,
    ScrollPhysics? physics,
    ScrollController? controller,
  }) =>
      GridView.builder(
        gridDelegate: _gridDelegate,
        controller: controller ?? scrollController,
        scrollDirection: scrollDirection,
        reverse: reverse,
        shrinkWrap: shrinkWrap,
        physics: physics,
        itemCount: itemCount,
        itemBuilder: (_, i) => _createItem(i),
      );

  Widget createScrollView(List<Widget> slivers) =>
      CustomScrollView(controller: scrollController, slivers: slivers);

  Widget createView({
    Key? key,
    DragSelectAutoScroll autoScroll = const DragSelectAutoScroll.steady(),
    List<DragSelectTrigger> dragTriggers = const [
      DragSelectTrigger.longPress(),
    ],
    Widget? child,
  }) =>
      DragSelectView(
        key: key,
        controller: controller,
        dragTriggers: dragTriggers,
        autoScroll: autoScroll,
        child: child ?? createGrid(),
      );

  Future<void> pumpApp(WidgetTester tester, Widget home) =>
      tester.pumpWidget(MaterialApp(home: Material(child: home)));

  Future<TestGesture> longPressAt(WidgetTester tester, Offset position) async {
    final gesture = await tester.startGesture(position);
    await tester.pump(const Duration(seconds: 1));
    return gesture;
  }

  /// Moves the finger there. The time to scroll counts from now on.
  Future<void> moveTo(
    WidgetTester tester,
    TestGesture gesture,
    Offset position,
  ) async {
    await gesture.moveTo(position);
    await tester.pump();
  }

  Future<TestGesture> drag(
    WidgetTester tester, {
    Offset from = _atCenter,
    required Offset to,
  }) async {
    final gesture = await longPressAt(tester, from);
    await moveTo(tester, gesture, to);
    return gesture;
  }

  /// Lets [count] steps go by, of [_step] each.
  Future<void> pumpSteps(WidgetTester tester, [int count = 1]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Checks that nothing scrolls anymore, and that nothing asks for frames.
  Future<void> expectStopped(
    WidgetTester tester, [
    ScrollController? controller,
  ]) async {
    final offset = (controller ?? scrollController).offset;
    await tester.pump();
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.binding.transientCallbackCount, 0);
    await pumpSteps(tester, 2);
    expect((controller ?? scrollController).offset, offset);
  }

  group("The speed.", () {
    for (final milliseconds in [8, 16, 40]) {
      testWidgets(
          "Is 500 pixels per second with a frame every $milliseconds ms.",
          (tester) async {
        await pumpApp(tester, createView());
        final gesture = await drag(tester, to: _atBottom);
        for (var time = 0; time < 800; time += milliseconds) {
          await tester.pump(Duration(milliseconds: milliseconds));
        }
        expect(scrollController.offset, moreOrLessEquals(400));
        await gesture.up();
      });
    }

    testWidgets("Doesn't make the content leap after a long frame.",
        (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      await tester.pump(const Duration(seconds: 2));
      expect(scrollController.offset, _step);
      await gesture.up();
    });
  });

  group("The direction.", () {
    for (final textDirection in TextDirection.values) {
      for (final axis in Axis.values) {
        for (final reverse in [false, true]) {
          testWidgets(
              "Is towards the finger with ${textDirection.name}, ${axis.name} "
              "and reverse: $reverse.", (tester) async {
            startAt(500);
            await pumpApp(
              tester,
              Directionality(
                textDirection: textDirection,
                child: createView(
                  child: createGrid(scrollDirection: axis, reverse: reverse),
                ),
              ),
            );
            final (start, end) = switch (axis) {
              Axis.vertical => (const Offset(300, 5), const Offset(300, 595)),
              Axis.horizontal => (const Offset(5, 300), const Offset(795, 300)),
            };
            final endIsForward = switch (axis) {
              Axis.vertical => !reverse,
              Axis.horizontal => (textDirection == TextDirection.ltr) ^ reverse,
            };

            final gesture = await drag(
              tester,
              from: const Offset(410, 310),
              to: end,
            );
            await pumpSteps(tester, 2);
            expect(scrollController.offset, endIsForward ? 600 : 400);

            await moveTo(tester, gesture, start);
            await pumpSteps(tester, 3);
            expect(scrollController.offset, endIsForward ? 450 : 550);
            await gesture.up();
          });
        }
      }
    }
  });

  group("The hotspot.", () {
    Future<double> scrolledAt(
      WidgetTester tester,
      Offset position, {
      double hotspotExtent = 64,
    }) async {
      startAt(500);
      await pumpApp(
        tester,
        createView(
          key: UniqueKey(),
          autoScroll: DragSelectAutoScroll.steady(hotspotExtent: hotspotExtent),
        ),
      );
      final gesture = await drag(tester, to: position);
      await pumpSteps(tester);
      final scrolled = scrollController.offset - 500;
      await gesture.up();
      await tester.pump();
      return scrolled;
    }

    testWidgets("Is 64 from each edge, and beyond it.", (tester) async {
      expect(await scrolledAt(tester, const Offset(100, 65)), 0);
      expect(await scrolledAt(tester, const Offset(100, 64)), -_step);
      expect(await scrolledAt(tester, const Offset(100, -50)), -_step);
      expect(await scrolledAt(tester, const Offset(100, 536)), 0);
      expect(await scrolledAt(tester, const Offset(100, 537)), _step);
      expect(await scrolledAt(tester, const Offset(100, 650)), _step);
    });

    testWidgets("Can have another extent.", (tester) async {
      Future<double> at(double y) =>
          scrolledAt(tester, Offset(100, y), hotspotExtent: 100);
      expect(await at(101), 0);
      expect(await at(100), -_step);
      expect(await at(500), 0);
      expect(await at(501), _step);
    });

    testWidgets("Is off with an extent of 0, even beyond the edge.",
        (tester) async {
      Future<double> at(double y) =>
          scrolledAt(tester, Offset(100, y), hotspotExtent: 0);
      expect(await at(0), 0);
      expect(await at(-50), 0);
      expect(await at(599), 0);
      expect(await at(650), 0);
    });

    testWidgets("Only counts once the finger moves.", (tester) async {
      startAt(500);
      await pumpApp(tester, createView());
      final gesture = await longPressAt(tester, _atBottom);
      await expectStopped(tester);

      await moveTo(tester, gesture, _atBottom + const Offset(1, 0));
      await pumpSteps(tester);
      expect(scrollController.offset, 500 + _step);
      await gesture.up();
    });

    testWidgets("Is the top one where both overlap.", (tester) async {
      startAt(500);
      await pumpApp(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(height: 100, child: createView()),
        ),
      );
      final gesture = await drag(
        tester,
        from: const Offset(100, 50),
        to: const Offset(100, 60),
      );
      await pumpSteps(tester);
      expect(scrollController.offset, 500 - _step);
      await moveTo(tester, gesture, const Offset(100, 70));
      await pumpSteps(tester);
      expect(scrollController.offset, 500);
      await gesture.up();
    });

    testWidgets("Is at the end of the part that's visible.", (tester) async {
      // The last 200 of the grid are below the screen.
      await pumpApp(
        tester,
        SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 200),
              SizedBox(height: 600, child: createView()),
            ],
          ),
        ),
      );
      final gesture = await drag(tester, to: const Offset(100, 530));
      await expectStopped(tester);
      await moveTo(tester, gesture, const Offset(100, 540));
      await pumpSteps(tester);
      expect(scrollController.offset, _step);
      await gesture.up();
    });

    testWidgets("Is below a pinned header.", (tester) async {
      startAt(500);
      await pumpApp(
        tester,
        createView(
          child: createScrollView([
            const SliverPersistentHeader(pinned: true, delegate: _Header(150)),
            _createSection(0, 100),
          ]),
        ),
      );
      final gesture = await drag(tester, to: const Offset(100, 215));
      await expectStopped(tester);
      await moveTo(tester, gesture, const Offset(100, 214));
      await pumpSteps(tester);
      expect(scrollController.offset, 500 - _step);

      // On the header, the drag goes on right below it.
      await moveTo(tester, gesture, const Offset(100, 50));
      await pumpSteps(tester, 4);
      expect(scrollController.offset, 250);
      // The items start at 150, so this is in the line from 200 to 300.
      expect(controller.selectedIndexes.reduce((a, b) => a < b ? a : b), 8);

      await pumpSteps(tester, 10);
      expect(scrollController.offset, 0);
      expect(controller.selectedIndexes, contains(0));
      await gesture.up();
    });
  });

  group("Headers that stay.", () {
    const pinned = SliverPersistentHeader(pinned: true, delegate: _Header(80));
    const appBar = SliverAppBar(pinned: true, expandedHeight: 250);

    /// Drags to [y] and lets it scroll back to the start. Checks that at every
    /// step the drag is at the line below [headerExtent] or the one before it,
    /// and that it never stops.
    Future<void> expectToScrollBack(
      WidgetTester tester,
      List<Widget> slivers, {
      required double y,
      required double headerExtent,
    }) async {
      startAt(1500);
      await pumpApp(tester, createView(child: createScrollView(slivers)));
      final gesture = await drag(
        tester,
        from: const Offset(100, 450),
        to: Offset(100, y),
      );
      final edge = y < headerExtent ? headerExtent : y;
      while (scrollController.offset > 0) {
        final before = scrollController.offset;
        await tester.pump(const Duration(milliseconds: 40));
        expect(scrollController.offset, lessThan(before));

        final first =
            controller.selectedIndexes.reduce((a, b) => a < b ? a : b);
        final item = find.byKey(ValueKey(first));
        expect(tester.getTopLeft(item).dy, inInclusiveRange(edge - 100, 251));
      }
      expect(controller.selectedIndexes, contains(0));
      await gesture.up();
      await tester.pump();
    }

    for (final y in [30.0, 100.0, 140.0]) {
      testWidgets("A pinned one stays the edge in all sections, from $y.",
          (tester) async {
        await expectToScrollBack(
          tester,
          [
            pinned,
            _createSection(0, 40),
            _createHeader(height: 50),
            _createSection(40, 40),
          ],
          y: y,
          headerExtent: 80,
        );
      });

      testWidgets("Each section's own replaces the previous one, from $y.",
          (tester) async {
        await expectToScrollBack(
          tester,
          [
            for (var i = 0; i < 4; i++)
              SliverMainAxisGroup(
                slivers: [pinned, _createSection(i * 24, 24)],
              ),
          ],
          y: y,
          headerExtent: 80,
        );
      });
    }

    for (final y in [30.0, 100.0]) {
      testWidgets("One that expands lets it reach the start, from $y.",
          (tester) async {
        await expectToScrollBack(
          tester,
          [
            appBar,
            _createSection(0, 40),
            _createHeader(height: 50),
            _createSection(40, 40),
          ],
          y: y,
          headerExtent: kToolbarHeight,
        );
      });
    }

    /// Whether a drag to [position] scrolls, with the content in the middle.
    Future<bool> scrollsAt(
      WidgetTester tester,
      Offset position,
      List<Widget> slivers, {
      Axis axis = Axis.vertical,
      bool reverse = false,
      Key? center,
      double offset = 1500,
    }) async {
      startAt(offset);
      await pumpApp(
        tester,
        createView(
          key: UniqueKey(),
          child: CustomScrollView(
            controller: scrollController,
            scrollDirection: axis,
            reverse: reverse,
            center: center,
            slivers: slivers,
          ),
        ),
      );
      final gesture = await drag(
        tester,
        from: const Offset(410, 310),
        to: position,
      );
      await pumpSteps(tester);
      final scrolls = scrollController.offset != offset;
      await gesture.up();
      await tester.pump();
      return scrolls;
    }

    testWidgets("The ones of several sections don't add up.", (tester) async {
      final groups = [
        for (var i = 0; i < 4; i++)
          SliverMainAxisGroup(slivers: [pinned, _createSection(i * 24, 24)]),
      ];
      // In the last one, which starts at 2040.
      Future<bool> at(double y) =>
          scrollsAt(tester, Offset(410, y), groups, offset: 2100);
      expect(await at(144), isTrue);
      expect(await at(146), isFalse);
    });

    testWidgets("Count at the edge they're at.", (tester) async {
      final slivers = [pinned, _createSection(0, 200)];
      Future<bool> at(Offset position,
              {required Axis axis, bool reverse = false}) =>
          scrollsAt(tester, position, slivers, axis: axis, reverse: reverse);

      const vertical = Axis.vertical;
      expect(await at(const Offset(410, 457), axis: vertical, reverse: true),
          isTrue);
      expect(await at(const Offset(410, 455), axis: vertical, reverse: true),
          isFalse);
      expect(await at(const Offset(410, 66), axis: vertical, reverse: true),
          isFalse);

      const horizontal = Axis.horizontal;
      expect(await at(const Offset(144, 310), axis: horizontal), isTrue);
      expect(await at(const Offset(146, 310), axis: horizontal), isFalse);
      expect(await at(const Offset(734, 310), axis: horizontal), isFalse);
      expect(await at(const Offset(657, 310), axis: horizontal, reverse: true),
          isTrue);
      expect(await at(const Offset(655, 310), axis: horizontal, reverse: true),
          isFalse);
    });

    testWidgets("Count on their side of the center.", (tester) async {
      const center = ValueKey("center");
      final slivers = [
        _createSection(100, 100),
        pinned,
        pinned,
        SliverToBoxAdapter(
            key: center, child: SizedBox(height: 100, child: _createItem(0))),
        pinned,
        _createSection(1, 99),
      ];
      Future<bool> at(double y, {required double offset}) => scrollsAt(
            tester,
            Offset(410, y),
            slivers,
            center: center,
            offset: offset,
          );
      expect(await at(144, offset: 1000), isTrue);
      expect(await at(146, offset: 1000), isFalse);
      expect(await at(534, offset: 1000), isFalse);

      // Two headers of 80, from the bottom.
      expect(await at(377, offset: -1500), isTrue);
      expect(await at(375, offset: -1500), isFalse);
      expect(await at(66, offset: -1500), isFalse);
    });

    testWidgets("Don't count before they get to the edge.", (tester) async {
      final slivers = [
        _createSection(0, 80),
        pinned,
        _createSection(80, 80),
      ];
      // The header is at 200, and then at 550.
      for (final offset in [1800.0, 1450.0]) {
        Future<bool> at(double y) =>
            scrollsAt(tester, Offset(410, y), slivers, offset: offset);
        expect(await at(64), isTrue);
        expect(await at(66), isFalse);
        expect(await at(535), isFalse);
        expect(await at(537), isTrue);
      }
    });

    testWidgets("Count while a floating one shows.", (tester) async {
      await pumpApp(
        tester,
        createView(
          child: createScrollView([
            const SliverAppBar(floating: true),
            _createSection(0, 200),
          ]),
        ),
      );
      Future<double> scrolledAt(double y) async {
        final before = scrollController.offset;
        final gesture = await drag(tester, to: Offset(100, y));
        await pumpSteps(tester);
        await gesture.up();
        await tester.pump();
        return scrollController.offset - before;
      }

      await tester.dragFrom(_atCenter, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(await scrolledAt(100), 0);

      await tester.timedDragFrom(
        _atCenter,
        const Offset(0, 100),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(await scrolledAt(kToolbarHeight + 63), -_step);
      expect(await scrolledAt(kToolbarHeight + 66), 0);
    });
  });

  group("What it selects.", () {
    testWidgets("Is up to the item under the still finger, in every frame.",
        (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      expect(controller.selectedIndexes, _range(12, 20));
      while (scrollController.offset < 1900) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          controller.selectedIndexes,
          _range(12, _itemAt(tester, _atBottom)!),
        );
      }
      expect(controller.selectedIndexes, _range(12, 96));

      await moveTo(tester, gesture, _atTop);
      while (scrollController.offset > 0) {
        await tester.pump(const Duration(milliseconds: 16));
        final index = _itemAt(tester, _atTop)!;
        expect(
          controller.selectedIndexes,
          index < 12 ? _range(index, 12) : _range(12, index),
        );
      }
      expect(controller.selectedIndexes, _range(0, 12));
      await gesture.up();
    });

    testWidgets("Goes from one section to the next, over its header.",
        (tester) async {
      await pumpApp(
        tester,
        createView(
          child: createScrollView([
            _createSection(0, 28),
            _createHeader(),
            _createSection(28, 40),
          ]),
        ),
      );
      final gesture = await drag(tester, to: _atBottom);
      var last = 20;
      final reached = <int>{};
      for (var i = 0; i < 36; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        last = _itemAt(tester, _atBottom) ?? last;
        reached.add(last);
        expect(controller.selectedIndexes, _range(12, last));
      }
      expect(reached, {20, 24, 28});
      await gesture.up();
    });

    testWidgets("Goes on when no item is laid out anymore.", (tester) async {
      await pumpApp(
        tester,
        createView(
          child: createScrollView([
            _createSection(0, 24),
            _createHeader(height: 2000),
          ]),
        ),
      );
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 25);
      expect(find.byType(DragSelectItem, skipOffstage: false), findsNothing);
      await pumpSteps(tester, 20);
      expect(scrollController.offset, 2000);
      expect(controller.selectedIndexes, _range(12, 23));
      await gesture.up();
    });

    testWidgets(
        "Stays at the last item it reached while a tall header goes by.",
        (tester) async {
      await pumpApp(
        tester,
        createView(
          child: createScrollView([
            _createSection(0, 24),
            _createHeader(height: 1500),
            _createSection(24, 40),
          ]),
        ),
      );
      final gesture = await drag(tester, to: _atBottom);
      final reached = <int>{};
      while (scrollController.offset < 1500) {
        await tester.pump(const Duration(milliseconds: 40));
        reached.add(controller.selectedIndexes.length);
      }
      expect(reached, {9});
      await pumpSteps(tester);
      expect(controller.selectedIndexes, _range(12, 24));
      await gesture.up();
    });

    testWidgets("Does so too after going back from a later item.",
        (tester) async {
      startAt(1700);
      await pumpApp(
        tester,
        createView(
          child: createScrollView([
            _createSection(0, 24),
            _createHeader(height: 1500),
            _createSection(24, 40),
          ]),
        ),
      );
      // From 28, on the second line of the second section.
      final gesture = await drag(
        tester,
        from: const Offset(100, 550),
        to: const Offset(100, 310),
      );
      scrollController.jumpTo(0);
      await tester.pump();
      expect(controller.selectedIndexes, _range(12, 28));

      await moveTo(tester, gesture, _atBottom);
      await pumpSteps(tester, 20);
      expect(scrollController.offset, 1000);
      expect(controller.selectedIndexes, _range(20, 28));
      await pumpSteps(tester, 12);
      expect(controller.selectedIndexes, _range(24, 28));
      await gesture.up();
    });

    testWidgets("Beyond the edge, is up to the item at the edge.",
        (tester) async {
      await pumpApp(
        tester,
        Column(
          children: [
            Expanded(child: createView()),
            const SizedBox(height: 200, child: Text("Bar")),
          ],
        ),
      );
      final gesture = await drag(tester, to: const Offset(300, 550));
      expect(controller.selectedIndexes, _range(12, 13));
      await pumpSteps(tester, 3);
      expect(scrollController.offset, 150);
      expect(controller.selectedIndexes, _range(12, 21));

      // At the end, below all items is up to the last one.
      await pumpSteps(tester, 60);
      expect(controller.selectedIndexes, _range(12, 99));
      await gesture.up();
    });

    testWidgets("Follows what the app scrolls.", (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: const Offset(300, 310));
      scrollController.jumpTo(300);
      await tester.pump();
      expect(controller.selectedIndexes, _range(12, 25));
      await gesture.up();
    });
  });

  group("Beside the items.", () {
    /// 4 columns, or rows, with 20 between them and around them all.
    Widget createSpacedGrid({
      int itemCount = 40,
      Axis scrollDirection = Axis.vertical,
      bool reverse = false,
    }) =>
        GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisExtent: 100,
            mainAxisSpacing: 20,
            crossAxisSpacing: 20,
          ),
          padding: const EdgeInsets.all(20),
          controller: scrollController,
          scrollDirection: scrollDirection,
          reverse: reverse,
          itemCount: itemCount,
          itemBuilder: (_, i) => _createItem(i),
        );

    /// Between the second and the third column, closer to the second.
    const gap = 397.0;

    for (final textDirection in TextDirection.values) {
      for (final axis in Axis.values) {
        for (final reverse in [false, true]) {
          final places = switch (axis) {
            Axis.vertical => {
                "a gap": (gap, 380.0),
                "the right": (795.0, 770.0)
              },
            Axis.horizontal => {
                "a gap": (297.0, 280.0),
                "the bottom": (595.0, 570.0),
              },
          };
          places["the start"] = (5, 30);

          // [across] is where the finger is, and [onItem] is on the nearest
          // item.
          for (final MapEntry(key: name, value: (across, onItem))
              in places.entries) {
            testWidgets(
                "On $name, it's up to the nearest item of the line in every "
                "frame, with ${textDirection.name}, ${axis.name} and reverse: "
                "$reverse.", (tester) async {
              await pumpApp(
                tester,
                Directionality(
                  textDirection: textDirection,
                  child: createView(
                    child: createSpacedGrid(
                      scrollDirection: axis,
                      reverse: reverse,
                    ),
                  ),
                ),
              );
              Offset at(double along, double across) => switch (axis) {
                    Axis.vertical => Offset(across, along),
                    Axis.horizontal => Offset(along, across),
                  };
              final from = at(330, 230);
              final first = _itemAt(tester, from)!;
              final gesture = await longPressAt(tester, from);
              var last = first;

              Future<void> scrollTo(double along) async {
                await moveTo(tester, gesture, at(along, across));
                final frames = <double>{};
                while (frames.add(scrollController.offset)) {
                  last = _itemAt(tester, at(along, onItem)) ?? last;
                  expect(
                    controller.selectedIndexes,
                    last < first ? _range(last, first) : _range(first, last),
                  );
                  await tester.pump(const Duration(milliseconds: 16));
                  // The first frame only starts it.
                  if (frames.length == 1) {
                    await tester.pump(const Duration(milliseconds: 16));
                  }
                }
              }

              final extent = axis == Axis.vertical ? 600.0 : 800.0;
              final startsAtEnd = switch (axis) {
                Axis.vertical => reverse,
                Axis.horizontal =>
                  (textDirection == TextDirection.rtl) ^ reverse,
              };
              final (start, end) =
                  startsAtEnd ? (extent - 30, 30.0) : (30.0, extent - 30);
              await scrollTo(end);
              expect(
                scrollController.offset,
                scrollController.position.maxScrollExtent,
              );
              expect(last, greaterThanOrEqualTo(36));
              await scrollTo(start);
              expect(scrollController.offset, 0);
              expect(last, lessThan(4));
              await gesture.up();
            });
          }
        }
      }
    }

    testWidgets("Stays at the last item it reached while a header goes by.",
        (tester) async {
      SliverPadding pad(Widget sliver) => SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: sliver,
          );
      await pumpApp(
        tester,
        createView(
          child: createScrollView([
            pad(_createSection(0, 28)),
            _createHeader(height: 300),
            pad(_createSection(28, 40)),
          ]),
        ),
      );
      final gesture = await drag(tester, to: const Offset(5, 590));
      final reached = <int>{};
      while (scrollController.offset < 450) {
        await tester.pump(const Duration(milliseconds: 16));
        reached.add(controller.selectedIndexes.reduce(math.max));
      }
      expect(reached, {20, 24, 28});
      await gesture.up();
    });

    // With the second extent, lines that touch overlap by a rounding error.
    for (final extent in [100.0, 97.7]) {
      testWidgets(
          "After the last item of a section, it's up to that one, with items "
          "$extent tall.", (tester) async {
        SliverGrid createSmallSection(int firstIndex) => SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisExtent: extent,
              ),
              itemCount: 5,
              itemBuilder: (_, i) => _createItem(firstIndex + i),
            );
        // The line after it is in sight too. Positions this far round more.
        tester.view.physicalSize = const Size(800, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        const finger = Offset(700, 940);

        await pumpApp(
          tester,
          createView(
            child: createScrollView([
              for (var i = 0; i < 20; i++) createSmallSection(i * 5),
            ]),
          ),
        );
        // The last line of each section only has an item in the first column.
        final gesture = await drag(
          tester,
          from: const Offset(100, 10),
          to: finger,
        );
        final reached = <int>{};
        while (scrollController.offset < 1500) {
          await tester.pump(const Duration(microseconds: 16667));
          final expected = _itemAt(tester, finger) ??
              _itemAt(tester, const Offset(100, 940))!;
          expect(controller.selectedIndexes, _range(0, expected));
          reached.add(expected % 5);
        }
        expect(reached, {3, 4});
        await gesture.up();
      });
    }

    testWidgets("Another list beside it doesn't count.", (tester) async {
      Widget createList(int firstIndex, {ScrollController? controller}) =>
          Expanded(
            child: ListView.builder(
              controller: controller,
              primary: false,
              padding: const EdgeInsets.only(right: 40),
              itemExtent: 100,
              itemCount: 30,
              itemBuilder: (_, i) => _createItem(firstIndex + i),
            ),
          );
      await pumpApp(
        tester,
        createView(
          child: Row(
            children: [
              createList(0, controller: scrollController),
              createList(100),
            ],
          ),
        ),
      );
      // On the margin of the first list, closer to the second one.
      final gesture = await drag(tester, to: const Offset(395, 590));
      await pumpSteps(tester, 4);
      expect(scrollController.offset, 200);
      expect(controller.selectedIndexes, _range(3, 7));
      await gesture.up();
    });

    testWidgets("Beyond the edge, it's up to the line at the edge.",
        (tester) async {
      await pumpApp(
        tester,
        Column(
          children: [
            Expanded(child: createView(child: createSpacedGrid())),
            const SizedBox(height: 200, child: Text("Bar")),
          ],
        ),
      );
      final gesture = await drag(tester, to: const Offset(gap, 550));
      await pumpSteps(tester, 4);
      expect(scrollController.offset, 200);
      // From 8, at 260 to 360, to the line at 500 to 600.
      expect(controller.selectedIndexes, _range(8, 17));
      await gesture.up();
    });

    testWidgets("Follows a finger that left the edge until it rests.",
        (tester) async {
      await pumpApp(tester, createView(child: createSpacedGrid()));
      final gesture = await drag(tester, to: const Offset(gap, 590));
      await pumpSteps(tester, 2);
      await moveTo(tester, gesture, const Offset(gap, 300));
      await pumpSteps(tester, 5);
      expect(scrollController.offset, 175);
      // The line at 325 to 425 passed by 300, but the one before it is there.
      expect(controller.selectedIndexes, _range(8, 13));
      await gesture.up();
    });

    testWidgets("Selects nothing when it isn't scrolling.", (tester) async {
      await pumpApp(tester, createView(child: createSpacedGrid()));
      var gesture = await drag(tester, to: const Offset(gap, 430));
      await pumpSteps(tester, 3);
      expect(controller.selectedIndexes, {8});
      await gesture.up();

      // At the end there's nothing left to scroll.
      controller.clear();
      scrollController.jumpTo(620);
      await tester.pump();
      gesture = await drag(tester, to: const Offset(gap, 570));
      await pumpSteps(tester, 3);
      expect(controller.selectedIndexes, hasLength(1));
      await gesture.up();
    });

    testWidgets("Selects nothing once it stopped.", (tester) async {
      await pumpApp(tester, createView(child: createSpacedGrid()));
      final gesture = await drag(tester, to: const Offset(gap, 590));
      await pumpSteps(tester, 2);
      await moveTo(tester, gesture, const Offset(300, 200));
      await pumpSteps(tester, 5);
      await expectStopped(tester);
      final selected = controller.selectedIndexes;

      await moveTo(tester, gesture, const Offset(gap, 400));
      await pumpSteps(tester);
      expect(_itemAt(tester, const Offset(380, 400)), isNotNull);
      expect(controller.selectedIndexes, selected);
      await gesture.up();
    });

    testWidgets("Selects nothing with auto-scroll off.", (tester) async {
      await pumpApp(
        tester,
        createView(
          autoScroll: const DragSelectAutoScroll.steady(hotspotExtent: 0),
          child: createSpacedGrid(),
        ),
      );
      final gesture = await drag(tester, to: const Offset(gap, 570));
      await pumpSteps(tester, 3);
      expect(controller.selectedIndexes, {8});
      await gesture.up();
    });

    testWidgets("An item that something covers isn't reached.", (tester) async {
      await pumpApp(
        tester,
        createView(
          child: Stack(
            children: [
              createSpacedGrid(),
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 100,
                child: ColoredBox(color: Colors.black),
              ),
            ],
          ),
        ),
      );
      final gesture = await drag(tester, to: const Offset(gap, 570));
      await pumpSteps(tester, 5);
      expect(scrollController.offset, 250);
      expect(controller.selectedIndexes, {8});
      await gesture.up();
    });

    testWidgets("Between two items of a column, a longer one beside isn't it.",
        (tester) async {
      // Each item of the first column is as tall as 2 of the second.
      Widget createColumn(double height, List<int> indexes) => Expanded(
            child: Column(
              children: [
                for (final index in indexes)
                  Container(
                    height: height,
                    padding: const EdgeInsets.only(bottom: 20),
                    child: _createItem(index),
                  ),
              ],
            ),
          );
      await pumpApp(
        tester,
        createView(
          child: SingleChildScrollView(
            controller: scrollController,
            child: Row(
              children: [
                createColumn(200, [for (var i = 0; i < 10; i++) i * 3]),
                createColumn(100, [
                  for (var i = 0; i < 10; i++) ...[i * 3 + 1, i * 3 + 2],
                ]),
              ],
            ),
          ),
        ),
      );
      // On the second column, from its first item.
      final gesture = await drag(
        tester,
        from: const Offset(600, 50),
        to: const Offset(600, 570),
      );
      var last = 0;
      while (scrollController.offset < 1000) {
        await tester.pump(const Duration(milliseconds: 16));
        final reached = controller.selectedIndexes.reduce(math.max);
        expect(reached, greaterThanOrEqualTo(last));
        expect(reached % 3, isNot(0));
        last = reached;
      }
      expect(last, greaterThan(20));
      await gesture.up();
    });

    testWidgets("In rows that scroll sideways, it's up to the row's.",
        (tester) async {
      await pumpApp(
        tester,
        createView(
          child: ListView.builder(
            controller: scrollController,
            itemExtent: 100,
            itemCount: 30,
            itemBuilder: (_, row) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 100),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemExtent: 200,
                itemCount: 10,
                itemBuilder: (_, i) => _createItem(row * 10 + i),
              ),
            ),
          ),
        ),
      );
      final gesture = await drag(
        tester,
        from: const Offset(150, 310),
        to: const Offset(50, 590),
      );
      await pumpSteps(tester, 6);
      expect(scrollController.offset, 300);
      expect(controller.selectedIndexes, _range(30, 80));
      await gesture.up();
    });

    testWidgets("In rows that scroll sideways, it's up to one in sight.",
        (tester) async {
      final rowController = ScrollController(initialScrollOffset: 300);
      addTearDown(rowController.dispose);
      await pumpApp(
        tester,
        createView(
          child: ListView.builder(
            controller: scrollController,
            itemExtent: 100,
            itemCount: 30,
            itemBuilder: (_, row) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 100),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                controller: row == 8 ? rowController : null,
                itemExtent: 200,
                itemCount: 10,
                itemBuilder: (_, i) => _createItem(row * 10 + i),
              ),
            ),
          ),
        ),
      );
      final gesture = await drag(
        tester,
        from: const Offset(150, 310),
        to: const Offset(50, 590),
      );
      while (controller.selectedIndexes.reduce(math.max) < 80) {
        expect(scrollController.offset, lessThan(300));
        await tester.pump(const Duration(milliseconds: 16));
      }
      // The first item of that row is scrolled away, under the finger.
      expect(controller.selectedIndexes, _range(30, 81));
      await gesture.up();
    });
  });

  group("It slows down before it stops.", () {
    /// The ways to end it with the finger. The last one is the system's.
    final endings = <String, Future<void> Function(WidgetTester, TestGesture)>{
      "leaves the edge": (tester, gesture) =>
          moveTo(tester, gesture, _atCenter),
      "is lifted": (_, gesture) => gesture.up(),
      "is canceled": (_, gesture) => gesture.cancel(),
    };

    const steady = DragSelectAutoScroll.steady();
    const accelerating = DragSelectAutoScroll.accelerating();

    /// Scrolls for 2 steps, and then calls [end].
    Future<TestGesture> scrollAndEnd(
      WidgetTester tester,
      Future<void> Function(WidgetTester, TestGesture) end, {
      Widget? view,
    }) async {
      await pumpApp(tester, view ?? createView());
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 2);
      await end(tester, gesture);
      expect(scrollController.offset, 100);
      return gesture;
    }

    for (final name in ["leaves the edge", "is lifted"]) {
      final end = endings[name]!;
      for (final framesPerSecond in [10, 60, 120]) {
        for (final (autoScroll, seconds, distance) in [
          (steady, 1, 75.0),
          (accelerating, 6, 150.0),
          (const DragSelectAutoScroll.steady(speed: 60), 1, 9.0),
          (const DragSelectAutoScroll.steady(speed: 9000), 1, 150.0),
        ]) {
          testWidgets(
              "When the finger $name, at ${autoScroll.maxSpeed} pixels per "
              "second, over $distance pixels at $framesPerSecond frames per "
              "second.", (tester) async {
            Future<void> pumpFrame() => tester.pump(
                  Duration(microseconds: (1000000 / framesPerSecond).round()),
                );
            await pumpApp(
              tester,
              createView(
                autoScroll: autoScroll,
                child: createGrid(itemCount: 10000),
              ),
            );
            final gesture = await drag(tester, to: _atBottom);
            for (var i = 0; i < seconds * framesPerSecond; i++) {
              await pumpFrame();
            }
            final before = scrollController.offset;
            await end(tester, gesture);
            expect(scrollController.offset, before);

            var frames = 0;
            while (scrollController.position.isScrollingNotifier.value) {
              await pumpFrame();
              frames++;
              expect(frames, lessThan(100));
            }
            // A frame isn't a whole number of microseconds, so it can take one
            // more.
            final expectedFrames =
                2 * distance / autoScroll.maxSpeed * framesPerSecond;
            expect(
              frames,
              inInclusiveRange(expectedFrames, expectedFrames.ceil() + 1),
            );
            expect(
              scrollController.offset - before,
              moreOrLessEquals(distance, epsilon: 1e-6),
            );
            await expectStopped(tester);
            if (name == "leaves the edge") await gesture.up();
          });
        }
      }
    }

    for (final MapEntry(key: name, value: end) in endings.entries) {
      testWidgets("Evenly, from the speed it had, when the finger $name.",
          (tester) async {
        final gesture = await scrollAndEnd(tester, end);
        final steps = <double>[];
        for (var i = 0; i < 30; i++) {
          final before = scrollController.offset;
          await tester.pump(const Duration(milliseconds: 10));
          steps.add(scrollController.offset - before);
        }
        // At 500 per second, 10 milliseconds are 5.
        expect(steps.first, inInclusiveRange(4.9, 5));
        for (var i = 1; i < steps.length; i++) {
          expect(steps[i - 1] - steps[i], moreOrLessEquals(1 / 6));
        }
        expect(steps.last, inInclusiveRange(0, 0.1));
        await expectStopped(tester);
        if (name == "leaves the edge") await gesture.up();
      });

      testWidgets("Not beyond the end, when the finger $name.", (tester) async {
        startAt(1800);
        await pumpApp(
          tester,
          createView(child: createGrid(physics: const BouncingScrollPhysics())),
        );
        final offsets = <double>[];
        scrollController.addListener(
          () => offsets.add(scrollController.offset),
        );
        final gesture = await drag(tester, to: _atBottom);
        await pumpSteps(tester);
        await end(tester, gesture);
        await pumpSteps(tester, 3);
        expect(offsets.first, 1850);
        expect(offsets.last, 1900);
        expect(offsets, everyElement(lessThanOrEqualTo(1900)));
        await expectStopped(tester);
        if (name == "leaves the edge") await gesture.up();
      });
    }

    for (final (name, textDirection, axis, reverse) in [
      ("vertical", TextDirection.ltr, Axis.vertical, false),
      ("reversed", TextDirection.ltr, Axis.vertical, true),
      ("horizontal", TextDirection.ltr, Axis.horizontal, false),
      ("right-to-left horizontal", TextDirection.rtl, Axis.horizontal, false),
    ]) {
      testWidgets("After lifting, over 75 pixels towards the edge, $name.",
          (tester) async {
        final (start, end) = switch (axis) {
          Axis.vertical => (const Offset(300, 5), const Offset(300, 595)),
          Axis.horizontal => (const Offset(5, 300), const Offset(795, 300)),
        };
        final endIsForward = !reverse && textDirection == TextDirection.ltr;
        for (final (edge, isForward) in [
          (end, endIsForward),
          (start, !endIsForward),
        ]) {
          startAt(500);
          await pumpApp(
            tester,
            Directionality(
              textDirection: textDirection,
              child: createView(
                key: UniqueKey(),
                child: createGrid(scrollDirection: axis, reverse: reverse),
              ),
            ),
          );
          final gesture = await drag(
            tester,
            from: const Offset(410, 310),
            to: edge,
          );
          await pumpSteps(tester, 2);
          final before = scrollController.offset;
          expect(before, isForward ? 600 : 400);
          await gesture.up();
          await tester.pumpAndSettle();
          expect(
            scrollController.offset - before,
            moreOrLessEquals(isForward ? 75 : -75),
          );
        }
      });
    }

    testWidgets("From what it had while it was speeding up.", (tester) async {
      await pumpApp(
        tester,
        createView(
          autoScroll: accelerating,
          child: createGrid(itemCount: 10000),
        ),
      );
      final gesture = await drag(tester, to: _atBottom);
      // That's 1/3 of the way from 500 to 2000, and 1000 goes the furthest in
      // 0.3 seconds.
      await pumpSteps(tester, 23);
      await tester.pump(const Duration(microseconds: 33333));
      final before = scrollController.offset;
      await gesture.up();
      await pumpSteps(tester, 2);
      expect(
        scrollController.offset - before,
        moreOrLessEquals(150 * 8 / 9, epsilon: 0.01),
      );
      await pumpSteps(tester);
      expect(
        scrollController.offset - before,
        moreOrLessEquals(150, epsilon: 0.01),
      );
    });

    testWidgets("Not if it didn't move yet.", (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      await moveTo(tester, gesture, _atCenter);
      await expectStopped(tester);
      expect(scrollController.offset, 0);
      await gesture.up();
    });

    testWidgets("The selection follows a finger that's down until it rests.",
        (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 3);
      // It rests at 225, so this gets to the line at 600 in the last step.
      await moveTo(tester, gesture, const Offset(100, 380));
      expect(controller.selectedIndexes, _range(12, 20));
      await pumpSteps(tester, 2);
      expect(controller.selectedIndexes, _range(12, 20));
      await pumpSteps(tester);
      expect(scrollController.offset, moreOrLessEquals(225));
      expect(controller.selectedIndexes, _range(12, 24));

      // It still does after that.
      await moveTo(tester, gesture, const Offset(300, 380));
      expect(controller.selectedIndexes, _range(12, 25));
      await gesture.up();
      await expectStopped(tester);
    });

    for (final leavesFirst in [false, true]) {
      testWidgets(
          "The selection doesn't change after the finger is lifted, "
          "${leavesFirst ? "away from" : "at"} the edge.", (tester) async {
        final asked = <int>[];
        await pumpApp(
          tester,
          DragSelectView(
            controller: controller,
            canSelect: (i) {
              asked.add(i);
              return true;
            },
            child: createGrid(),
          ),
        );
        final gesture = await drag(tester, to: _atBottom);
        await pumpSteps(tester, 3);
        if (leavesFirst) {
          await moveTo(tester, gesture, const Offset(100, 500));
          await tester.pump(const Duration(milliseconds: 10));
        }
        final selected = controller.selectedIndexes;
        asked.clear();
        var changes = 0;
        controller.addListener(() => changes++);

        await gesture.up();
        await tester.pumpAndSettle();
        expect(scrollController.offset, moreOrLessEquals(225));
        expect(controller.selectedIndexes, selected);
        expect(asked, isEmpty);
        expect(changes, 0);
      });
    }

    testWidgets("Back at the same edge, it goes on without stopping.",
        (tester) async {
      final gesture = await scrollAndEnd(tester, endings["leaves the edge"]!);
      await pumpSteps(tester);
      final before = scrollController.offset;
      expect(before, inExclusiveRange(100, 100 + _step));
      await moveTo(tester, gesture, _atBottom);
      await pumpSteps(tester, 5);
      expect(scrollController.offset, moreOrLessEquals(before + 5 * _step));
      await gesture.up();
    });

    testWidgets("Back at the same edge, `accelerating` starts over.",
        (tester) async {
      await pumpApp(
        tester,
        createView(
          autoScroll: accelerating,
          child: createGrid(itemCount: 10000),
        ),
      );
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 60);
      await moveTo(tester, gesture, _atCenter);
      await tester.pump(const Duration(milliseconds: 50));
      final before = scrollController.offset;
      await moveTo(tester, gesture, _atBottom);
      await pumpSteps(tester, 5);
      expect(scrollController.offset, moreOrLessEquals(before + 5 * _step));
      await gesture.up();
    });

    testWidgets("At the opposite edge, it turns around at once.",
        (tester) async {
      final gesture = await scrollAndEnd(tester, endings["leaves the edge"]!);
      await pumpSteps(tester);
      final before = scrollController.offset;
      await moveTo(tester, gesture, _atTop);
      await pumpSteps(tester);
      expect(scrollController.offset, moreOrLessEquals(before - _step));
      await gesture.up();
    });

    for (final (name, physics) in [
      ("", null),
      (", even if the user can't scroll", const NeverScrollableScrollPhysics()),
    ]) {
      testWidgets("A touch on an item only stops it$name.", (tester) async {
        await scrollAndEnd(
          tester,
          endings["is lifted"]!,
          view: createView(child: createGrid(physics: physics)),
        );
        await pumpSteps(tester);
        final before = scrollController.offset;
        final selected = controller.selectedIndexes;
        final touch = await tester.startGesture(_atCenter);
        await expectStopped(tester);
        await touch.up();
        await tester.pump();
        expect(scrollController.offset, before);
        expect(controller.selectedIndexes, selected);

        // The next one is a tap as usual.
        await tester.tapAt(_atCenter);
        expect(controller.selectedIndexes, isNot(selected));
      });

      testWidgets("A long press that stops it drags from the item there$name.",
          (tester) async {
        await scrollAndEnd(
          tester,
          endings["is lifted"]!,
          view: createView(child: createGrid(physics: physics)),
        );
        await pumpSteps(tester);
        controller.clear();
        // It's between 100 and 175.
        final gesture = await longPressAt(tester, const Offset(100, 310));
        await moveTo(tester, gesture, const Offset(300, 310));
        expect(controller.selectedIndexes, _range(16, 17));
        await gesture.up();
        await expectStopped(tester);
      });
    }

    testWidgets("A sideways swipe that stops it selects.", (tester) async {
      await scrollAndEnd(
        tester,
        endings["is lifted"]!,
        view: createView(
          dragTriggers: const [
            DragSelectTrigger.longPress(),
            DragSelectTrigger.crossAxis(),
          ],
        ),
      );
      await pumpSteps(tester);
      final before = scrollController.offset;
      expect(scrollController.position.isScrollingNotifier.value, isTrue);
      controller.clear();
      // The content is between 100 and 175, so this is in the line of 16.
      final gesture = await tester.startGesture(const Offset(100, 310));
      await gesture.moveBy(const Offset(40, 0));
      await moveTo(tester, gesture, const Offset(500, 310));
      expect(controller.selectedIndexes, _range(16, 18));
      await gesture.up();
      await expectStopped(tester);
      expect(scrollController.offset, before);
    });

    testWidgets("The user's own scroll goes first.", (tester) async {
      await scrollAndEnd(tester, endings["is lifted"]!);
      await pumpSteps(tester);
      final gesture = await tester.startGesture(_atCenter);
      // Enough to start scrolling.
      await gesture.moveBy(const Offset(0, -30));
      final before = scrollController.offset;
      await gesture.moveBy(const Offset(0, -80));
      await pumpSteps(tester, 3);
      expect(scrollController.offset, moreOrLessEquals(before + 80));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    for (final isLifted in [false, true]) {
      final end = endings[isLifted ? "is lifted" : "leaves the edge"]!;
      final when = "with the finger ${isLifted ? "lifted" : "down"}";

      testWidgets("An animation of the app goes first, $when.", (tester) async {
        final gesture = await scrollAndEnd(tester, end);
        await pumpSteps(tester);
        var isDone = false;
        scrollController
            .animateTo(
              1000,
              duration: const Duration(milliseconds: 200),
              curve: Curves.linear,
            )
            .then((_) => isDone = true);
        await tester.pumpAndSettle();
        expect(isDone, isTrue);
        expect(scrollController.offset, 1000);
        await expectStopped(tester);
        if (!isLifted) await gesture.up();
      });

      testWidgets("A jump of the app ends it, $when.", (tester) async {
        final gesture = await scrollAndEnd(tester, end);
        await pumpSteps(tester);
        scrollController.jumpTo(1000);
        await expectStopped(tester);
        expect(scrollController.offset, 1000);
        if (!isLifted) await gesture.up();
      });

      testWidgets("Turning auto-scroll off stops it at once, $when.",
          (tester) async {
        final gesture = await scrollAndEnd(tester, end);
        await pumpSteps(tester);
        final before = scrollController.offset;
        await pumpApp(
          tester,
          createView(
            autoScroll: const DragSelectAutoScroll.steady(hotspotExtent: 0),
          ),
        );
        await expectStopped(tester);
        expect(scrollController.offset, before);
        if (!isLifted) await gesture.up();
      });

      testWidgets("Removing the view leaves nothing running, $when.",
          (tester) async {
        final gesture = await scrollAndEnd(tester, end);
        await pumpSteps(tester);
        await pumpApp(tester, const SizedBox());
        expect(tester.binding.transientCallbackCount, 0);
        if (!isLifted) await gesture.up();
        await tester.pump();
        expect(tester.takeException(), isNull);
      });

      testWidgets("Removing only what scrolls does too, $when.",
          (tester) async {
        final gesture = await scrollAndEnd(tester, end);
        await pumpSteps(tester);
        await pumpApp(tester, createView(child: const SizedBox.expand()));
        await tester.pump();
        await tester.pump();
        expect(tester.binding.hasScheduledFrame, isFalse);
        if (!isLifted) await gesture.up();
      });
    }

    final endingsByOthers = <String, Future<void> Function(WidgetTester)>{
      "Clearing": (_) async => controller.clear(),
      "Setting another selection": (_) async =>
          controller.selectedIndexes = {1},
      "Back": (tester) => tester.binding.handlePopRoute(),
    };
    for (final MapEntry(key: name, value: end) in endingsByOthers.entries) {
      testWidgets("$name stops it at once.", (tester) async {
        final gesture = await scrollAndEnd(tester, endings["leaves the edge"]!);
        await pumpSteps(tester);
        final before = scrollController.offset;
        await end(tester);
        await expectStopped(tester);
        expect(scrollController.offset, before);
        await gesture.up();
        await expectStopped(tester);
      });

      testWidgets("$name at the edge stops at once, even if it's lifted then.",
          (tester) async {
        final gesture = await scrollAndEnd(tester, (_, __) async {});
        await end(tester);
        await gesture.up();
        await expectStopped(tester);
        expect(scrollController.offset, 100);
      });
    }

    testWidgets("In a NestedScrollView, its header stays.", (tester) async {
      final bodyKey = GlobalKey();
      await pumpApp(
        tester,
        NestedScrollView(
          controller: scrollController,
          headerSliverBuilder: (_, __) => [_createHeader(height: 200)],
          body: createView(
            child: GridView.builder(
              key: bodyKey,
              gridDelegate: _gridDelegate,
              itemCount: 100,
              itemBuilder: (_, i) => _createItem(i),
            ),
          ),
        ),
      );
      final body = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byKey(bodyKey),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 2);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(body.pixels, moreOrLessEquals(175));
      expect(scrollController.offset, 0);
    });
  });

  group("It stops at once.", () {
    testWidgets("When the app sets another selection.", (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 2);
      controller.selectedIndexes = {1};
      await expectStopped(tester);
      expect(scrollController.offset, 100);
      expect(controller.selectedIndexes, {1});
      await gesture.up();
    });

    testWidgets("When the drag ends and no listener is told.", (tester) async {
      await pumpApp(
        tester,
        DragSelectView(
          controller: controller,
          canSelect: (_) => false,
          child: createGrid(),
        ),
      );
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 2);
      controller.clear();
      await expectStopped(tester);
      expect(scrollController.offset, 100);
      await gesture.up();
    });

    testWidgets("When the view is removed.", (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester);
      await pumpApp(tester, const SizedBox());
      expect(tester.binding.transientCallbackCount, 0);
      await gesture.up();
      await tester.pump();
    });

    testWidgets("When only what scrolls is removed.", (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester);
      await pumpApp(tester, createView(child: const SizedBox.expand()));
      await tester.pump();
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
      await gesture.up();
    });

    testWidgets("When what scrolls is hidden.", (tester) async {
      Widget createTabs(int index) => createView(
            child: IndexedStack(
              index: index,
              children: [createGrid(), const SizedBox.expand()],
            ),
          );
      await pumpApp(tester, createTabs(0));
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 2);
      await pumpApp(tester, createTabs(1));
      await expectStopped(tester);
      expect(scrollController.offset, 100);
      await gesture.up();
    });

    testWidgets("When the view is removed, but not what scrolls.",
        (tester) async {
      final gridKey = GlobalKey();
      final grid = KeyedSubtree(
        key: gridKey,
        child: createGrid(),
      );
      var ends = 0;
      Widget createPage(Widget child) => _Listener(
            // It would fail if this were called while building.
            onEnd: () => ends++,
            child: child,
          );
      await pumpApp(tester, createPage(createView(child: grid)));
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester);
      expect(scrollController.position.isScrollingNotifier.value, isTrue);

      await pumpApp(
        tester,
        createPage(
          DragSelectView(
            key: UniqueKey(),
            controller: DragSelectController(),
            child: grid,
          ),
        ),
      );
      expect(scrollController.position.isScrollingNotifier.value, isFalse);
      expect(ends, 1);
      await gesture.up();
      await expectStopped(tester);
    });

    testWidgets("While the animations of the page are off.", (tester) async {
      Future<void> pumpPage({required bool enabled}) => pumpApp(
            tester,
            TickerMode(enabled: enabled, child: createView()),
          );
      await pumpPage(enabled: true);
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester);
      await pumpPage(enabled: false);
      await expectStopped(tester);
      await tester.pump(const Duration(seconds: 5));

      await pumpPage(enabled: true);
      await pumpSteps(tester);
      expect(
        scrollController.offset,
        inInclusiveRange(2 * _step, 3 * _step),
      );
      await gesture.up();
    });
  });

  group("At the end of the content.", () {
    final physics = <String, ScrollPhysics>{
      "clamping": const ClampingScrollPhysics(),
      "bouncing": const BouncingScrollPhysics(),
      // Only the user can't scroll with these.
      "never scrollable": const NeverScrollableScrollPhysics(),
    };
    for (final MapEntry(key: name, value: physics) in physics.entries) {
      testWidgets("It stops exactly there with $name physics.", (tester) async {
        await pumpApp(tester, createView(child: createGrid(physics: physics)));
        final offsets = <double>[];
        scrollController.addListener(
          () => offsets.add(scrollController.offset),
        );
        final gesture = await drag(tester, to: const Offset(700, 590));
        await pumpSteps(tester, 40);
        expect(scrollController.offset, 1900);
        expect(controller.selectedIndexes, _range(12, 99));
        await expectStopped(tester);

        await moveTo(tester, gesture, _atTop);
        await pumpSteps(tester, 40);
        expect(scrollController.offset, 0);
        expect(controller.selectedIndexes, _range(0, 12));
        await expectStopped(tester);
        expect(offsets, everyElement(inInclusiveRange(0, 1900)));
        await gesture.up();
        await expectStopped(tester);
      });
    }

    testWidgets("It goes on by itself when more items load.", (tester) async {
      await pumpApp(tester, createView(child: createGrid(itemCount: 28)));
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 4);
      expect(scrollController.offset, 100);
      await expectStopped(tester);

      await pumpApp(tester, createView(child: createGrid(itemCount: 100)));
      await tester.pump();
      await pumpSteps(tester, 4);
      expect(scrollController.offset, greaterThanOrEqualTo(100 + 3 * _step));
      expect(controller.selectedIndexes, contains(28));
      await gesture.up();
    });

    testWidgets("It stays inside when the list gets shorter.", (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 10);
      expect(scrollController.offset, 500);

      await pumpApp(tester, createView(child: createGrid(itemCount: 40)));
      await tester.pump();
      expect(scrollController.offset, 400);
      await expectStopped(tester);
      await gesture.up();
    });
  });

  group("What listens to the scrolling.", () {
    testWidgets("Is told about one scroll, with a start and an end.",
        (tester) async {
      final notifications = <ScrollNotification>[];
      await pumpApp(
        tester,
        NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            notifications.add(notification);
            return false;
          },
          child: createView(),
        ),
      );
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 5);
      expect(notifications.first, isA<ScrollStartNotification>());
      expect(
          notifications.skip(1), everyElement(isA<ScrollUpdateNotification>()));
      expect(notifications, hasLength(6));
      expect(scrollController.position.isScrollingNotifier.value, isTrue);

      // Slowing down, going on and slowing down again are all part of it.
      await moveTo(tester, gesture, _atCenter);
      await pumpSteps(tester);
      await moveTo(tester, gesture, _atBottom);
      await pumpSteps(tester);
      await moveTo(tester, gesture, _atCenter);
      await pumpSteps(tester);
      await gesture.up();
      await pumpSteps(tester);
      expect(scrollController.position.isScrollingNotifier.value, isTrue);
      expect(notifications, hasLength(10));

      await pumpSteps(tester);
      expect(notifications.skip(1).take(10),
          everyElement(isA<ScrollUpdateNotification>()));
      expect(notifications, hasLength(12));
      expect(notifications.last, isA<ScrollEndNotification>());
      expect(scrollController.position.isScrollingNotifier.value, isFalse);
    });

    testWidgets("A listener inside the view that keeps them changes nothing.",
        (tester) async {
      await pumpApp(
        tester,
        createView(
          child: NotificationListener<Notification>(
            onNotification: (_) => true,
            child: createGrid(),
          ),
        ),
      );
      final gesture = await drag(tester, to: _atBottom);
      // The next line gets under the finger in the last step.
      await pumpSteps(tester, 5);
      expect(scrollController.offset, 250);
      expect(controller.selectedIndexes, _range(12, 32));

      // The same while it slows down. It rests at 325.
      await moveTo(tester, gesture, const Offset(100, 480));
      expect(controller.selectedIndexes, _range(12, 28));
      await pumpSteps(tester, 3);
      expect(controller.selectedIndexes, _range(12, 32));
      await gesture.up();
    });

    testWidgets("A RefreshIndicator doesn't refresh.", (tester) async {
      startAt(100);
      var refreshes = 0;
      await pumpApp(
        tester,
        RefreshIndicator(
          onRefresh: () async => refreshes++,
          child: createView(
            child: createGrid(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
            ),
          ),
        ),
      );
      final gesture = await drag(tester, to: _atTop);
      await pumpSteps(tester, 4);
      await moveTo(tester, gesture, const Offset(100, 300));
      await moveTo(tester, gesture, const Offset(100, -200));
      await pumpSteps(tester, 4);
      expect(scrollController.offset, 0);
      expect(find.byType(RefreshProgressIndicator), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(refreshes, 0);
    });
  });

  group("When the app scrolls during the drag.", () {
    testWidgets("Its animation goes first, then auto-scroll goes on.",
        (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 2);

      var isDone = false;
      scrollController
          .animateTo(
            1000,
            duration: const Duration(milliseconds: 500),
            curve: Curves.linear,
          )
          .then((_) => isDone = true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(scrollController.offset, 550);
      await tester.pump(const Duration(milliseconds: 250));
      expect(scrollController.offset, 1000);
      await tester.pump(const Duration(milliseconds: 1));
      expect(isDone, isTrue);

      await pumpSteps(tester, 3);
      expect(scrollController.offset, inInclusiveRange(1100, 1150));
      final row = (scrollController.offset + _atBottom.dy) ~/ 100;
      expect(controller.selectedIndexes, _range(12, row * 4));
      await gesture.up();
    });

    testWidgets("Its animation isn't stopped away from the edges.",
        (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: const Offset(100, 350));
      scrollController.animateTo(
        1000,
        duration: const Duration(milliseconds: 500),
        curve: Curves.linear,
      );
      await tester.pumpAndSettle();
      expect(scrollController.offset, 1000);
      expect(controller.selectedIndexes, _range(12, 52));
      await gesture.up();
    });

    testWidgets("It goes on from where the app jumps to.", (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 2);
      scrollController.jumpTo(1000);
      await pumpSteps(tester, 2);
      expect(scrollController.offset, 1100);
      expect(controller.selectedIndexes, _range(12, 64));
      await gesture.up();
    });
  });

  group("What scrolls.", () {
    testWidgets("A page of a PageView around the view doesn't turn.",
        (tester) async {
      final pageController = PageController(initialPage: 1);
      addTearDown(pageController.dispose);
      await pumpApp(
        tester,
        PageView(
          controller: pageController,
          children: [const SizedBox(), createView(), const SizedBox()],
        ),
      );
      final gesture = await drag(tester, to: const Offset(5, 590));
      await pumpSteps(tester, 2);
      expect(scrollController.offset, 100);
      await moveTo(tester, gesture, const Offset(795, 310));
      await pumpSteps(tester, 2);
      expect(pageController.page, 1);
      await gesture.up();
    });

    for (final itemCount in [100, 16]) {
      testWidgets("Neither does one inside the view, around $itemCount items.",
          (tester) async {
        final pageController = PageController(initialPage: 1);
        addTearDown(pageController.dispose);
        await pumpApp(
          tester,
          createView(
            child: PageView(
              controller: pageController,
              children: [
                const SizedBox(),
                createGrid(itemCount: itemCount),
                const SizedBox()
              ],
            ),
          ),
        );
        final gesture = await drag(tester, to: const Offset(5, 310));
        await expectStopped(tester);
        await moveTo(tester, gesture, const Offset(5, 590));
        await pumpSteps(tester, 2);
        expect(scrollController.offset, itemCount == 100 ? 100 : 0);
        expect(pageController.page, 1);
        await gesture.up();
      });
    }

    testWidgets("Nor one that turns the way the grid scrolls, at its end.",
        (tester) async {
      final pageController = PageController();
      addTearDown(pageController.dispose);
      await pumpApp(
        tester,
        createView(
          child: PageView(
            controller: pageController,
            scrollDirection: Axis.vertical,
            children: [createGrid(itemCount: 28), const SizedBox()],
          ),
        ),
      );
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 4);
      expect(scrollController.offset, 100);
      expect(pageController.page, 0);
      await gesture.up();
    });

    testWidgets("A page around a grid that doesn't scroll stays.",
        (tester) async {
      final gridController = ScrollController();
      addTearDown(gridController.dispose);
      await pumpApp(
        tester,
        SingleChildScrollView(
          controller: scrollController,
          child: createView(
            child: createGrid(
              controller: gridController,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
            ),
          ),
        ),
      );
      final gesture = await drag(tester, to: _atBottom);
      expect(controller.selectedIndexes, _range(12, 20));
      await expectStopped(tester);
      expect(scrollController.offset, 0);
      expect(gridController.offset, 0);
      await gesture.up();
    });

    testWidgets("A page inside the view scrolls for a grid that doesn't.",
        (tester) async {
      final gridController = ScrollController();
      addTearDown(gridController.dispose);
      await pumpApp(
        tester,
        createView(
          child: SingleChildScrollView(
            controller: scrollController,
            child: Column(
              children: [
                createGrid(
                  controller: gridController,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 40,
                ),
                const SizedBox(height: 100),
              ],
            ),
          ),
        ),
      );
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 2);
      // All the items are in the grid itself, which has nothing to scroll.
      expect(gridController.offset, 0);
      expect(scrollController.offset, 100);
      await gesture.up();
    });

    testWidgets("Nothing, if nothing in the view scrolls.", (tester) async {
      await pumpApp(
        tester,
        createView(
            child: Column(children: [
          for (var i = 0; i < 6; i++) Expanded(child: _createItem(i)),
        ])),
      );
      final gesture = await drag(tester, to: _atBottom);
      expect(controller.selectedIndexes, {3, 4, 5});
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
      await gesture.up();
    });

    testWidgets("With rows that scroll sideways, the one at whose edge it is.",
        (tester) async {
      final rowControllers = [for (var i = 0; i < 20; i++) ScrollController()];
      for (final rowController in rowControllers) {
        addTearDown(rowController.dispose);
      }
      await pumpApp(
        tester,
        createView(
          child: ListView.builder(
            controller: scrollController,
            itemExtent: 100,
            itemCount: rowControllers.length,
            itemBuilder: (_, row) => ListView.builder(
              controller: rowControllers[row],
              scrollDirection: Axis.horizontal,
              itemExtent: 200,
              itemCount: 10,
              itemBuilder: (_, i) => _createItem(row * 10 + i),
            ),
          ),
        ),
      );
      final gesture = await drag(tester, to: const Offset(790, 310));
      await pumpSteps(tester, 3);
      expect(rowControllers[3].offset, 150);
      expect(rowControllers[2].offset, 0);
      expect(scrollController.offset, 0);
      expect(controller.selectedIndexes, _range(30, 34));

      await moveTo(tester, gesture, const Offset(300, 590));
      await pumpSteps(tester, 3);
      expect(scrollController.offset, 150);
      expect(rowControllers[3].offset, 150);
      expect(controller.selectedIndexes, _range(30, 71));
      await gesture.up();
    });

    testWidgets("With a grid that scrolls in a page that does, first the grid.",
        (tester) async {
      final gridController = ScrollController();
      addTearDown(gridController.dispose);
      await pumpApp(
        tester,
        createView(
          child: createScrollView([
            SliverToBoxAdapter(
              child: SizedBox(
                height: 600,
                child: createGrid(controller: gridController, itemCount: 28),
              ),
            ),
            _createSection(28, 40),
          ]),
        ),
      );
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 2);
      expect(gridController.offset, 100);
      expect(scrollController.offset, 0);
      await pumpSteps(tester, 5);
      expect(gridController.offset, 100);
      expect(scrollController.offset, greaterThanOrEqualTo(150));
      expect(gridController.position.isScrollingNotifier.value, isFalse);
      expect(controller.selectedIndexes, contains(28));
      await gesture.up();
    });

    testWidgets("In a NestedScrollView, the grid, and its header stays.",
        (tester) async {
      await pumpApp(
        tester,
        NestedScrollView(
          controller: scrollController,
          headerSliverBuilder: (_, __) => [_createHeader(height: 200)],
          body: createView(
            child: GridView.builder(
              gridDelegate: _gridDelegate,
              itemCount: 100,
              itemBuilder: (_, i) => _createItem(i),
            ),
          ),
        ),
      );
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 4);
      expect(scrollController.offset, 0);
      // The grid starts at 200, and scrolled by 200.
      expect(controller.selectedIndexes, _range(4, 20));
      await gesture.up();
    });

    testWidgets("A list of pages settles on one when it stops.",
        (tester) async {
      await pumpApp(
        tester,
        createView(child: createGrid(physics: const PageScrollPhysics())),
      );
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 8);
      expect(scrollController.offset, 400);
      expect(controller.selectedIndexes, _range(12, 36));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(scrollController.offset, moreOrLessEquals(600, epsilon: 1));
    });
  });

  group("Changing autoScroll during a drag.", () {
    const off = DragSelectAutoScroll.steady(hotspotExtent: 0);

    testWidgets("Another speed applies right away.", (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 2);
      await pumpApp(
        tester,
        createView(autoScroll: const DragSelectAutoScroll.steady(speed: 1200)),
      );
      expect(scrollController.offset, 100);
      await pumpSteps(tester, 3);
      expect(scrollController.offset, moreOrLessEquals(460));
      await gesture.up();
    });

    testWidgets("Turning it off stops it.", (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 2);
      await pumpApp(tester, createView(autoScroll: off));
      expect(scrollController.offset, 100);
      await expectStopped(tester);
      await gesture.up();
    });

    testWidgets("Turning it on starts it, with the finger still.",
        (tester) async {
      await pumpApp(tester, createView(autoScroll: off));
      final gesture = await drag(tester, to: _atBottom);
      await expectStopped(tester);
      await pumpApp(tester, createView());
      await tester.pump();
      await pumpSteps(tester, 2);
      expect(scrollController.offset, 100);
      await gesture.up();
    });
  });

  group("Accelerating.", () {
    const accelerating = DragSelectAutoScroll.accelerating();

    /// Long enough for not getting to its end.
    Widget createLongView({
      DragSelectAutoScroll autoScroll = accelerating,
      int itemCount = 10000,
    }) =>
        createView(
          autoScroll: autoScroll,
          child: createGrid(itemCount: itemCount),
        );

    /// Lets it get to its full speed, which takes 5 seconds and 5500 pixels.
    Future<void> pumpToFullSpeed(WidgetTester tester) => pumpSteps(tester, 60);

    /// Checks how much is scrolled, either way, in the next half second.
    Future<void> expectToScroll(
      WidgetTester tester,
      double distance, [
      ScrollController? controller,
    ]) async {
      final before = (controller ?? scrollController).offset;
      await pumpSteps(tester, 5);
      expect(
        ((controller ?? scrollController).offset - before).abs(),
        moreOrLessEquals(distance),
      );
    }

    Future<void> expectStartSpeed(WidgetTester tester, [ScrollController? c]) =>
        expectToScroll(tester, 250, c);

    Future<void> expectFullSpeed(WidgetTester tester, [ScrollController? c]) =>
        expectToScroll(tester, 1000, c);

    for (final framesPerSecond in [10, 60, 120]) {
      testWidgets(
          "Starts steady, speeds up and stays at 4 times the speed, at "
          "$framesPerSecond frames per second.", (tester) async {
        await pumpApp(tester, createLongView());
        final gesture = await drag(tester, to: _atBottom);
        final offsets = <double>[];
        for (var second = 0; second < 8; second++) {
          for (var i = 0; i < framesPerSecond; i++) {
            await tester.pump(
              Duration(microseconds: (1000000 / framesPerSecond).round()),
            );
          }
          offsets.add(scrollController.offset);
        }

        const expected = {
          1: 500.0,
          2: 1187.5,
          3: 2250.0,
          4: 3687.5,
          5: 5500.0,
          6: 7500.0,
          8: 11500.0,
        };
        for (final MapEntry(key: seconds, value: offset) in expected.entries) {
          expect(
            offsets[seconds - 1],
            // A frame isn't a whole number of microseconds.
            moreOrLessEquals(offset, epsilon: 1),
            reason: "after $seconds seconds",
          );
        }
        await gesture.up();
      });
    }

    testWidgets("Takes other speeds.", (tester) async {
      await pumpApp(
        tester,
        createLongView(
          autoScroll: const DragSelectAutoScroll.accelerating(
            speed: 200,
            maxSpeed: 5000,
          ),
        ),
      );
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 10);
      expect(scrollController.offset, moreOrLessEquals(200));
      await pumpSteps(tester, 50);
      await expectToScroll(tester, 2500);
      await gesture.up();
    });

    testWidgets("Steady never speeds up.", (tester) async {
      await pumpApp(
        tester,
        createLongView(autoScroll: const DragSelectAutoScroll.steady()),
      );
      final gesture = await drag(tester, to: _atBottom);
      await pumpToFullSpeed(tester);
      expect(scrollController.offset, moreOrLessEquals(3000));
      await expectStartSpeed(tester);
      await gesture.up();
    });

    testWidgets("Moving the finger along the edge, or beyond it, keeps it.",
        (tester) async {
      await pumpApp(tester, createLongView());
      final gesture = await drag(tester, to: _atBottom);
      const positions = [Offset(300, 540), Offset(790, 599), Offset(900, 700)];
      for (var i = 0; i < 60; i++) {
        await moveTo(tester, gesture, positions[i % positions.length]);
        await pumpSteps(tester);
      }
      expect(scrollController.offset, moreOrLessEquals(7500));
      await gesture.up();
    });

    group("Starts over.", () {
      testWidgets("When the finger leaves the edge, however shortly.",
          (tester) async {
        await pumpApp(tester, createLongView());
        final gesture = await drag(tester, to: _atBottom);
        await pumpToFullSpeed(tester);
        await expectFullSpeed(tester);
        // Between two frames.
        await gesture.moveTo(_atCenter);
        await moveTo(tester, gesture, _atBottom);
        await expectStartSpeed(tester);
        await gesture.up();
      });

      testWidgets("When the finger goes straight to the opposite edge.",
          (tester) async {
        await pumpApp(tester, createLongView());
        final gesture = await drag(tester, to: _atBottom);
        await pumpToFullSpeed(tester);
        final before = scrollController.offset;
        await moveTo(tester, gesture, _atTop);
        await expectStartSpeed(tester);
        expect(scrollController.offset, lessThan(before));
        await gesture.up();
      });

      testWidgets("When another drag starts.", (tester) async {
        await pumpApp(tester, createLongView());
        final gesture = await drag(tester, to: _atBottom);
        await pumpToFullSpeed(tester);
        await gesture.up();
        await tester.pump();

        final nextGesture = await drag(tester, to: _atBottom);
        await expectStartSpeed(tester);
        await nextGesture.up();
      });

      testWidgets("When something else scrolls towards the same edge.",
          (tester) async {
        final gridController = ScrollController();
        addTearDown(gridController.dispose);
        // The grid scrolls up to 9400, and then the page around it.
        await pumpApp(
          tester,
          createView(
            autoScroll: accelerating,
            child: createScrollView([
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 600,
                  child: createGrid(controller: gridController, itemCount: 400),
                ),
              ),
              _createSection(400, 400),
            ]),
          ),
        );
        final gesture = await drag(tester, to: _atBottom);
        while (gridController.offset < 9400) {
          expect(scrollController.offset, 0);
          await pumpSteps(tester);
        }
        expect(scrollController.offset, 0);
        await expectStartSpeed(tester);
        await gesture.up();
      });

      testWidgets("When it got to the end and more items load.",
          (tester) async {
        // It scrolls up to 9400.
        await pumpApp(tester, createLongView(itemCount: 400));
        final gesture = await drag(tester, to: _atBottom);
        await pumpSteps(tester, 80);
        expect(scrollController.offset, 9400);
        await expectStopped(tester);

        await pumpApp(tester, createLongView());
        await tester.pump();
        await expectStartSpeed(tester);
        await gesture.up();
      });

      testWidgets("After an animation of the app.", (tester) async {
        await pumpApp(tester, createLongView());
        final gesture = await drag(tester, to: _atBottom);
        await pumpToFullSpeed(tester);
        scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 450),
          curve: Curves.linear,
        );
        await tester.pump();
        await pumpSteps(tester, 5);
        expect(scrollController.offset, 0);
        await expectStartSpeed(tester);
        await gesture.up();
      });

      testWidgets("When autoScroll changes.", (tester) async {
        await pumpApp(
          tester,
          createLongView(autoScroll: const DragSelectAutoScroll.steady()),
        );
        final gesture = await drag(tester, to: _atBottom);
        await pumpToFullSpeed(tester);
        await pumpApp(tester, createLongView());
        await expectStartSpeed(tester);
        await gesture.up();
      });
    });

    group("Goes on at the same speed.", () {
      testWidgets("When the app rebuilds the view.", (tester) async {
        await pumpApp(tester, createLongView());
        final gesture = await drag(tester, to: _atBottom);
        await pumpToFullSpeed(tester);
        await pumpApp(
          tester,
          // Not const, so that it's another object.
          createLongView(
            autoScroll: DragSelectAutoScroll.accelerating(hotspotExtent: 64),
          ),
        );
        await expectFullSpeed(tester);
        await gesture.up();
      });

      testWidgets("When more items load before it gets to the end.",
          (tester) async {
        await pumpApp(tester, createLongView(itemCount: 400));
        final gesture = await drag(tester, to: _atBottom);
        await pumpToFullSpeed(tester);
        await pumpApp(tester, createLongView());
        await expectFullSpeed(tester);
        await gesture.up();
      });

      testWidgets("When the app jumps elsewhere.", (tester) async {
        await pumpApp(tester, createLongView());
        final gesture = await drag(tester, to: _atBottom);
        await pumpToFullSpeed(tester);
        scrollController.jumpTo(1000);
        await expectFullSpeed(tester);
        await gesture.up();
      });

      testWidgets("After a long frame, which only counts as a short one.",
          (tester) async {
        await pumpApp(tester, createLongView());
        final gesture = await drag(tester, to: _atBottom);
        await pumpSteps(tester, 4);
        await tester.pump(const Duration(seconds: 10));
        expect(scrollController.offset, 250);
        await expectStartSpeed(tester);
        await gesture.up();
      });

      testWidgets("After the animations of the page were off.", (tester) async {
        Future<void> pumpPage({required bool enabled}) => pumpApp(
              tester,
              TickerMode(enabled: enabled, child: createLongView()),
            );
        await pumpPage(enabled: true);
        final gesture = await drag(tester, to: _atBottom);
        await pumpSteps(tester, 4);
        await pumpPage(enabled: false);
        await tester.pump(const Duration(seconds: 10));
        expect(scrollController.offset, 200);
        await pumpPage(enabled: true);
        // The time that they were off counts as one step at most.
        await expectStartSpeed(tester);
        expect(scrollController.offset, inInclusiveRange(450, 500));
        await gesture.up();
      });

      testWidgets("After either of them at full speed.", (tester) async {
        Future<void> pumpPage({required bool enabled}) => pumpApp(
              tester,
              TickerMode(enabled: enabled, child: createLongView()),
            );
        await pumpPage(enabled: true);
        final gesture = await drag(tester, to: _atBottom);
        await pumpToFullSpeed(tester);
        await tester.pump(const Duration(seconds: 10));
        await expectFullSpeed(tester);

        await pumpPage(enabled: false);
        await tester.pump(const Duration(seconds: 10));
        await pumpPage(enabled: true);
        await pumpSteps(tester);
        await expectFullSpeed(tester);
        await gesture.up();
      });
    });

    group("Skips nothing.", () {
      late List<int> asked;

      setUp(() => asked = []);

      /// Compares lists, because comparing big sets takes long.
      void expectSelected(int first, int last) => expect(
            controller.selectedIndexes.toList()..sort(),
            _range(first, last).toList(),
          );

      Widget createAskingView(Widget child) => DragSelectView(
            controller: controller,
            autoScroll: accelerating,
            canSelect: (i) {
              asked.add(i);
              return true;
            },
            child: child,
          );

      for (final axis in Axis.values) {
        for (final reverse in [false, true]) {
          testWidgets(
              "With small items, ${axis.name} and reverse: $reverse, in either "
              "direction.", (tester) async {
            // 500 lines of 4 items, each line 20 long.
            await pumpApp(
              tester,
              createAskingView(
                GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisExtent: 20,
                  ),
                  controller: scrollController,
                  scrollDirection: axis,
                  reverse: reverse,
                  // It would let the content go beyond its ends.
                  physics: const BouncingScrollPhysics(),
                  itemCount: 2000,
                  itemBuilder: (_, i) => _createItem(i),
                ),
              ),
            );
            final length = axis == Axis.vertical ? 600.0 : 800.0;
            final end = 10000 - length;
            scrollController.addListener(
              () => expect(scrollController.offset, inInclusiveRange(0, end)),
            );

            /// In the first column, at [main] from where the grid starts.
            Offset at(double main) {
              final position = reverse ? length - main : main;
              return axis == Axis.vertical
                  ? Offset(100, position)
                  : Offset(position, 100);
            }

            final gesture =
                await drag(tester, from: at(310), to: at(length - 9));
            while (scrollController.offset < end) {
              final before = scrollController.offset;
              await pumpSteps(tester);
              expect(scrollController.offset, greaterThan(before));
              final line = (scrollController.offset + length - 9) ~/ 20;
              expectSelected(60, line * 4);
            }
            expect(scrollController.offset, end);
            expectSelected(60, 1996);
            await expectStopped(tester);

            await moveTo(tester, gesture, at(11));
            while (scrollController.offset > 0) {
              final before = scrollController.offset;
              await pumpSteps(tester);
              expect(scrollController.offset, lessThan(before));
              final index = (scrollController.offset + 11) ~/ 20 * 4;
              expectSelected(
                index < 60 ? index : 60,
                index < 60 ? 60 : index,
              );
            }
            expect(scrollController.offset, 0);
            expectSelected(0, 60);
            await expectStopped(tester);
            expect(asked, [
              for (var i = 60; i <= 1996; i++) i,
              for (var i = 59; i >= 0; i--) i,
            ]);
            await gesture.up();
          });
        }
      }

      testWidgets("In a list that doesn't know how long it is.",
          (tester) async {
        await pumpApp(
          tester,
          createAskingView(
            ListView.builder(
              controller: scrollController,
              itemCount: 1000,
              itemBuilder: (_, i) => SizedBox(
                // Longer towards the end, so the list guesses it wrong.
                height: 10 + i % 7 * 5 + i / 50,
                child: _createItem(i),
              ),
            ),
          ),
        );
        final gesture = await drag(tester, to: _atBottom);
        final start = asked.first;
        await pumpSteps(tester, 250);
        final position = scrollController.position;
        expect(position.pixels, position.maxScrollExtent);
        expect(tester.getRect(find.byKey(const ValueKey(999))).bottom,
            moreOrLessEquals(600));
        expectSelected(start, 999);
        await expectStopped(tester);

        await moveTo(tester, gesture, const Offset(100, 5));
        await pumpSteps(tester, 250);
        expect(scrollController.offset, 0);
        expect(tester.getTopLeft(find.byKey(const ValueKey(0))).dy, 0);
        expectSelected(0, start);
        await expectStopped(tester);
        expect(asked, [
          for (var i = start; i <= 999; i++) i,
          for (var i = start - 1; i >= 0; i--) i,
        ]);
        await gesture.up();
      });

      testWidgets("Even if a frame scrolls several screens.", (tester) async {
        await pumpApp(
          tester,
          DragSelectView(
            controller: controller,
            autoScroll: const DragSelectAutoScroll.steady(speed: 30000),
            canSelect: (i) {
              asked.add(i);
              return true;
            },
            child: createGrid(itemCount: 2000),
          ),
        );
        final gesture = await drag(tester, to: _atBottom);
        for (var i = 1; i <= 3; i++) {
          await pumpSteps(tester);
          expect(scrollController.offset, i * 3000);
          expectSelected(12, (i * 3000 + 590) ~/ 100 * 4);
        }
        await gesture.moveTo(_atCenter);
        await pumpSteps(tester);
        expect(scrollController.offset, moreOrLessEquals(9150));
        final last = (9150 + 310) ~/ 100 * 4;
        expectSelected(12, last);
        // Up to where it was before the finger left the edge.
        expect(asked.toSet(), _range(12, 380));
        await gesture.up();
      });

      Widget createShrinkingView(int itemCount) =>
          createAskingView(createGrid(itemCount: itemCount));

      // It's at 7500 by then: the new end is before that, or a bit further.
      for (final itemCount in [200, 336]) {
        testWidgets("When the list gets shorter, to $itemCount items.",
            (tester) async {
          await pumpApp(tester, createShrinkingView(10000));
          final gesture = await drag(tester, to: _atBottom);
          await pumpToFullSpeed(tester);
          asked.clear();

          await pumpApp(tester, createShrinkingView(itemCount));
          await pumpSteps(tester, 5);
          expect(scrollController.offset, itemCount / 4 * 100 - 600);
          expect(controller.selectedIndexes, _range(12, itemCount - 4));
          expect(asked, everyElement(lessThan(itemCount)));
          await expectStopped(tester);
          await gesture.up();
        });
      }

      testWidgets("When the list gets shorter on the way back.",
          (tester) async {
        startAt(20000);
        await pumpApp(tester, createShrinkingView(10000));
        final gesture = await drag(tester, to: _atTop);
        await pumpToFullSpeed(tester);
        asked.clear();

        // It scrolls up to 4400 now.
        await pumpApp(tester, createShrinkingView(200));
        await tester.pump();
        expect(scrollController.offset, 4400);
        await expectFullSpeed(tester);
        await pumpSteps(tester, 20);
        expect(scrollController.offset, moreOrLessEquals(0));
        expect(controller.selectedIndexes, containsAll(_range(0, 199)));
        expect(asked, everyElement(lessThan(200)));
        await expectStopped(tester);
        await gesture.up();
      });
    });
  });
}

/// A header with a fixed [height].
class _Header extends SliverPersistentHeaderDelegate {
  const _Header(this.height);

  final double height;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      const ColoredBox(color: Colors.black, child: SizedBox.expand());

  @override
  bool shouldRebuild(_Header oldDelegate) => height != oldDelegate.height;
}

/// Rebuilds when a scroll ends, as an app may do.
class _Listener extends StatefulWidget {
  const _Listener({required this.onEnd, required this.child});

  final VoidCallback onEnd;
  final Widget child;

  @override
  State<_Listener> createState() => _ListenerState();
}

class _ListenerState extends State<_Listener> {
  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollEndNotification>(
        onNotification: (_) {
          setState(widget.onEnd);
          return false;
        },
        child: widget.child,
      );
}
