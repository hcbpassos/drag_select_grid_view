import 'package:drag_select_grid_view/src/next/drag_select_controller.dart';
import 'package:drag_select_grid_view/src/next/drag_select_item.dart';
import 'package:drag_select_grid_view/src/next/drag_select_view.dart';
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
