import 'dart:ui' show GestureSettings;

import 'package:drag_select_grid_view/drag_select_grid_view.dart';
import 'package:drag_select_grid_view/src/drag_select_controller.dart'
    show DragSelectControllerGestures;
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _longPress = DragSelectTrigger.longPress();
const _crossAxis = DragSelectTrigger.crossAxis();
const _crossAxisWhenSelecting =
    DragSelectTrigger.crossAxis(onlyWhenSelecting: true);

/// The items are found by this key, whatever they show.
Finder _item(int index) => find.byKey(ValueKey(index));

Widget _createItem(int index, {Widget? child}) => DragSelectItem(
      key: ValueKey(index),
      index: index,
      builder: (_, __) => child ?? SizedBox.expand(child: Text("$index")),
    );

/// A grid with 4 columns of items 200 wide and 100 tall, in 6 visible rows.
Widget _createGrid({
  int itemCount = 12,
  bool reverse = false,
  Axis scrollDirection = Axis.vertical,
  ScrollPhysics? physics,
}) =>
    GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisExtent: 100,
      ),
      reverse: reverse,
      scrollDirection: scrollDirection,
      physics: physics,
      itemCount: itemCount,
      itemBuilder: (_, i) => _createItem(i),
    );

void main() {
  late DragSelectController controller;

  setUp(() => controller = DragSelectController());

  Widget createApp(
    Widget home, {
    TextDirection textDirection = TextDirection.ltr,
  }) =>
      MaterialApp(
        home: Directionality(textDirection: textDirection, child: home),
      );

  /// Has only [DragSelectTrigger.crossAxis] by default.
  Widget createView({
    bool Function(int)? canSelect,
    DragSelectDrag dragBehavior = const DragSelectDrag.select(),
    List<DragSelectTrigger> dragTriggers = const [_crossAxis],
    DragSelectAutoScroll autoScroll = const DragSelectAutoScroll.steady(),
    Widget? child,
  }) =>
      DragSelectView(
        controller: controller,
        canSelect: canSelect,
        dragBehavior: dragBehavior,
        dragTriggers: dragTriggers,
        autoScroll: autoScroll,
        child: child ?? _createGrid(),
      );

  Future<void> pumpView(WidgetTester tester, Widget view) =>
      tester.pumpWidget(createApp(view));

  Future<void> select(WidgetTester tester, Set<int> indexes) async {
    controller.selectedIndexes = indexes;
    await tester.pump();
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
      moveTo(tester, gesture, tester.getCenter(_item(index)));

  Future<void> release(WidgetTester tester, TestGesture gesture) async {
    await gesture.up();
    await tester.pump();
  }

  Future<TestGesture> longPressItem(WidgetTester tester, int index) async {
    final gesture = await tester.startGesture(tester.getCenter(_item(index)));
    await tester.pump(const Duration(seconds: 1));
    return gesture;
  }

  /// Swipes from one item to another, without lifting the finger.
  Future<TestGesture> swipe(
    WidgetTester tester, {
    required int from,
    required int to,
    PointerDeviceKind kind = PointerDeviceKind.touch,
  }) async {
    final gesture = await tester.startGesture(
      tester.getCenter(_item(from)),
      kind: kind,
    );
    await tester.pump();
    await moveToItem(tester, gesture, to);
    return gesture;
  }

  ScrollPosition findScrollPosition(WidgetTester tester, [Finder? scrollable]) {
    return tester
        .state<ScrollableState>(scrollable ?? find.byType(Scrollable))
        .position;
  }

  group("After a long press selected something.", () {
    Future<void> longPressFirst(
      WidgetTester tester, {
      List<DragSelectTrigger> dragTriggers = const [_longPress, _crossAxis],
      Axis scrollDirection = Axis.vertical,
      int itemCount = 12,
      int index = 0,
    }) async {
      await pumpView(
        tester,
        createView(
          dragTriggers: dragTriggers,
          child: _createGrid(
            scrollDirection: scrollDirection,
            itemCount: itemCount,
          ),
        ),
      );
      await release(tester, await longPressItem(tester, index));
      expect(controller.selectedIndexes, {index});
    }

    testWidgets("A sideways swipe selects nothing by default.", (tester) async {
      await longPressFirst(tester, dragTriggers: const [_longPress]);
      await release(tester, await swipe(tester, from: 0, to: 1));
      expect(controller.selectedIndexes, {0});
    });

    testWidgets("A sideways swipe goes on selecting.", (tester) async {
      await longPressFirst(tester);
      final gesture = await tester.startGesture(tester.getCenter(_item(0)));
      // In steps, the first one just enough to be a swipe.
      await gesture.moveBy(const Offset(30, 0));
      await moveToItem(tester, gesture, 1);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0, 1});
    });

    testWidgets("In a horizontal grid, a swipe up or down goes on selecting.",
        (tester) async {
      await longPressFirst(tester, scrollDirection: Axis.horizontal);
      final gesture = await tester.startGesture(tester.getCenter(_item(0)));
      await gesture.moveBy(const Offset(0, 30));
      await moveToItem(tester, gesture, 1);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0, 1});
    });

    testWidgets("Dragging along the scroll direction scrolls.", (tester) async {
      await longPressFirst(tester, itemCount: 40);
      final gesture = await tester.startGesture(tester.getCenter(_item(1)));
      await gesture.moveBy(const Offset(0, -30));
      await gesture.moveBy(const Offset(0, -30));
      await tester.pump();
      expect(controller.hasActiveDrag, isFalse);
      // Turning sideways afterwards doesn't select either.
      await gesture.moveBy(const Offset(300, 0));
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0});
      expect(findScrollPosition(tester).pixels, greaterThan(0));
    });

    testWidgets("Selects from the item where the finger came down.",
        (tester) async {
      await longPressFirst(tester, index: 4);
      // The first move already gets to another item.
      final gesture = await swipe(tester, from: 0, to: 1);
      expect(controller.selectedIndexes, {0, 1, 4});
      await moveToItem(tester, gesture, 2);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0, 1, 2, 4});
    });
  });

  group("Selecting.", () {
    testWidgets("Works in a mode entered with nothing selected.",
        (tester) async {
      await pumpView(tester, createView());
      controller.enterSelectionMode();
      await tester.pump();
      await release(tester, await swipe(tester, from: 2, to: 1));
      expect(controller.selectedIndexes, {1, 2});
    });

    testWidgets("Works in a DragSelectGridView.", (tester) async {
      await pumpView(
        tester,
        DragSelectGridView(
          controller: controller,
          dragTriggers: const [_crossAxis],
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
          ),
          itemCount: 12,
          itemBuilder: (_, i, __) => SizedBox.expand(key: ValueKey(i)),
        ),
      );
      await select(tester, {0});
      await release(tester, await swipe(tester, from: 1, to: 3));
      expect(controller.selectedIndexes, {0, 1, 2, 3});
    });

    testWidgets("Starts a selection.", (tester) async {
      await pumpView(tester, createView());
      final gesture = await swipe(tester, from: 1, to: 2);
      expect(controller.selectedIndexes, {1, 2});
      await moveToItem(tester, gesture, 7);
      await moveToItem(tester, gesture, 3);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {1, 2, 3});
      expect(controller.hasActiveDrag, isFalse);
    });

    testWidgets("Starts one next to a long press, whichever comes first.",
        (tester) async {
      await pumpView(
        tester,
        createView(dragTriggers: const [_longPress, _crossAxis]),
      );
      // Too short for a long press.
      var gesture = await tester.startGesture(tester.getCenter(_item(0)));
      await tester.pump(const Duration(milliseconds: 300));
      await moveToItem(tester, gesture, 1);
      expect(controller.selectedIndexes, {0, 1});
      await tester.pump(const Duration(seconds: 1));
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0, 1});

      controller.clear();
      await tester.pump();
      gesture = await longPressItem(tester, 0);
      expect(controller.selectedIndexes, {0});
      await moveToItem(tester, gesture, 1);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0, 1});
    });

    for (final trigger in [_longPress, _crossAxis]) {
      testWidgets(
          "If canSelect refuses the first item, the drag goes on, with "
          "${trigger == _longPress ? "a long press" : "a swipe"}.",
          (tester) async {
        await pumpView(
          tester,
          createView(canSelect: (i) => i > 1, dragTriggers: [trigger]),
        );
        final TestGesture gesture;
        if (trigger == _longPress) {
          gesture = await longPressItem(tester, 0);
        } else {
          gesture = await tester.startGesture(tester.getCenter(_item(0)));
          await gesture.moveBy(const Offset(40, 0));
          await tester.pump();
        }
        expect(controller.isSelecting, isFalse);
        expect(controller.hasActiveDrag, isTrue);
        await moveToItem(tester, gesture, 1);
        expect(controller.isSelecting, isFalse);
        await moveToItem(tester, gesture, 3);
        expect(controller.selectedIndexes, {2, 3});
        await moveToItem(tester, gesture, 1);
        expect(controller.isSelecting, isFalse);
        await release(tester, gesture);
        expect(controller.hasActiveDrag, isFalse);
      });
    }

    testWidgets("Twice, it works whenever either allows it.", (tester) async {
      for (final dragTriggers in const [
        [_crossAxis, _crossAxisWhenSelecting],
        [_crossAxisWhenSelecting, _crossAxis],
      ]) {
        await pumpView(tester, createView(dragTriggers: dragTriggers));
        controller.clear();
        await tester.pump();
        await release(tester, await swipe(tester, from: 1, to: 2));
        expect(controller.selectedIndexes, {1, 2});
      }
    });

    testWidgets("With onlyWhenSelecting, does nothing while not selecting.",
        (tester) async {
      await pumpView(
        tester,
        createView(dragTriggers: const [_crossAxisWhenSelecting]),
      );
      final gesture = await swipe(tester, from: 0, to: 1);
      // Not even if that changes on the way.
      controller.enterSelectionMode();
      await tester.pump();
      await moveToItem(tester, gesture, 2);
      await release(tester, gesture);
      expect(controller.selectedIndexes, isEmpty);
    });

    testWidgets("`selectOrUnselect` unselects from a selected item.",
        (tester) async {
      await pumpView(
        tester,
        createView(dragBehavior: const DragSelectDrag.selectOrUnselect()),
      );
      await select(tester, {1, 2});
      final gesture = await swipe(tester, from: 1, to: 2);
      expect(controller.selectedIndexes, isEmpty);
      // The drag goes on, although nothing is selected now.
      await moveToItem(tester, gesture, 1);
      expect(controller.selectedIndexes, {2});
      await release(tester, gesture);
    });

    testWidgets("A tap on an item still works.", (tester) async {
      await pumpView(tester, createView());
      await select(tester, {0});
      await tester.tap(_item(1));
      expect(controller.selectedIndexes, {0, 1});

      // Even if the finger moves a little.
      final gesture = await tester.startGesture(tester.getCenter(_item(1)));
      await gesture.moveBy(const Offset(10, 0));
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0});
    });

    testWidgets("Only starts if the finger moves mostly sideways.",
        (tester) async {
      // Nothing scrolls, which would go first.
      await pumpView(
        tester,
        createView(
          child: _createGrid(physics: const NeverScrollableScrollPhysics()),
        ),
      );
      await select(tester, {0});
      final start = tester.getCenter(_item(1));
      final gesture = await tester.startGesture(start);
      await moveTo(tester, gesture, start + const Offset(40, 90));
      expect(controller.selectedIndexes, {0});
      await moveTo(tester, gesture, start + const Offset(160, 90));
      expect(controller.selectedIndexes, {0, 1, 2, 3, 4, 5, 6});
      await release(tester, gesture);
    });

    testWidgets("Works again after a canceled gesture.", (tester) async {
      await pumpView(tester, createView());
      await select(tester, {0});
      final gesture = await swipe(tester, from: 1, to: 2);
      await gesture.cancel();
      await tester.pump();
      expect(controller.hasActiveDrag, isFalse);
      await release(tester, await swipe(tester, from: 5, to: 6));
      expect(controller.selectedIndexes, {0, 1, 2, 5, 6});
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
                createView(
                  child: _createGrid(
                    scrollDirection: scrollDirection,
                    reverse: reverse,
                  ),
                ),
              ),
            );
            controller.enterSelectionMode();
            await tester.pump();
            // Along the scroll direction,
            await release(tester, await swipe(tester, from: 1, to: 5));
            expect(controller.selectedIndexes, isEmpty);
            // and across it.
            final gesture = await swipe(tester, from: 1, to: 2);
            expect(controller.selectedIndexes, {1, 2});
            await moveToItem(tester, gesture, 6);
            await release(tester, gesture);
            expect(controller.selectedIndexes, {1, 2, 3, 4, 5, 6});
          });
        }
      }
    }
  });

  group("Turning down after starting sideways.", () {
    for (final (name, autoScroll) in [
      ("steady", const DragSelectAutoScroll.steady()),
      ("accelerating", const DragSelectAutoScroll.accelerating()),
    ]) {
      testWidgets("Reaches `$name` auto-scroll and goes on selecting.",
          (tester) async {
        await pumpView(
          tester,
          createView(
            autoScroll: autoScroll,
            child: _createGrid(itemCount: 100),
          ),
        );
        controller.enterSelectionMode();
        await tester.pump();
        final position = findScrollPosition(tester);
        final gesture = await swipe(tester, from: 4, to: 5);
        await moveTo(tester, gesture, const Offset(300, 590));
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(position.pixels, greaterThan(100));
        final reached = controller.selectedIndexes.length;
        expect(reached, greaterThan(20));
        expect(controller.selectedIndexes, {
          for (var i = 0; i < reached; i++) 4 + i,
        });

        // It slows down, and selects nothing more.
        final pixels = position.pixels;
        await release(tester, gesture);
        await tester.pumpAndSettle();
        expect(position.pixels, moreOrLessEquals(pixels + 75));
        expect(controller.selectedIndexes, hasLength(reached));
      });
    }
  });

  group("While the finger is down.", () {
    /// Lifts [gesture], and checks that the next swipe works.
    Future<void> expectNextSwipeWorks(
      WidgetTester tester,
      TestGesture gesture,
    ) async {
      await release(tester, gesture);
      expect(controller.hasActiveDrag, isFalse);
      await select(tester, {0});
      await release(tester, await swipe(tester, from: 9, to: 10));
      expect(controller.selectedIndexes, {0, 9, 10});
    }

    testWidgets("Clearing ends the drag.", (tester) async {
      await pumpView(tester, createView());
      await select(tester, {0});
      final gesture = await swipe(tester, from: 1, to: 2);
      controller.clear();
      await tester.pump();
      await moveToItem(tester, gesture, 3);
      expect(controller.selectedIndexes, isEmpty);

      // The same finger doesn't start another one.
      controller.enterSelectionMode();
      await tester.pump();
      await moveToItem(tester, gesture, 5);
      expect(controller.selectedIndexes, isEmpty);
      await expectNextSwipeWorks(tester, gesture);
    });

    testWidgets("Back ends the drag.", (tester) async {
      await pumpView(tester, createView());
      await select(tester, {0});
      final gesture = await swipe(tester, from: 1, to: 2);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(controller.isSelecting, isFalse);
      await moveToItem(tester, gesture, 3);
      expect(controller.selectedIndexes, isEmpty);
      await expectNextSwipeWorks(tester, gesture);
    });

    testWidgets("Setting another selection ends the drag.", (tester) async {
      await pumpView(tester, createView());
      await select(tester, {0});
      final gesture = await swipe(tester, from: 1, to: 2);
      await select(tester, {8});
      await moveToItem(tester, gesture, 3);
      expect(controller.selectedIndexes, {8});
      await expectNextSwipeWorks(tester, gesture);
    });

    testWidgets("Removing the trigger applies from the next drag on.",
        (tester) async {
      await pumpView(tester, createView());
      await select(tester, {0});
      final gesture = await swipe(tester, from: 1, to: 2);
      await pumpView(tester, createView(dragTriggers: const []));
      await moveToItem(tester, gesture, 3);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0, 1, 2, 3});
      expect(controller.hasActiveDrag, isFalse);

      await release(tester, await swipe(tester, from: 5, to: 6));
      expect(controller.selectedIndexes, {0, 1, 2, 3});
    });

    testWidgets("Clearing and removing the trigger leave nothing stuck.",
        (tester) async {
      for (final trigger in [_longPress, _crossAxis]) {
        await pumpView(tester, createView(dragTriggers: [trigger]));
        await select(tester, {0});
        final gesture = trigger == _longPress
            ? await longPressItem(tester, 1)
            : await swipe(tester, from: 1, to: 2);
        expect(controller.hasActiveDrag, isTrue);
        controller.clear();
        await pumpView(tester, createView(dragTriggers: const []));
        await release(tester, gesture);

        await pumpView(tester, createView());
        await select(tester, {0});
        await release(tester, await swipe(tester, from: 5, to: 6));
        expect(controller.selectedIndexes, {0, 5, 6});
      }
    });

    testWidgets("Clearing before the finger moved leaves the swipe alone.",
        (tester) async {
      await pumpView(
        tester,
        PageView(
          children: [
            createView(dragTriggers: const [_crossAxisWhenSelecting]),
            const Text("Next page"),
          ],
        ),
      );
      await select(tester, {0});
      final gesture = await tester.startGesture(tester.getCenter(_item(3)));
      controller.clear();
      await tester.pump();
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.moveBy(const Offset(-500, 0));
      await release(tester, gesture);
      await tester.pumpAndSettle();
      expect(controller.selectedIndexes, isEmpty);
      expect(find.text("Next page"), findsOneWidget);
    });

    testWidgets(
        "With onlyWhenSelecting, unselecting everything doesn't end it.",
        (tester) async {
      await pumpView(
        tester,
        createView(
          dragBehavior: const DragSelectDrag.selectOrUnselect(),
          dragTriggers: const [_crossAxisWhenSelecting],
        ),
      );
      await select(tester, {1, 2});
      final gesture = await swipe(tester, from: 1, to: 2);
      expect(controller.isSelecting, isFalse);
      await moveToItem(tester, gesture, 1);
      expect(controller.selectedIndexes, {2});
      await release(tester, gesture);
      expect(controller.hasActiveDrag, isFalse);
    });

    testWidgets("Changing onlyWhenSelecting applies from the next drag on.",
        (tester) async {
      await pumpView(tester, createView());
      var gesture = await swipe(tester, from: 1, to: 2);
      await pumpView(
        tester,
        createView(dragTriggers: const [_crossAxisWhenSelecting]),
      );
      await moveToItem(tester, gesture, 3);
      expect(controller.selectedIndexes, {1, 2, 3});
      controller.clear();
      await tester.pump();
      await moveToItem(tester, gesture, 2);
      await release(tester, gesture);
      expect(controller.selectedIndexes, isEmpty);

      // Between coming down and moving, too.
      gesture = await tester.startGesture(tester.getCenter(_item(1)));
      await pumpView(tester, createView());
      await moveToItem(tester, gesture, 2);
      await release(tester, gesture);
      expect(controller.selectedIndexes, isEmpty);

      gesture = await tester.startGesture(tester.getCenter(_item(1)));
      await pumpView(
        tester,
        createView(dragTriggers: const [_crossAxisWhenSelecting]),
      );
      await moveToItem(tester, gesture, 2);
      await release(tester, gesture);
      expect(controller.selectedIndexes, isEmpty);
      expect(controller.hasActiveDrag, isFalse);
    });

    testWidgets("Removing the view ends the drag.", (tester) async {
      await pumpView(tester, createView());
      await select(tester, {0});
      final gesture = await swipe(tester, from: 1, to: 2);
      await pumpView(tester, const SizedBox());
      expect(controller.hasActiveDrag, isFalse);
      await gesture.moveTo(const Offset(700, 50));
      await gesture.up();
      expect(controller.selectedIndexes, {0, 1, 2});
      expect(tester.takeException(), isNull);
    });
  });

  group("A second finger.", () {
    const both = [_longPress, _crossAxis];

    testWidgets("Swiping doesn't touch a long-press drag.", (tester) async {
      await pumpView(tester, createView(dragTriggers: both));
      final first = await longPressItem(tester, 0);
      final second = await swipe(tester, from: 5, to: 6);
      expect(controller.selectedIndexes, {0});
      await moveToItem(tester, first, 1);
      expect(controller.selectedIndexes, {0, 1});
      await moveToItem(tester, second, 7);
      await release(tester, second);
      expect(controller.selectedIndexes, {0, 1});
      await moveToItem(tester, first, 2);
      await release(tester, first);
      expect(controller.selectedIndexes, {0, 1, 2});
    });

    testWidgets("Swiping doesn't touch a sideways drag.", (tester) async {
      await pumpView(tester, createView(dragTriggers: both));
      await select(tester, {0});
      final first = await swipe(tester, from: 1, to: 2);
      final second = await swipe(tester, from: 5, to: 6);
      expect(controller.selectedIndexes, {0, 1, 2});
      await release(tester, second);
      await moveToItem(tester, first, 3);
      await release(tester, first);
      expect(controller.selectedIndexes, {0, 1, 2, 3});
    });

    testWidgets("Doesn't take over from one that didn't move yet.",
        (tester) async {
      // Otherwise the second finger would be the one that scrolls.
      await pumpView(
        tester,
        createView(
          child: _createGrid(physics: const NeverScrollableScrollPhysics()),
        ),
      );
      await select(tester, {0});
      final first = await tester.startGesture(tester.getCenter(_item(1)));
      final second = await swipe(tester, from: 9, to: 10);
      expect(controller.selectedIndexes, {0});
      await moveToItem(tester, first, 2);
      expect(controller.selectedIndexes, {0, 1, 2});
      await release(tester, second);
      await release(tester, first);
      expect(controller.selectedIndexes, {0, 1, 2});
    });

    testWidgets("Long-pressing doesn't touch a sideways drag.", (tester) async {
      await pumpView(tester, createView(dragTriggers: both));
      await select(tester, {0});
      final first = await swipe(tester, from: 1, to: 2);
      final second = await longPressItem(tester, 9);
      await moveToItem(tester, second, 10);
      expect(controller.selectedIndexes, {0, 1, 2});
      await release(tester, second);
      await moveToItem(tester, first, 3);
      await release(tester, first);
      expect(controller.selectedIndexes, {0, 1, 2, 3});
    });

    testWidgets("Tapping doesn't touch a sideways drag.", (tester) async {
      await pumpView(tester, createView(dragTriggers: both));
      await select(tester, {0});
      final first = await swipe(tester, from: 1, to: 2);
      await tester.tap(_item(9), warnIfMissed: false);
      await tester.pump();
      await moveToItem(tester, first, 3);
      await release(tester, first);
      expect(controller.selectedIndexes, {0, 1, 2, 3});
    });

    testWidgets("Waits until the finger of an ended drag is lifted.",
        (tester) async {
      await pumpView(tester, createView(dragTriggers: both));
      final first = await longPressItem(tester, 0);
      await select(tester, {8});
      final second = await swipe(tester, from: 5, to: 6);
      await moveToItem(tester, first, 2);
      expect(controller.selectedIndexes, {8});
      await release(tester, second);
      await release(tester, first);
      await release(tester, await swipe(tester, from: 5, to: 6));
      expect(controller.selectedIndexes, {5, 6, 8});
    });
  });

  group("Other gestures.", () {
    testWidgets("Long presses are the app's without `longPress`.",
        (tester) async {
      final order = [0, 1, 2, 3];
      await pumpView(
        tester,
        createView(
          child: CustomScrollView(
            slivers: [
              SliverReorderableList(
                itemCount: order.length,
                itemExtent: 100,
                onReorderItem: (from, to) =>
                    order.insert(to, order.removeAt(from)),
                itemBuilder: (_, i) => ReorderableDelayedDragStartListener(
                  key: ValueKey("listener $i"),
                  index: i,
                  child: _createItem(i),
                ),
              ),
            ],
          ),
        ),
      );
      await select(tester, {3});
      final gesture = await longPressItem(tester, 0);
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 60));
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(order, [1, 0, 2, 3]);
      expect(controller.selectedIndexes, {3});

      final swipeGesture = await tester.startGesture(
        tester.getCenter(_item(0)),
      );
      await swipeGesture.moveBy(const Offset(40, 0));
      await release(tester, swipeGesture);
      expect(controller.selectedIndexes, {0, 3});
    });

    testWidgets("Screen readers get no scroll action.", (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpView(tester, createView());
      await select(tester, {0});

      final actions = <SemanticsAction>{};
      void visit(SemanticsNode node) {
        actions.addAll(
          SemanticsAction.values.where(node.getSemanticsData().hasAction),
        );
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(tester.getSemantics(find.byType(MaterialApp)));
      expect(actions, contains(SemanticsAction.tap));
      expect(
        actions.intersection({
          SemanticsAction.scrollLeft,
          SemanticsAction.scrollRight,
          SemanticsAction.scrollUp,
          SemanticsAction.scrollDown,
        }),
        isEmpty,
      );
      semantics.dispose();
    });

    testWidgets("A sideways scroll on a trackpad selects nothing.",
        (tester) async {
      await pumpView(tester, createView());
      await select(tester, {0});
      final gesture = await tester.createGesture(
        kind: PointerDeviceKind.trackpad,
      );
      final start = tester.getCenter(_item(1));
      await gesture.panZoomStart(start);
      await gesture.panZoomUpdate(start, pan: const Offset(50, 0));
      await gesture.panZoomUpdate(start, pan: const Offset(300, 0));
      await gesture.panZoomEnd();
      await tester.pump();
      expect(controller.selectedIndexes, {0});
    });

    testWidgets("A mouse selects with its main button, but not with a click.",
        (tester) async {
      await pumpView(tester, createView());
      await select(tester, {0, 1});
      // A click in which the mouse slips a little is still a click.
      var gesture = await tester.startGesture(
        tester.getCenter(_item(1)),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(const Offset(5, 0));
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0});

      gesture = await tester.startGesture(
        tester.getCenter(_item(1)),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryButton,
      );
      await moveToItem(tester, gesture, 2);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0});

      gesture = await swipe(
        tester,
        from: 1,
        to: 2,
        kind: PointerDeviceKind.mouse,
      );
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0, 1, 2});
    });
  });

  group("Inside a PageView.", () {
    const nextPage = Center(child: Text("Next page"));

    testWidgets("A swipe over items never turns the page.", (tester) async {
      await pumpView(tester, PageView(children: [createView(), nextPage]));
      await release(tester, await swipe(tester, from: 7, to: 4));
      await tester.pumpAndSettle();
      expect(find.text("Next page"), findsNothing);
      expect(controller.selectedIndexes, {4, 5, 6, 7});
    });

    testWidgets("With onlyWhenSelecting, it does while not selecting.",
        (tester) async {
      await pumpView(
        tester,
        PageView(
          children: [
            createView(
              dragTriggers: const [_crossAxisWhenSelecting],
              child: _createGrid(itemCount: 40),
            ),
            nextPage,
          ],
        ),
      );
      await select(tester, {0});
      await release(tester, await swipe(tester, from: 7, to: 4));
      await tester.pumpAndSettle();
      expect(find.text("Next page"), findsNothing);
      expect(controller.selectedIndexes, {0, 4, 5, 6, 7});

      controller.clear();
      await tester.pump();
      await tester.drag(_item(7), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text("Next page"), findsOneWidget);
      expect(controller.selectedIndexes, isEmpty);
    });

    testWidgets("Starts as soon as the page would, on a device that says when.",
        (tester) async {
      // Shorter than the default of Flutter, as many Android devices have it.
      tester.view.gestureSettings = GestureSettings(
        physicalTouchSlop: 8 * tester.view.devicePixelRatio,
      );
      addTearDown(tester.view.reset);
      await pumpView(tester, PageView(children: [createView(), nextPage]));
      await select(tester, {0});
      final gesture = await tester.startGesture(tester.getCenter(_item(7)));
      // Little by little: a long move is enough for both.
      for (var i = 0; i < 120; i++) {
        await gesture.moveBy(const Offset(-5, 0));
      }
      await release(tester, gesture);
      await tester.pumpAndSettle();
      expect(controller.selectedIndexes, {0, 4, 5, 6, 7});
      expect(find.text("Next page"), findsNothing);
    });

    testWidgets("Works the same in a TabBarView.", (tester) async {
      await pumpView(
        tester,
        DefaultTabController(
          length: 2,
          child: TabBarView(
            children: [
              createView(dragTriggers: const [_crossAxisWhenSelecting]),
              nextPage,
            ],
          ),
        ),
      );
      await select(tester, {0});
      await release(tester, await swipe(tester, from: 3, to: 1));
      await tester.pumpAndSettle();
      expect(controller.selectedIndexes, {0, 1, 2, 3});

      controller.clear();
      await tester.pump();
      await tester.drag(_item(3), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text("Next page"), findsOneWidget);
    });

    testWidgets("A swipe where there's no item turns the page.",
        (tester) async {
      await pumpView(tester, PageView(children: [createView(), nextPage]));
      await select(tester, {0});
      // Below the items. It passes over one of them, too.
      final gesture = await tester.startGesture(const Offset(700, 350));
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.moveTo(const Offset(100, 250));
      await release(tester, gesture);
      await tester.pumpAndSettle();
      expect(find.text("Next page"), findsOneWidget);
      expect(controller.selectedIndexes, {0});
    });

    testWidgets("Selects even if the view is shown larger.", (tester) async {
      await pumpView(
        tester,
        PageView(
          children: [Transform.scale(scale: 2, child: createView()), nextPage],
        ),
      );
      await select(tester, {0});
      // In the view, that's half as much.
      final gesture = await tester.startGesture(tester.getCenter(_item(10)));
      await gesture.moveBy(const Offset(-30, 0));
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0, 10});
    });

    testWidgets("With the PageView in the view, a swipe turns the page.",
        (tester) async {
      await pumpView(
        tester,
        createView(child: PageView(children: [_createGrid(), nextPage])),
      );
      await select(tester, {0});
      await tester.drag(_item(3), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text("Next page"), findsOneWidget);
      expect(controller.selectedIndexes, {0});
    });

    testWidgets("With the PageView in the view, but not swipeable, it selects.",
        (tester) async {
      await pumpView(
        tester,
        createView(
          child: PageView(
            physics: const NeverScrollableScrollPhysics(),
            children: [_createGrid(), nextPage],
          ),
        ),
      );
      await select(tester, {0});
      await release(tester, await swipe(tester, from: 3, to: 2));
      expect(controller.selectedIndexes, {0, 2, 3});
    });
  });

  group("Other swipes around the view.", () {
    for (final trigger in [_crossAxis, _crossAxisWhenSelecting]) {
      final isAlways = trigger == _crossAxis;
      final name = isAlways ? "crossAxis" : "crossAxis while selecting";

      testWidgets("`$name` and a Dismissible.", (tester) async {
        var dismissals = 0;
        await pumpView(
          tester,
          Dismissible(
            key: const ValueKey("dismissible"),
            confirmDismiss: (_) async {
              dismissals++;
              return false;
            },
            child: createView(dragTriggers: [trigger]),
          ),
        );
        await tester.drag(_item(0), const Offset(600, 0));
        await tester.pumpAndSettle();
        expect(dismissals, isAlways ? 0 : 1);
        expect(controller.selectedIndexes, isAlways ? {0, 1, 2, 3} : isEmpty);

        await select(tester, {5});
        await tester.drag(_item(0), const Offset(600, 0));
        await tester.pumpAndSettle();
        expect(dismissals, isAlways ? 0 : 1);
        expect(controller.selectedIndexes, {0, 1, 2, 3, 5});
      });

      testWidgets("`$name` leaves the back swipe of iOS to the page.",
          (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: TargetPlatform.iOS),
            home: const Text("First page"),
          ),
        );
        tester.state<NavigatorState>(find.byType(Navigator)).push(
              MaterialPageRoute<void>(
                builder: (_) => createView(dragTriggers: [trigger]),
              ),
            );
        await tester.pumpAndSettle();
        expect(find.text("First page"), findsNothing);

        final gesture = await tester.startGesture(const Offset(5, 50));
        for (var i = 0; i < 10; i++) {
          await gesture.moveBy(const Offset(50, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.text("First page"), findsOneWidget);
        expect(controller.selectedIndexes, isEmpty);
      });
    }
  });

  group("What's inside the view.", () {
    testWidgets("A Dismissible around an item goes first.", (tester) async {
      var dismissed = false;
      await pumpView(
        tester,
        createView(
          child: ListView(
            itemExtent: 100,
            children: [
              Dismissible(
                key: const ValueKey("dismissible"),
                confirmDismiss: (_) async {
                  dismissed = true;
                  return false;
                },
                child: _createItem(0),
              ),
              _createItem(1),
            ],
          ),
        ),
      );
      await select(tester, {1});
      await tester.drag(_item(0), const Offset(600, 0));
      await tester.pumpAndSettle();
      expect(dismissed, isTrue);
      expect(controller.selectedIndexes, {1});
    });

    testWidgets("A slider next to an item still slides.", (tester) async {
      var value = 0.0;
      await pumpView(
        tester,
        createView(
          child: ListView(
            itemExtent: 100,
            children: [
              Row(
                children: [
                  Expanded(child: _createItem(0)),
                  Expanded(
                    child: Material(
                      child: Slider(value: value, onChanged: (v) => value = v),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      controller.enterSelectionMode();
      await tester.pump();
      await tester.drag(find.byType(Slider), const Offset(150, 0));
      await tester.pump();
      expect(value, greaterThan(0));
      expect(controller.selectedIndexes, isEmpty);
    });

    testWidgets("A list inside an item gets no swipes while selecting.",
        (tester) async {
      final inner = find.descendant(
        of: _item(0),
        matching: find.byType(Scrollable),
      );
      await pumpView(
        tester,
        createView(
          child: ListView(
            itemExtent: 100,
            children: [
              _createItem(
                0,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  itemExtent: 300,
                  children: [for (var i = 0; i < 9; i++) Text("Photo $i")],
                ),
              ),
            ],
          ),
        ),
      );
      await tester.drag(_item(0), const Offset(-200, 0));
      await tester.pumpAndSettle();
      final pixels = findScrollPosition(tester, inner).pixels;
      expect(pixels, greaterThan(0));

      // As with any other touch, it's the item that gets it.
      controller.enterSelectionMode();
      await tester.pump();
      await tester.drag(_item(0), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(findScrollPosition(tester, inner).pixels, pixels);
      expect(controller.selectedIndexes, {0});
    });

    testWidgets("With rows of items that scroll sideways, both ways scroll.",
        (tester) async {
      await pumpView(
        tester,
        createView(
          child: ListView.builder(
            itemExtent: 200,
            itemCount: 20,
            itemBuilder: (_, row) => ListView.builder(
              scrollDirection: Axis.horizontal,
              itemExtent: 200,
              itemCount: 10,
              itemBuilder: (_, i) => _createItem(row * 10 + i),
            ),
          ),
        ),
      );
      await select(tester, {0});
      final list = find.byType(Scrollable).first;
      final row = find.descendant(of: list, matching: find.byType(Scrollable));

      await tester.drag(_item(1), const Offset(-100, 0));
      await tester.pumpAndSettle();
      expect(findScrollPosition(tester, row.first).pixels, greaterThan(0));
      await tester.drag(_item(1), const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(findScrollPosition(tester, list).pixels, greaterThan(0));
      expect(controller.selectedIndexes, {0});
    });

    testWidgets("If nothing scrolls, a sideways swipe selects.",
        (tester) async {
      await pumpView(
        tester,
        createView(
          child: Column(
            children: [
              for (var i = 0; i < 6; i++) Expanded(child: _createItem(i)),
            ],
          ),
        ),
      );
      await select(tester, {0});
      await release(tester, await swipe(tester, from: 1, to: 3));
      expect(controller.selectedIndexes, {0});

      final gesture = await tester.startGesture(tester.getCenter(_item(1)));
      await gesture.moveBy(const Offset(40, 0));
      await moveToItem(tester, gesture, 3);
      await release(tester, gesture);
      expect(controller.selectedIndexes, {0, 1, 2, 3});
    });
  });
}
