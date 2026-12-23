import 'package:drag_select_grid_view/src/next/drag_select_controller.dart';
import 'package:drag_select_grid_view/src/next/drag_select_item.dart';
import 'package:drag_select_grid_view/src/next/drag_select_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The items of the view with this [name] are found by this key.
Finder _item(int index, {String name = ''}) =>
    find.byKey(ValueKey('$name$index'));

/// A page that builds again when [value] changes.
class _Page<T> extends StatelessWidget {
  const _Page(this.value, this.builder);

  final ValueNotifier<T> value;
  final Widget Function(T value) builder;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: value,
        builder: (_, value, __) => builder(value),
      );
}

/// Calls [onInit] when it's first built, and [onBuild] every time.
class _Callbacks extends StatefulWidget {
  const _Callbacks({this.onInit, this.onBuild, required this.child});

  final VoidCallback? onInit;
  final VoidCallback? onBuild;
  final Widget child;

  @override
  State<_Callbacks> createState() => _CallbacksState();
}

class _CallbacksState extends State<_Callbacks> {
  @override
  void initState() {
    super.initState();
    widget.onInit?.call();
  }

  @override
  Widget build(BuildContext context) {
    widget.onBuild?.call();
    return widget.child;
  }
}

void main() {
  late DragSelectController controller;
  late int notifications;

  void createController([Set<int> selectedIndexes = const {}]) {
    controller = DragSelectController(selectedIndexes: selectedIndexes);
    notifications = 0;
    controller.addListener(() => notifications++);
  }

  setUp(createController);

  /// A view with 8 items, found with [_item].
  Widget createView({
    Key? key,
    String name = '',
    DragSelectController? otherController,
    bool impliesAppBarDismissal = true,
  }) =>
      DragSelectView(
        key: key,
        controller: otherController ?? controller,
        impliesAppBarDismissal: impliesAppBarDismissal,
        child: GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisExtent: 100,
          ),
          itemCount: 8,
          itemBuilder: (_, i) => DragSelectItem(
            key: ValueKey('$name$i'),
            index: i,
            builder: (_, __) => const SizedBox.expand(),
          ),
        ),
      );

  NavigatorState navigator(WidgetTester tester) =>
      tester.state(find.byType(Navigator).first);

  /// Opens [page] on top of the current one.
  Future<ModalRoute<void>> pushPage(WidgetTester tester, Widget page) async {
    final route = MaterialPageRoute<void>(builder: (_) => page);
    navigator(tester).push(route);
    await tester.pumpAndSettle();
    return route;
  }

  /// Opens [page] on top of a first page that shows "home".
  Future<ModalRoute<void>> openPage(WidgetTester tester, Widget page) async {
    await tester.pumpWidget(const MaterialApp(home: Text('home')));
    return pushPage(tester, page);
  }

  /// Like [openPage], in an app that uses `Navigator.onPopPage`, as some
  /// routing packages do.
  Future<void> openPageWithOnPopPage(WidgetTester tester, Widget page) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        home: NavigatorPopHandler(
          onPopWithResult: (_) => navigatorKey.currentState!.maybePop(),
          child: Navigator(
            key: navigatorKey,
            pages: [
              const MaterialPage<void>(child: Text('home')),
              MaterialPage<void>(child: page),
            ],
            // ignore: deprecated_member_use
            onPopPage: (route, result) => route.didPop(result),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pressBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  /// Presses back once, which must clear the selection and stay on the page.
  Future<void> expectBackClears(WidgetTester tester) async {
    expect(controller.isSelecting, isTrue);
    await pressBack(tester);
    expect(controller.isSelecting, isFalse);
    expect(controller.selectedIndexes, isEmpty);
    expect(find.text('home'), findsNothing);
  }

  /// Presses back once, which must go to the first page.
  Future<void> expectBackLeaves(WidgetTester tester) async {
    expect(find.text('home'), findsNothing);
    await pressBack(tester);
    expect(find.text('home'), findsOneWidget);
  }

  Future<void> tapItem(WidgetTester tester, int index) async {
    await tester.tap(_item(index));
    await tester.pump();
  }

  group("Pressing back.", () {
    testWidgets("Clears what a long press selected, then leaves the page.",
        (tester) async {
      await openPage(tester, createView());
      await tester.longPress(_item(1));
      await tester.pump();
      expect(controller.selectedIndexes, {1});

      await expectBackClears(tester);
      expect(notifications, 2);
      await expectBackLeaves(tester);
      expect(notifications, 2);
    });

    testWidgets("Leaves the page if nothing was ever selected.",
        (tester) async {
      await openPage(tester, createView());
      await expectBackLeaves(tester);
    });

    testWidgets("Leaves the selection mode with nothing selected.",
        (tester) async {
      await openPage(tester, createView());
      controller.enterSelectionMode();
      await tester.pump();

      await expectBackClears(tester);
      expect(notifications, 2);
      await expectBackLeaves(tester);
    });

    testWidgets("Clears the selection and leaves the mode at once.",
        (tester) async {
      await openPage(tester, createView());
      controller.enterSelectionMode();
      await tester.pump();
      await tapItem(tester, 2);
      await tapItem(tester, 3);
      expect(controller.selectedIndexes, {2, 3});

      await expectBackClears(tester);
      expect(notifications, 4);
      await expectBackLeaves(tester);
    });

    testWidgets("Works again for the next selection.", (tester) async {
      await openPage(tester, createView());
      for (var i = 0; i < 2; i++) {
        await tester.longPress(_item(1));
        await tester.pump();
        await expectBackClears(tester);
      }
      await expectBackLeaves(tester);
    });

    testWidgets("Works right after selecting, before the next frame.",
        (tester) async {
      await openPage(tester, createView());
      controller.selectedIndexes = {1};
      await expectBackClears(tester);
      await expectBackLeaves(tester);
    });

    testWidgets("Ends the drag of a finger that's still down.", (tester) async {
      await openPage(tester, createView());
      final gesture = await tester.startGesture(tester.getCenter(_item(0)));
      await tester.pump(const Duration(seconds: 1));
      await gesture.moveTo(tester.getCenter(_item(1)));
      await tester.pump();
      expect(controller.selectedIndexes, {0, 1});

      await expectBackClears(tester);
      await gesture.moveTo(tester.getCenter(_item(2)));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(controller.isSelecting, isFalse);

      await expectBackLeaves(tester);
    });
  });

  group("A listener that reacts to back.", () {
    testWidgets("Can select again, which the next back press clears.",
        (tester) async {
      createController({1});
      var selectsAgain = true;
      controller.addListener(() {
        if (controller.isSelecting || !selectsAgain) return;
        selectsAgain = false;
        controller.selectedIndexes = {2};
      });
      await openPage(tester, createView());
      await pressBack(tester);
      expect(controller.selectedIndexes, {2});

      await expectBackClears(tester);
      await expectBackLeaves(tester);
    });

    for (final usesOnPopPage in [false, true]) {
      testWidgets(
          "Can clear another controller of the page"
          "${usesOnPopPage ? ", with `Navigator.onPopPage`" : ""}.",
          (tester) async {
        createController({1});
        final otherController = DragSelectController(selectedIndexes: {2});
        controller.addListener(otherController.clear);
        otherController.addListener(controller.clear);
        final page = Column(
          children: [
            Expanded(child: createView(name: 'a')),
            Expanded(
              child: createView(name: 'b', otherController: otherController),
            ),
          ],
        );
        if (usesOnPopPage) {
          await openPageWithOnPopPage(tester, page);
        } else {
          await openPage(tester, page);
        }

        await expectBackClears(tester);
        expect(otherController.isSelecting, isFalse);
        await expectBackLeaves(tester);
      });
    }
  });

  group("Leaving the selection by hand.", () {
    testWidgets("Unselecting the last item leaves nothing to go back from.",
        (tester) async {
      createController({1});
      final route = await openPage(tester, createView());
      expect(route.willHandlePopInternally, isTrue);
      await tapItem(tester, 1);

      expect(controller.isSelecting, isFalse);
      expect(notifications, 1);
      await expectBackLeaves(tester);
      expect(notifications, 1);
    });

    testWidgets("Unselecting the last item stays in the selection mode.",
        (tester) async {
      await openPage(tester, createView());
      controller.enterSelectionMode();
      await tester.pump();
      await tapItem(tester, 1);
      await tapItem(tester, 1);
      expect(controller.selectedIndexes, isEmpty);

      await expectBackClears(tester);
      await expectBackLeaves(tester);
    });

    testWidgets("`clear` leaves nothing to go back from, and notifies once.",
        (tester) async {
      createController({1});
      final route = await openPage(tester, createView());
      controller.clear();

      expect(route.willHandlePopInternally, isFalse);
      expect(notifications, 1);
      await tester.pump();
      await expectBackLeaves(tester);
      expect(notifications, 1);
    });

    testWidgets("A listener can leave the page once nothing is selected.",
        (tester) async {
      createController({1});
      controller.addListener(() {
        if (!controller.isSelecting) navigator(tester).pop();
      });
      await openPage(tester, createView());
      controller.clear();
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });
  });

  group("A selection that's already there when the view is built.", () {
    testWidgets("Is cleared by back.", (tester) async {
      createController({1});
      await openPage(tester, createView());
      await expectBackClears(tester);
      await expectBackLeaves(tester);
    });

    testWidgets("Is cleared by back if the page's initState set it.",
        (tester) async {
      await openPage(
        tester,
        _Callbacks(
          onInit: () => controller.selectedIndexes = {1},
          child: createView(),
        ),
      );
      await expectBackClears(tester);
      await expectBackLeaves(tester);
    });

    testWidgets("Shows the app bar's back button on the first page.",
        (tester) async {
      createController({1});
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(appBar: AppBar(), body: createView())),
      );
      await tester.pump();
      expect(find.byType(BackButton), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(controller.isSelecting, isFalse);
      expect(find.byType(BackButton), findsNothing);
    });
  });

  testWidgets("The selection can change while the page is being built.",
      (tester) async {
    final selection = ValueNotifier(<int>{});
    final route = await openPage(
      tester,
      _Page(
        selection,
        (value) => _Callbacks(
          onBuild: () => controller.selectedIndexes = value,
          child: createView(),
        ),
      ),
    );

    selection.value = {1};
    await tester.pump();
    expect(route.willHandlePopInternally, isTrue);

    selection.value = {};
    await tester.pump();
    expect(route.willHandlePopInternally, isFalse);

    selection.value = {2};
    await tester.pump();
    await expectBackClears(tester);
    await expectBackLeaves(tester);
  });

  testWidgets("The app bar knows about a selection set while building.",
      (tester) async {
    final selection = ValueNotifier(<int>{});
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(),
          body: _Page(
            selection,
            (value) => _Callbacks(
              onBuild: () => controller.selectedIndexes = value,
              child: createView(),
            ),
          ),
        ),
      ),
    );
    selection.value = {1};
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);
    selection.value = {};
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsNothing);
  });

  group("Several views on a page.", () {
    testWidgets("With one controller, one back press clears.", (tester) async {
      await openPage(
        tester,
        Column(
          children: [
            Expanded(child: createView(name: 'a')),
            Expanded(child: createView(name: 'b')),
          ],
        ),
      );
      await tester.longPress(_item(1, name: 'b'));
      await tester.pump();

      await expectBackClears(tester);
      expect(notifications, 2);
      await expectBackLeaves(tester);
    });

    testWidgets("With one controller, the page has a single entry.",
        (tester) async {
      createController({1});
      await openPage(
        tester,
        Column(
          children: [
            Expanded(child: createView(name: 'a')),
            Expanded(child: createView(name: 'b')),
          ],
        ),
      );
      // With nothing in between that could remove a second entry.
      navigator(tester)
        ..pop()
        ..pop();
      await tester.pumpAndSettle();
      expect(controller.isSelecting, isFalse);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets("One back press still clears after the first one is removed.",
        (tester) async {
      createController({1});
      final showsFirst = ValueNotifier(true);
      await openPage(
        tester,
        _Page(
          showsFirst,
          (value) => Column(
            children: [
              if (value) Expanded(child: createView(key: const Key('a'))),
              Expanded(child: createView(key: const Key('b'), name: 'b')),
            ],
          ),
        ),
      );
      showsFirst.value = false;
      await tester.pump();
      expect(find.byType(DragSelectView), findsOneWidget);

      await expectBackClears(tester);
      await expectBackLeaves(tester);
    });

    testWidgets("With a controller each, back clears one at a time.",
        (tester) async {
      final otherController = DragSelectController();
      await openPage(
        tester,
        Column(
          children: [
            Expanded(child: createView(name: 'a')),
            Expanded(
              child: createView(name: 'b', otherController: otherController),
            ),
          ],
        ),
      );
      await tester.longPress(_item(1, name: 'a'));
      await tester.longPress(_item(2, name: 'b'));
      await tester.pump();

      await pressBack(tester);
      expect(otherController.isSelecting, isFalse);
      expect(controller.selectedIndexes, {1});
      await expectBackClears(tester);
      await expectBackLeaves(tester);
    });
  });

  group("Removing the last view while selecting.", () {
    testWidgets("Keeps the selection, and back leaves the page.",
        (tester) async {
      createController({1});
      final showsView = ValueNotifier(true);
      await openPage(
        tester,
        _Page(showsView, (value) => value ? createView() : const Text('empty')),
      );
      showsView.value = false;
      await tester.pumpAndSettle();
      expect(find.text('empty'), findsOneWidget);

      await expectBackLeaves(tester);
      expect(controller.selectedIndexes, {1});
      expect(notifications, 0);
    });

    testWidgets("Back clears again once there's another view.", (tester) async {
      createController({1});
      final showsView = ValueNotifier(true);
      await openPage(
        tester,
        _Page(showsView, (value) => value ? createView() : const Text('empty')),
      );
      showsView.value = false;
      await tester.pump();
      showsView.value = true;
      await tester.pump();

      await expectBackClears(tester);
      await expectBackLeaves(tester);
    });

    testWidgets("Replacing it by another view keeps one back press.",
        (tester) async {
      createController({1});
      final key = ValueNotifier(const Key('a'));
      await openPage(tester, _Page(key, (value) => createView(key: value)));
      key.value = const Key('b');
      await tester.pump();

      await expectBackClears(tester);
      await expectBackLeaves(tester);
    });
  });

  group("Two pages with one controller.", () {
    testWidgets("Back on the top one clears, and then leaves each page.",
        (tester) async {
      final below = await openPage(tester, createView(name: 'a'));
      final above = await pushPage(tester, createView(name: 'b'));
      await tester.longPress(_item(1, name: 'b'));
      await tester.pump();

      await expectBackClears(tester);
      expect(notifications, 2);
      expect(above.willHandlePopInternally, isFalse);
      expect(below.willHandlePopInternally, isFalse);

      await pressBack(tester);
      expect(above.isActive, isFalse);
      expect(below.isCurrent, isTrue);
      await expectBackLeaves(tester);
    });

    testWidgets("Back clears on the page below after the top one is removed.",
        (tester) async {
      createController({1});
      await openPage(tester, createView(name: 'a'));
      final above = await pushPage(tester, createView(name: 'b'));
      navigator(tester).removeRoute(above);
      await tester.pumpAndSettle();
      expect(controller.selectedIndexes, {1});

      await expectBackClears(tester);
      await expectBackLeaves(tester);
    });
  });

  group("The page going away while selecting.", () {
    testWidgets("Replacing it leaves nothing behind.", (tester) async {
      createController({1});
      await openPage(tester, createView());
      navigator(tester).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const Text('replacement')),
      );
      // While it's still on its way out, and after that.
      await tester.pump();
      controller.selectedIndexes = {2};
      await tester.pumpAndSettle();
      expect(find.byType(DragSelectView), findsNothing);
      controller.clear();
      await tester.pump();

      await expectBackLeaves(tester);
    });

    testWidgets("A controller that outlives it doesn't keep it.",
        (tester) async {
      createController({1});
      final route = await openPage(tester, createView());
      expect(controller.backEntries.pages, {route});
      navigator(tester).removeRoute(route);
      await tester.pumpAndSettle();
      expect(controller.isSelecting, isTrue);
      expect(controller.backEntries.pages, isEmpty);
    });

    testWidgets("The app can dispose the controller with it.", (tester) async {
      createController({1});
      final route = await openPage(tester, createView());
      navigator(tester).removeRoute(route);
      controller.dispose();
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });
  });

  testWidgets("Moving the view to another page moves what back does.",
      (tester) async {
    createController({1});
    final key = GlobalKey();
    final isAbove = ValueNotifier(false);
    Widget createPage({required bool above}) => _Page(
          isAbove,
          (value) =>
              value == above ? createView(key: key) : const Text('no view'),
        );
    final below = await openPage(tester, createPage(above: false));
    final above = await pushPage(tester, createPage(above: true));
    expect(below.willHandlePopInternally, isTrue);
    expect(above.willHandlePopInternally, isFalse);

    final state = key.currentState;
    isAbove.value = true;
    await tester.pump();
    expect(key.currentState, same(state));
    expect(below.willHandlePopInternally, isFalse);
    expect(above.willHandlePopInternally, isTrue);

    await expectBackClears(tester);
    await pressBack(tester);
    expect(below.isCurrent, isTrue);
    await expectBackLeaves(tester);
  });

  group("Changing the controller.", () {
    testWidgets("Back clears the new one, and leaves the old one alone.",
        (tester) async {
      final oldController = DragSelectController(selectedIndexes: {5});
      createController({1});
      final current = ValueNotifier(oldController);
      await openPage(
        tester,
        _Page(current, (value) => createView(otherController: value)),
      );
      current.value = controller;
      await tester.pump();

      await expectBackClears(tester);
      await expectBackLeaves(tester);
      expect(oldController.selectedIndexes, {5});
    });

    testWidgets("Back leaves the page if the new one isn't selecting.",
        (tester) async {
      final current = ValueNotifier(DragSelectController(selectedIndexes: {5}));
      await openPage(
        tester,
        _Page(current, (value) => createView(otherController: value)),
      );
      current.value = controller;
      await tester.pump();
      await expectBackLeaves(tester);
    });
  });

  group("Something over the view.", () {
    testWidgets("Back closes a dialog first.", (tester) async {
      createController({1});
      await openPage(tester, createView());
      showDialog<void>(
        context: tester.element(find.byType(DragSelectView)),
        builder: (_) => const Text('dialog'),
      );
      await tester.pumpAndSettle();

      await pressBack(tester);
      expect(find.text('dialog'), findsNothing);
      await expectBackClears(tester);
      await expectBackLeaves(tester);
    });

    testWidgets("Back closes a bottom sheet of the page first.",
        (tester) async {
      createController({1});
      await openPage(tester, Scaffold(body: createView()));
      Scaffold.of(tester.element(find.byType(DragSelectView)))
          .showBottomSheet((_) => const Text('sheet'));
      await tester.pumpAndSettle();

      await pressBack(tester);
      expect(find.text('sheet'), findsNothing);
      await expectBackClears(tester);
      await expectBackLeaves(tester);
    });

    testWidgets("A dialog can clear the selection.", (tester) async {
      createController({1});
      await openPage(tester, createView());
      showDialog<void>(
        context: tester.element(find.byType(DragSelectView)),
        builder: (_) => const Text('dialog'),
      );
      await tester.pumpAndSettle();
      controller.clear();
      await tester.pump();

      await pressBack(tester);
      expect(find.text('dialog'), findsNothing);
      await expectBackLeaves(tester);
    });
  });

  group("A page with its own PopScope.", () {
    testWidgets("Back clears first if it lets the page go.", (tester) async {
      createController({1});
      await openPage(tester, PopScope(child: createView()));
      await expectBackClears(tester);
      await expectBackLeaves(tester);
    });

    testWidgets("It gets the back press if it doesn't.", (tester) async {
      createController({1});
      final pops = <bool>[];
      await openPage(
        tester,
        PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) => pops.add(didPop),
          child: createView(),
        ),
      );
      await pressBack(tester);
      expect(pops, [false]);
      expect(controller.selectedIndexes, {1});
      expect(notifications, 0);
    });

    testWidgets("It can clear the selection itself.", (tester) async {
      createController({1});
      await openPage(
        tester,
        PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) controller.clear();
          },
          child: createView(),
        ),
      );
      await expectBackClears(tester);
      expect(notifications, 1);
    });

    testWidgets("It can clear the selection itself, and then let the page go.",
        (tester) async {
      createController({1});
      await openPage(
        tester,
        ListenableBuilder(
          listenable: controller,
          builder: (_, child) => PopScope(
            canPop: !controller.isSelecting,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) controller.clear();
            },
            child: child!,
          ),
          child: createView(),
        ),
      );
      await expectBackClears(tester);
      expect(notifications, 1);
      await expectBackLeaves(tester);
    });

    testWidgets("It can enter the selection mode.", (tester) async {
      final route = await openPage(
        tester,
        PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) controller.enterSelectionMode();
          },
          child: createView(),
        ),
      );
      await pressBack(tester);
      expect(controller.isSelecting, isTrue);
      expect(route.willHandlePopInternally, isTrue);
    });

    testWidgets("Back clears first if it only lets go while selecting.",
        (tester) async {
      createController({1});
      final refusals = <bool>[];
      await openPage(
        tester,
        ListenableBuilder(
          listenable: controller,
          builder: (_, child) => PopScope(
            canPop: controller.isSelecting,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) refusals.add(controller.isSelecting);
            },
            child: child!,
          ),
          child: createView(),
        ),
      );
      await expectBackClears(tester);
      expect(refusals, isEmpty);
      await pressBack(tester);
      expect(refusals, [false]);
      expect(find.byType(DragSelectView), findsOneWidget);
    });
  });

  group("impliesAppBarDismissal.", () {
    /// Shows, on the first page of the app, one view per value.
    Future<void> openFirstPage(
      WidgetTester tester,
      ValueNotifier<List<bool>> values,
    ) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              appBar: AppBar(),
              body: _Page(
                values,
                (value) => Column(
                  children: [
                    for (final (i, implies) in value.indexed)
                      Expanded(
                        child: createView(
                          name: '$i-',
                          impliesAppBarDismissal: implies,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );

    testWidgets("The app bar has a back button only while selecting.",
        (tester) async {
      await openFirstPage(tester, ValueNotifier([true]));
      expect(find.byType(BackButton), findsNothing);
      controller.enterSelectionMode();
      await tester.pump();
      expect(find.byType(BackButton), findsOneWidget);
      controller.clear();
      await tester.pump();
      expect(find.byType(BackButton), findsNothing);
    });

    testWidgets("If false, back clears without a button.", (tester) async {
      await openFirstPage(tester, ValueNotifier([false]));
      controller.selectedIndexes = {1};
      await tester.pump();
      expect(find.byType(BackButton), findsNothing);
      await expectBackClears(tester);
    });

    testWidgets("It's enough that one of the views sets it.", (tester) async {
      createController({1});
      final values = ValueNotifier([false, true]);
      await openFirstPage(tester, values);
      await tester.pump();
      expect(find.byType(BackButton), findsOneWidget);

      values.value = [false];
      await tester.pumpAndSettle();
      expect(find.byType(BackButton), findsNothing);
      expect(controller.selectedIndexes, {1});
    });

    testWidgets("Changes while selecting, with still one back press.",
        (tester) async {
      createController({1});
      final implies = ValueNotifier(true);
      final route = await openPage(
        tester,
        _Page(implies, (value) => createView(impliesAppBarDismissal: value)),
      );
      for (final value in [false, true, false]) {
        implies.value = value;
        await tester.pumpAndSettle();
        expect(route.willHandlePopInternally, isTrue);
      }
      expect(controller.selectedIndexes, {1});
      expect(notifications, 0);

      await expectBackClears(tester);
      expect(notifications, 1);
      await expectBackLeaves(tester);
    });

    testWidgets("The button follows it while selecting.", (tester) async {
      createController({1});
      final values = ValueNotifier([false]);
      await openFirstPage(tester, values);
      await tester.pump();
      expect(find.byType(BackButton), findsNothing);
      values.value = [true];
      await tester.pumpAndSettle();
      expect(find.byType(BackButton), findsOneWidget);
      values.value = [false];
      await tester.pumpAndSettle();
      expect(find.byType(BackButton), findsNothing);
      await expectBackClears(tester);
    });
  });

  testWidgets("The view works with no page around it.", (tester) async {
    createController({1});
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: createView(),
        ),
      ),
    );
    await tapItem(tester, 2);
    expect(controller.selectedIndexes, {1, 2});
    controller.clear();
    await tester.pumpWidget(const SizedBox());
  });

  group("Android's predictive back.", () {
    /// What the app last told Android: whether it handles back itself.
    bool? handlesBack;

    setUp(() {
      handlesBack = null;
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
            handlesBack = call.arguments as bool;
          }
          return null;
        },
      );
      addTearDown(
        () => binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      // Flutter only tells Android once the app is running.
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });

    testWidgets(
        "On the first page, Android leaves back to the app only while "
        "selecting.", (tester) async {
      await tester.pumpWidget(MaterialApp(home: createView()));
      await tester.pumpAndSettle();
      expect(handlesBack, isNot(isTrue));

      controller.enterSelectionMode();
      await tester.pumpAndSettle();
      expect(handlesBack, isTrue);

      await pressBack(tester);
      expect(controller.isSelecting, isFalse);
      expect(handlesBack, isFalse);

      controller.selectedIndexes = {1};
      await tester.pumpAndSettle();
      expect(handlesBack, isTrue);

      controller.clear();
      await tester.pumpAndSettle();
      expect(handlesBack, isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets("On the first page, removing the view gives back to Android.",
        (tester) async {
      createController({1});
      final showsView = ValueNotifier(true);
      await tester.pumpWidget(
        MaterialApp(
          home: _Page(
            showsView,
            (value) => value ? createView() : const SizedBox(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(handlesBack, isTrue);

      showsView.value = false;
      await tester.pumpAndSettle();
      expect(handlesBack, isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    /// Opens a dialog over a view on the first page.
    Future<void> openDialog(WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(home: createView()));
      showDialog<void>(
        context: tester.element(find.byType(DragSelectView)),
        builder: (_) => const Text('dialog'),
      );
      await tester.pumpAndSettle();
    }

    testWidgets("The selection can end under a dialog.", (tester) async {
      createController({1});
      await openDialog(tester);
      controller.clear();
      await tester.pumpAndSettle();
      expect(handlesBack, isTrue);

      await pressBack(tester);
      expect(find.text('dialog'), findsNothing);
      expect(handlesBack, isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets("The selection can start under a dialog.", (tester) async {
      await openDialog(tester);
      controller.enterSelectionMode();
      await tester.pumpAndSettle();

      await pressBack(tester);
      expect(find.text('dialog'), findsNothing);
      expect(handlesBack, isTrue);
      await expectBackClears(tester);
      expect(handlesBack, isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets("Works on the first page of a nested navigator.",
        (tester) async {
      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          home: NavigatorPopHandler(
            onPopWithResult: (_) => navigatorKey.currentState!.maybePop(),
            child: Navigator(
              key: navigatorKey,
              onGenerateRoute: (_) =>
                  MaterialPageRoute<void>(builder: (_) => createView()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(handlesBack, isNot(isTrue));
      controller.enterSelectionMode();
      await tester.pumpAndSettle();
      expect(handlesBack, isTrue);

      await expectBackClears(tester);
      expect(handlesBack, isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets("An app that handles the notification itself is told too.",
        (tester) async {
      final told = <bool>[];
      await tester.pumpWidget(
        MaterialApp(
          home: createView(),
          onNavigationNotification: (notification) {
            told.add(notification.canHandlePop);
            return true;
          },
        ),
      );
      await tester.pumpAndSettle();
      told.clear();
      controller.enterSelectionMode();
      await tester.pumpAndSettle();
      expect(told.toSet(), {true});

      told.clear();
      controller.clear();
      await tester.pumpAndSettle();
      expect(told.toSet(), {false});
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    for (final (name, createScope) in <(String, Widget Function(Widget))>[
      ('PopScope', (child) => PopScope(canPop: false, child: child)),
      (
        'WillPopScope',
        // ignore: deprecated_member_use
        (child) => WillPopScope(onWillPop: () async => false, child: child),
      ),
    ]) {
      testWidgets("A $name of the page still gets back after selecting.",
          (tester) async {
        await tester.pumpWidget(MaterialApp(home: createScope(createView())));
        await tester.pumpAndSettle();
        expect(handlesBack, isTrue);
        controller.enterSelectionMode();
        await tester.pumpAndSettle();
        controller.clear();
        await tester.pumpAndSettle();
        expect(handlesBack, isTrue);
      }, variant: TargetPlatformVariant.only(TargetPlatform.android));
    }

    testWidgets(
        "On a page that was opened, the gesture is off only while "
        "selecting.", (tester) async {
      final route = await openPage(tester, createView());
      expect(route.popGestureEnabled, isTrue);
      expect(handlesBack, isTrue);

      controller.selectedIndexes = {1};
      await tester.pumpAndSettle();
      expect(route.popGestureEnabled, isFalse);
      expect(route.popDisposition, RoutePopDisposition.pop);
      expect(handlesBack, isTrue);

      await pressBack(tester);
      expect(route.popGestureEnabled, isTrue);
      expect(handlesBack, isTrue);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });
}
