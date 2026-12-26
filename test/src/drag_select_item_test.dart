import 'package:drag_select_grid_view/drag_select_grid_view.dart';
import 'package:drag_select_grid_view/src/drag_select_controller.dart'
    show DragSelectControllerGestures;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late DragSelectController controller;

  setUp(() => controller = DragSelectController());

  Widget createView({required Widget child}) => MaterialApp(
        home: DragSelectView(controller: controller, child: child),
      );

  Widget createItem(int index, {Key? key}) => DragSelectItem(
        key: key,
        index: index,
        builder: (_, isSelected) =>
            SizedBox(height: 100, child: Text("$index: $isSelected")),
      );

  group("Rebuilding.", () {
    late List<int> builds;

    setUp(() => builds = []);

    Widget createCountingView() => createView(
          child: ListView(
            children: [
              for (var i = 0; i < 5; i++)
                DragSelectItem(
                  index: i,
                  builder: (_, isSelected) {
                    builds.add(i);
                    return SizedBox(height: 50, child: Text("$i: $isSelected"));
                  },
                ),
            ],
          ),
        );

    testWidgets("Only the items whose selection changed are built again.",
        (tester) async {
      await tester.pumpWidget(createCountingView());
      expect(builds, [0, 1, 2, 3, 4]);

      builds.clear();
      controller.selectedIndexes = {1, 2};
      await tester.pump();
      expect(builds, unorderedEquals([1, 2]));
      expect(find.text("1: true"), findsOneWidget);

      builds.clear();
      controller.selectedIndexes = {2, 3};
      await tester.pump();
      expect(builds, unorderedEquals([1, 3]));

      builds.clear();
      controller.clear();
      await tester.pump();
      expect(builds, unorderedEquals([2, 3]));
      expect(find.text("2: false"), findsOneWidget);
    });

    testWidgets("Entering the selection mode builds no item again.",
        (tester) async {
      await tester.pumpWidget(createCountingView());
      builds.clear();
      controller.enterSelectionMode();
      await tester.pump();
      expect(builds, isEmpty);
    });

    testWidgets("An item doesn't rebuild for an index it had before.",
        (tester) async {
      Widget create(int firstIndex) => createView(
            child: Column(
              children: [
                for (var i = 0; i < 2; i++)
                  DragSelectItem(
                    index: firstIndex + i,
                    builder: (_, isSelected) {
                      builds.add(firstIndex + i);
                      return Text("${firstIndex + i}: $isSelected");
                    },
                  ),
              ],
            ),
          );
      for (final firstIndex in [0, 10, 20]) {
        await tester.pumpWidget(create(firstIndex));
      }

      builds.clear();
      controller.selectedIndexes = {0, 1, 10, 11};
      await tester.pump();
      expect(builds, isEmpty);

      controller.selectedIndexes = {21};
      await tester.pump();
      expect(builds, [21]);
      expect(find.text("21: true"), findsOneWidget);
    });

    testWidgets("A drag builds only the items it reaches.", (tester) async {
      await tester.pumpWidget(createCountingView());
      builds.clear();

      final gesture =
          await tester.startGesture(tester.getCenter(find.text("1: false")));
      await tester.pump(const Duration(seconds: 1));
      expect(builds, [1]);

      builds.clear();
      await gesture.moveTo(tester.getCenter(find.text("2: false")));
      await tester.pump();
      expect(builds, [2]);

      builds.clear();
      await gesture.up();
      await tester.pump();
      expect(builds, isEmpty);
    });
  });

  testWidgets("An item keeps its state when it's selected.", (tester) async {
    await tester.pumpWidget(
      createView(
        child: DragSelectItem(
          index: 0,
          builder: (_, isSelected) => const Material(child: TextField()),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), "Hello");
    controller.selectedIndexes = {0};
    await tester.pump();
    expect(find.text("Hello"), findsOneWidget);
  });

  testWidgets("An item can be reordered, also while selecting.",
      (tester) async {
    controller.selectedIndexes = {1};
    final names = ["a", "b", "c", "d"];

    await tester.pumpWidget(
      MaterialApp(
        home: DragSelectView(
          controller: controller,
          dragTriggers: const [],
          child: StatefulBuilder(
            builder: (_, setState) => ReorderableListView(
              buildDefaultDragHandles: false,
              onReorderItem: (from, to) =>
                  setState(() => names.insert(to, names.removeAt(from))),
              children: [
                for (final (i, name) in names.indexed)
                  ReorderableDelayedDragStartListener(
                    key: ValueKey(name),
                    index: i,
                    child: DragSelectItem(
                      index: i,
                      builder: (_, isSelected) => SizedBox(
                        height: 100,
                        child: Text("$name: $isSelected"),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    // The lifted item looks as in the list, whether or not it's selected.
    final gesture =
        await tester.startGesture(tester.getCenter(find.text("b: true")));
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 4; i++) {
      await gesture.moveBy(const Offset(0, 30));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
    expect(find.text("b: true"), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(names, ["a", "c", "b", "d"]);
    expect(controller.selectedIndexes, {1});

    // The items can still be tapped, by their new indexes.
    await tester.tap(find.text("b: false"), warnIfMissed: false);
    await tester.pump();
    expect(controller.selectedIndexes, {1, 2});
  });

  testWidgets(
      "The copy Flutter shows of a lifted item isn't one of the view's.",
      (tester) async {
    controller.selectedIndexes = {0};
    final itemKey = GlobalKey();
    Widget create({CapturedThemes? themes}) => createView(
          child: Column(
            children: [
              SizedBox(key: itemKey, child: createItem(0)),
              if (themes != null) themes.wrap(createItem(9)),
              if (themes != null) themes.wrap(createItem(0)),
            ],
          ),
        );
    await tester.pumpWidget(create());
    final themes =
        InheritedTheme.capture(from: itemKey.currentContext!, to: null);
    await tester.pumpWidget(create(themes: themes));

    // It looks the same, and isn't a second item with the same index.
    expect(tester.takeException(), isNull);
    expect(find.text("0: true"), findsNWidgets(2));

    // It can't be tapped or dragged, and isn't the end of the items.
    await tester.tap(find.text("9: false"));
    await tester.longPress(find.text("9: false"));
    expect(controller.selectedIndexes, {0});
    final gesture =
        await tester.startGesture(tester.getCenter(find.text("0: true").first));
    await tester.pump(const Duration(seconds: 1));
    await gesture.moveTo(tester.getCenter(find.text("9: false")));
    await gesture.up();
    await tester.pump();
    expect(controller.selectedIndexes, {0});
  });

  group("Mistakes.", () {
    testWidgets("An item outside a view fails.", (tester) async {
      await tester.pumpWidget(MaterialApp(home: createItem(0)));
      expect(
        tester.takeException(),
        isAssertionError.having(
          (e) => e.message,
          "message",
          contains("must be inside a DragSelectView"),
        ),
      );
    });

    group("In the feedback of a Draggable.", () {
      Future<TestGesture> startDrag(
        WidgetTester tester, {
        required Widget feedback,
      }) async {
        await tester.pumpWidget(
          createView(
            child: ListView(
              children: [
                Draggable(data: 0, feedback: feedback, child: createItem(0)),
              ],
            ),
          ),
        );
        final gesture =
            await tester.startGesture(tester.getCenter(find.text("0: false")));
        await gesture.moveBy(const Offset(50, 0));
        await tester.pump();
        return gesture;
      }

      testWidgets("An item fails, and the error says what to use instead.",
          (tester) async {
        final gesture = await startDrag(tester, feedback: createItem(0));
        expect(
          tester.takeException(),
          isAssertionError.having(
            (e) => e.message,
            "message",
            contains("the feedback of a Draggable, use there what its builder "
                "returns, without the DragSelectItem"),
          ),
        );
        await gesture.up();
      });

      testWidgets("What the item's builder returns is fine.", (tester) async {
        final gesture =
            await startDrag(tester, feedback: const Text("feedback"));
        expect(tester.takeException(), isNull);
        expect(find.text("feedback"), findsOneWidget);
        expect(find.text("0: false"), findsOneWidget);
        await gesture.up();
      });
    });

    test("A negative index fails.", () {
      expect(
        () => createItem(-1),
        throwsA(
          isAssertionError.having(
            (e) => e.message,
            "message",
            contains("must not be negative"),
          ),
        ),
      );
    });

    group("Two items with the same index.", () {
      final isSameIndexError = isFlutterError.having(
        (e) => e.message,
        "message",
        contains("Two visible DragSelectItems have the index 1"),
      );

      testWidgets("Fails when both are visible.", (tester) async {
        await tester.pumpWidget(
          createView(
            child: ListView(children: [createItem(1), createItem(1)]),
          ),
        );
        expect(tester.takeException(), isSameIndexError);
      });

      testWidgets("Fails when a rebuild causes it.", (tester) async {
        Widget create(int second) => createView(
              child: ListView(children: [createItem(1), createItem(second)]),
            );
        await tester.pumpWidget(create(2));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(create(1));
        expect(tester.takeException(), isSameIndexError);
      });

      testWidgets("Fails on a page that starts hidden, for its transition.",
          (tester) async {
        final navigatorKey = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigatorKey,
            // A hero on both pages makes Flutter keep the new one offstage for
            // a frame.
            home: const Hero(tag: 0, child: SizedBox(height: 10)),
          ),
        );
        navigatorKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => DragSelectView(
              controller: controller,
              child: ListView(
                children: [
                  const Hero(tag: 0, child: SizedBox(height: 10)),
                  createItem(1),
                  createItem(1),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isSameIndexError);
        await tester.pumpAndSettle();
      });

      testWidgets("Is fine in different views.", (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Column(
              children: [
                for (var i = 0; i < 2; i++)
                  DragSelectView(controller: controller, child: createItem(1)),
              ],
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets("Is fine while items swap or reorder in one frame.",
          (tester) async {
        Widget create(Map<String, int> items) => createView(
              child: ListView(
                children: [
                  for (final MapEntry(key: name, value: index) in items.entries)
                    createItem(index, key: ValueKey(name)),
                ],
              ),
            );
        await tester.pumpWidget(create({"a": 0, "b": 1, "c": 2}));
        // They swap indexes in place,
        await tester.pumpWidget(create({"a": 1, "b": 0, "c": 2}));
        expect(tester.takeException(), isNull);
        // they move,
        await tester.pumpWidget(create({"c": 0, "a": 1, "b": 2}));
        expect(tester.takeException(), isNull);
        // and one is removed, so the ones after it take its index.
        await tester.pumpWidget(create({"a": 0, "b": 1}));
        expect(tester.takeException(), isNull);
      });

      testWidgets("Is fine when one is kept alive after scrolling away.",
          (tester) async {
        await tester.pumpWidget(
          createView(
            child: ListView.builder(
              itemCount: 100,
              itemBuilder: (_, i) => i == 0
                  ? _KeptAlive(child: createItem(1))
                  : createItem(i == 60 ? 1 : i + 100),
            ),
          ),
        );
        await tester.drag(find.byType(ListView), const Offset(0, -5800));
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text("1: false"), findsOneWidget);
        expect(find.text("1: false", skipOffstage: false), findsNWidgets(2));
      });

      testWidgets("Is fine when one is hidden, until it's shown.",
          (tester) async {
        Widget create({required bool isFirstOffstage}) => createView(
              child: Column(
                children: [
                  Offstage(offstage: isFirstOffstage, child: createItem(1)),
                  createItem(1),
                ],
              ),
            );
        await tester.pumpWidget(create(isFirstOffstage: true));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(create(isFirstOffstage: false));
        expect(tester.takeException(), isSameIndexError);
      });

      testWidgets("Is fine in an IndexedStack, whichever child is shown.",
          (tester) async {
        for (final index in [0, 1, 0]) {
          await tester.pumpWidget(
            createView(
              child: IndexedStack(
                index: index,
                children: [createItem(1), createItem(1)],
              ),
            ),
          );
          expect(tester.takeException(), isNull);
        }
      });
    });
  });

  group("Screen readers.", () {
    testWidgets("Can tap the item's own content when not selecting.",
        (tester) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        createView(
          child: DragSelectItem(
            index: 0,
            builder: (_, __) => GestureDetector(
              onTap: () => taps++,
              child: const Text("Open"),
            ),
          ),
        ),
      );
      tester.semantics.tap(find.semantics.byLabel("Open"));
      expect(taps, 1);
      semantics.dispose();
    });

    testWidgets("Can tap an item to select it while selecting.",
        (tester) async {
      final semantics = tester.ensureSemantics();
      controller.enterSelectionMode();
      await tester.pumpWidget(
        createView(child: ListView(children: [createItem(0), createItem(1)])),
      );
      expect(
        tester.getSemantics(find.text("1: false")),
        isSemantics(label: "1: false", hasTapAction: true),
      );
      tester.semantics.tap(find.semantics.byLabel("1: false"));
      expect(controller.selectedIndexes, {1});
      semantics.dispose();
    });

    group("Long press.", () {
      final longPressable = find.semantics.byAction(SemanticsAction.longPress);

      Widget createGrid({
        List<DragSelectTrigger> triggers = const [
          DragSelectTrigger.longPress(),
        ],
        DragSelectDrag behavior = const DragSelectDrag.select(),
        DragSelectTap tapBehavior = const DragSelectTap.toggleWhenSelecting(),
        bool Function(int index)? canSelect,
        Widget Function(int index)? itemBuilder,
      }) =>
          MaterialApp(
            home: DragSelectView(
              controller: controller,
              dragTriggers: triggers,
              dragBehavior: behavior,
              tapBehavior: tapBehavior,
              canSelect: canSelect,
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                ),
                itemCount: 100,
                itemBuilder: (_, i) => itemBuilder?.call(i) ?? createItem(i),
              ),
            ),
          );

      testWidgets("Selects the item it's on, also after scrolling.",
          (tester) async {
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(createGrid());
        tester.semantics.longPress(find.semantics.byLabel("1: false"));
        await tester.pump();
        expect(controller.selectedIndexes, {1});
        expect(controller.hasActiveDrag, isFalse);

        // The next one adds to the selection.
        await tester.drag(find.byType(GridView), const Offset(0, -1000));
        await tester.pumpAndSettle();
        tester.semantics.longPress(find.semantics.byLabel("29: false"));
        expect(controller.selectedIndexes, {1, 29});
        semantics.dispose();
      });

      testWidgets("Is on the items only, in one element with their label.",
          (tester) async {
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(createGrid());
        List<String> labels() =>
            [for (final node in longPressable.evaluate()) node.label];
        final visible = [
          for (var i = 0; i < 12; i++) "$i: false",
        ];
        expect(labels(), containsAll(visible));
        expect(labels(), everyElement(endsWith(": false")));

        controller.enterSelectionMode();
        await tester.pump();
        expect(labels(), everyElement(endsWith(": false")));
        expect(
          tester.getSemantics(find.text("1: false")),
          isSemantics(
            label: "1: false",
            hasTapAction: true,
            hasLongPressAction: true,
          ),
        );
        semantics.dispose();
      });

      testWidgets("Is only there while a long press can start a drag.",
          (tester) async {
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(
          createGrid(triggers: const [DragSelectTrigger.crossAxis()]),
        );
        expect(longPressable, findsNothing);

        await tester.pumpWidget(
          createGrid(
            triggers: const [
              DragSelectTrigger.longPress(onlyWhenSelecting: true),
            ],
            // Taps select at any time, so only the long press changes.
            tapBehavior: const DragSelectTap.toggle(),
          ),
        );
        expect(longPressable, findsNothing);

        controller.enterSelectionMode();
        await tester.pump();
        tester.semantics.longPress(find.semantics.byLabel("1: false"));
        await tester.pump();
        expect(controller.selectedIndexes, {1});

        controller.clear();
        await tester.pump();
        expect(longPressable, findsNothing);
        semantics.dispose();
      });

      testWidgets("Does nothing right after the selection was cleared.",
          (tester) async {
        final semantics = tester.ensureSemantics();
        controller.enterSelectionMode();
        await tester.pumpWidget(
          createGrid(
            triggers: const [
              DragSelectTrigger.longPress(onlyWhenSelecting: true),
            ],
          ),
        );
        controller.clear();
        tester.semantics.longPress(find.semantics.byLabel("1: false"));
        expect(controller.selectedIndexes, isEmpty);
        semantics.dispose();
      });

      testWidgets("Selects only what canSelect allows.", (tester) async {
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(createGrid(canSelect: (index) => index != 1));
        tester.semantics.longPress(find.semantics.byLabel("1: false"));
        expect(controller.selectedIndexes, isEmpty);
        tester.semantics.longPress(find.semantics.byLabel("2: false"));
        expect(controller.selectedIndexes, {2});
        semantics.dispose();
      });

      testWidgets("Unselects a selected item with selectOrUnselect().",
          (tester) async {
        final semantics = tester.ensureSemantics();
        controller.selectedIndexes = {1, 2};
        await tester.pumpWidget(
          createGrid(behavior: const DragSelectDrag.selectOrUnselect()),
        );
        tester.semantics.longPress(find.semantics.byLabel("1: true"));
        expect(controller.selectedIndexes, {2});
        semantics.dispose();
      });

      testWidgets("Is left to a handler inside the item, until selecting.",
          (tester) async {
        final semantics = tester.ensureSemantics();
        var longPresses = 0;
        await tester.pumpWidget(
          createGrid(
            itemBuilder: (i) => DragSelectItem(
              index: i,
              builder: (_, __) => GestureDetector(
                onLongPress: () => longPresses++,
                child: SizedBox.expand(child: Text("Item $i")),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        // It's still one element: nothing else at the item has the action.
        expect(
          [for (final node in longPressable.evaluate()) node.label],
          everyElement(startsWith("Item ")),
        );
        tester.semantics.longPress(find.semantics.byLabel("Item 1"));
        await tester.longPress(find.text("Item 1"));
        expect(longPresses, 2);
        expect(controller.selectedIndexes, isEmpty);

        // As by touch, the item's content gets nothing while selecting.
        controller.enterSelectionMode();
        await tester.pumpAndSettle();
        tester.semantics.longPress(find.semantics.byLabel("Item 1"));
        expect(longPresses, 2);
        expect(controller.selectedIndexes, {1});
        semantics.dispose();
      });

      testWidgets("Is left to a card inside the item, which has a margin.",
          (tester) async {
        final semantics = tester.ensureSemantics();
        var longPresses = 0;
        await tester.pumpWidget(
          createGrid(
            itemBuilder: (i) => DragSelectItem(
              index: i,
              builder: (_, __) => Card(
                margin: const EdgeInsets.all(20),
                child: InkWell(
                  onLongPress: () => longPresses++,
                  child: Text("Item $i"),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          [for (final node in longPressable.evaluate()) node.label],
          everyElement(startsWith("Item ")),
        );
        tester.semantics.longPress(find.semantics.byLabel("Item 1"));
        expect(longPresses, 1);
        expect(controller.selectedIndexes, isEmpty);
        semantics.dispose();
      });

      testWidgets("Follows a handler inside the item that comes and goes.",
          (tester) async {
        final semantics = tester.ensureSemantics();
        final isHandled = ValueNotifier(false);
        addTearDown(isHandled.dispose);
        await tester.pumpWidget(
          createView(
            child: DragSelectItem(
              index: 0,
              builder: (_, __) => ValueListenableBuilder(
                valueListenable: isHandled,
                builder: (_, value, __) => GestureDetector(
                  onLongPress: value ? () {} : null,
                  child: const Text("Item"),
                ),
              ),
            ),
          ),
        );
        for (final value in [false, true, false]) {
          isHandled.value = value;
          controller.clear();
          await tester.pumpAndSettle();
          expect(longPressable, findsOne);
          tester.semantics.longPress(find.semantics.byLabel("Item"));
          expect(controller.selectedIndexes, value ? isEmpty : {0});
        }
        semantics.dispose();
      });

      testWidgets("Is there next to a small button with its own long press.",
          (tester) async {
        final semantics = tester.ensureSemantics();
        var longPresses = 0;
        await tester.pumpWidget(
          createGrid(
            itemBuilder: (i) => DragSelectItem(
              index: i,
              builder: (_, __) => Stack(
                children: [
                  Text("Item $i"),
                  Positioned(
                    bottom: 0,
                    width: 50,
                    height: 50,
                    child: GestureDetector(
                      onLongPress: () => longPresses++,
                      child: Text("Button $i"),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        tester.semantics.longPress(find.semantics.byLabel("Button 1"));
        expect(longPresses, 1);
        expect(controller.selectedIndexes, isEmpty);
        tester.semantics.longPress(find.semantics.byLabel("Item 1"));
        expect(longPresses, 1);
        expect(controller.selectedIndexes, {1});

        // Once selecting, the button is ignored, as by touch.
        await tester.pump();
        expect(tester.takeException(), isNull);
        tester.semantics.longPress(find.semantics.byLabel("Item 2\nButton 2"));
        expect(longPresses, 1);
        expect(controller.selectedIndexes, {1, 2});
        semantics.dispose();
      });

      testWidgets("Is left to a handler added around the item later.",
          (tester) async {
        final semantics = tester.ensureSemantics();
        final isHandled = ValueNotifier(false);
        addTearDown(isHandled.dispose);
        await tester.pumpWidget(
          createView(
            child: ValueListenableBuilder(
              valueListenable: isHandled,
              builder: (_, value, child) => GestureDetector(
                onLongPress: value ? () {} : null,
                child: child,
              ),
              child: createItem(0),
            ),
          ),
        );
        isHandled.value = true;
        await tester.pump();
        tester.semantics.longPress(find.semantics.byLabel("0: false"));
        expect(controller.selectedIndexes, isEmpty);
        semantics.dispose();
      });

      testWidgets("Is left to a handler around the item, also while selecting.",
          (tester) async {
        final semantics = tester.ensureSemantics();
        var longPresses = 0;
        await tester.pumpWidget(
          createGrid(
            itemBuilder: (i) => GestureDetector(
              onLongPress: () => longPresses++,
              child: createItem(i),
            ),
          ),
        );
        for (var i = 0; i < 2; i++) {
          longPresses = 0;
          tester.semantics.longPress(find.semantics.byLabel("1: false"));
          await tester.longPress(
            find.text("1: false"),
            warnIfMissed: false,
          );
          expect(longPresses, 2);
          expect(controller.selectedIndexes, isEmpty);
          controller.enterSelectionMode();
          await tester.pump();
        }
        semantics.dispose();
      });

      testWidgets("Isn't left to a handler around the view.", (tester) async {
        final semantics = tester.ensureSemantics();
        var longPresses = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: GestureDetector(
              onLongPress: () => longPresses++,
              child: DragSelectView(
                controller: controller,
                child: ListView(children: [createItem(0), createItem(1)]),
              ),
            ),
          ),
        );
        tester.semantics.longPress(find.semantics.byLabel("1: false"));
        expect(controller.selectedIndexes, {1});
        expect(longPresses, 0);
        semantics.dispose();
      });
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
