import 'package:drag_select_grid_view/src/next/drag_select_auto_scroll.dart';
import 'package:drag_select_grid_view/src/next/drag_select_controller.dart';
import 'package:drag_select_grid_view/src/next/drag_select_item.dart';
import 'package:drag_select_grid_view/src/next/drag_select_view.dart';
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
    Widget? child,
  }) =>
      DragSelectView(
        key: key,
        controller: controller,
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

  group("What it selects.", () {
    /// The index of the item that's at [position] on the screen.
    int? itemAt(WidgetTester tester, Offset position) {
      for (final element in find.byType(DragSelectItem).evaluate()) {
        final item = find.byWidget(element.widget);
        if (tester.getRect(item).contains(position)) {
          return (element.widget as DragSelectItem).index;
        }
      }
      return null;
    }

    testWidgets("Is up to the item under the still finger, in every frame.",
        (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      expect(controller.selectedIndexes, _range(12, 20));
      while (scrollController.offset < 1900) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          controller.selectedIndexes,
          _range(12, itemAt(tester, _atBottom)!),
        );
      }
      expect(controller.selectedIndexes, _range(12, 96));

      await moveTo(tester, gesture, _atTop);
      while (scrollController.offset > 0) {
        await tester.pump(const Duration(milliseconds: 16));
        final index = itemAt(tester, _atTop)!;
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
        last = itemAt(tester, _atBottom) ?? last;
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

  group("It stops.", () {
    testWidgets("As soon as the finger leaves the edge, until it's back.",
        (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 2);
      await moveTo(tester, gesture, _atCenter);
      expect(scrollController.offset, 100);
      await expectStopped(tester);

      await moveTo(tester, gesture, _atBottom);
      await pumpSteps(tester);
      expect(scrollController.offset, 100 + _step);
      await gesture.up();
    });

    testWidgets("When the finger is lifted.", (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 2);
      await gesture.up();
      await expectStopped(tester);
      expect(scrollController.offset, 100);
      expect(controller.selectedIndexes, _range(12, 24));
    });

    testWidgets("When the gesture is canceled.", (tester) async {
      await pumpApp(tester, createView());
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 2);
      await gesture.cancel();
      await expectStopped(tester);
      expect(scrollController.offset, 100);
    });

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

    testWidgets("It stops where the physics refuse to go on.", (tester) async {
      await pumpApp(
        tester,
        createView(child: createGrid(physics: const _LimitedPhysics(120))),
      );
      final gesture = await drag(tester, to: _atBottom);
      await pumpSteps(tester, 4);
      expect(scrollController.offset, 120);
      await expectStopped(tester);
      await gesture.up();
    });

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

      await gesture.up();
      expect(notifications, hasLength(7));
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

/// Physics that don't let anything scroll beyond [limit].
class _LimitedPhysics extends ScrollPhysics {
  const _LimitedPhysics(this.limit, {super.parent});

  final double limit;

  @override
  _LimitedPhysics applyTo(ScrollPhysics? ancestor) =>
      _LimitedPhysics(limit, parent: buildParent(ancestor));

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) =>
      value > limit ? value - limit : 0;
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
