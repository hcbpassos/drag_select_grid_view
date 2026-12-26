import 'dart:math';

import 'package:drag_select_grid_view/src/drag_select_controller.dart';
import 'package:drag_select_grid_view/src/drag_select_drag.dart';
import 'package:drag_select_grid_view/src/drag_select_tap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DragSelectController controller;
  late int notifications;

  void createController([Set<int> selectedIndexes = const {}]) {
    controller = DragSelectController(selectedIndexes: selectedIndexes);
    notifications = 0;
    controller.addListener(() => notifications++);
  }

  bool Function(int) limitOf(int limit) =>
      (_) => controller.selectedIndexes.length < limit;

  void tap(
    int index,
    DragSelectTap behavior, {
    bool Function(int)? canSelect,
  }) =>
      controller.tap(index, behavior: behavior, canSelect: canSelect);

  SelectionDrag startDrag(
    int index, {
    DragSelectDrag behavior = const DragSelectDrag.select(),
    bool Function(int)? canSelect,
  }) =>
      controller.startDrag(index, behavior: behavior, canSelect: canSelect);

  setUp(createController);

  group("Selected indexes.", () {
    test("Nothing is selected by default.", () {
      expect(controller.selectedIndexes, isEmpty);
      expect(controller.isSelecting, isFalse);
    });

    test("Starts with the given selection.", () {
      createController({0, 1});
      expect(controller.selectedIndexes, {0, 1});
      expect(controller.isSelecting, isTrue);
    });

    test("Setting a different selection tells listeners once.", () {
      controller.selectedIndexes = {3};
      expect(controller.selectedIndexes, {3});
      expect(controller.isSelecting, isTrue);
      expect(notifications, 1);
    });

    test("Setting the same selection does nothing.", () {
      createController({0, 1});
      controller.selectedIndexes = {1, 0};
      expect(notifications, 0);
    });

    test("Can't be modified from outside.", () {
      final initial = {0};
      createController(initial);
      initial.add(1);
      expect(controller.selectedIndexes, {0});

      final assigned = {2};
      controller.selectedIndexes = assigned;
      assigned.add(3);
      expect(controller.selectedIndexes, {2});

      void expectUnmodifiable() => expect(
            () => controller.selectedIndexes.add(9),
            throwsUnsupportedError,
          );

      expectUnmodifiable();
      startDrag(5);
      expectUnmodifiable();
      controller.clear();
      expectUnmodifiable();
    });

    test("A selection read earlier doesn't change later.", () {
      createController({0});
      final initial = controller.selectedIndexes;

      final drag = startDrag(2);
      final atStart = controller.selectedIndexes;

      drag.moveTo(4, canSelect: null);
      final extended = controller.selectedIndexes;

      drag.moveTo(3, canSelect: null);
      final pulledBack = controller.selectedIndexes;

      drag.end();
      controller.tap(
        0,
        behavior: const DragSelectTap.toggle(),
        canSelect: null,
      );
      final tapped = controller.selectedIndexes;

      controller.clear();

      expect(initial, {0});
      expect(atStart, {0, 2});
      expect(extended, {0, 2, 3, 4});
      expect(pulledBack, {0, 2, 3});
      expect(tapped, {2, 3});
    });
  });

  group("Selection mode.", () {
    test("Entering it selects nothing and tells listeners once.", () {
      controller
        ..enterSelectionMode()
        ..enterSelectionMode();
      expect(controller.isSelecting, isTrue);
      expect(controller.selectedIndexes, isEmpty);
      expect(notifications, 1);
    });

    test("Unselecting the last item leaves a mode that wasn't entered.", () {
      createController({1});
      controller.tap(
        1,
        behavior: const DragSelectTap.toggleWhenSelecting(),
        canSelect: null,
      );
      expect(controller.isSelecting, isFalse);
    });

    test("Unselecting the last item by tapping stays in an entered mode.", () {
      createController({1});
      controller
        ..enterSelectionMode()
        ..tap(
          1,
          behavior: const DragSelectTap.toggleWhenSelecting(),
          canSelect: null,
        );
      expect(controller.selectedIndexes, isEmpty);
      expect(controller.isSelecting, isTrue);
    });

    test("Unselecting the last item by dragging stays in an entered mode.", () {
      createController({1});
      controller.enterSelectionMode();
      startDrag(1, behavior: const DragSelectDrag.selectOrUnselect());
      expect(controller.selectedIndexes, isEmpty);
      expect(controller.isSelecting, isTrue);
    });

    test("Clearing unselects everything and leaves it.", () {
      createController({1, 2});
      controller
        ..enterSelectionMode()
        ..clear();
      expect(controller.selectedIndexes, isEmpty);
      expect(controller.isSelecting, isFalse);
      expect(notifications, 1);
    });

    test("Clearing leaves it when nothing is selected.", () {
      controller
        ..enterSelectionMode()
        ..clear();
      expect(controller.isSelecting, isFalse);
      expect(notifications, 2);
    });

    test("Clearing tells nobody when there's nothing to clear.", () {
      controller.clear();
      expect(notifications, 0);
    });
  });

  group("Tap.", () {
    group("Toggle when selecting.", () {
      const behavior = DragSelectTap.toggleWhenSelecting();

      test("Does nothing, and asks nothing, when not selecting.", () {
        tap(1, behavior, canSelect: (_) => fail("Shouldn't be asked."));
        expect(controller.selectedIndexes, isEmpty);
        expect(notifications, 0);
      });

      test("Selects and unselects while something is selected.", () {
        createController({0});
        tap(1, behavior);
        expect(controller.selectedIndexes, {0, 1});
        tap(0, behavior);
        expect(controller.selectedIndexes, {1});
        expect(notifications, 2);
      });

      test("Selects after entering the selection mode.", () {
        controller.enterSelectionMode();
        tap(1, behavior);
        expect(controller.selectedIndexes, {1});
      });
    });

    group("Toggle.", () {
      const behavior = DragSelectTap.toggle();

      test("Selects and unselects, even when not selecting.", () {
        tap(1, behavior);
        expect(controller.selectedIndexes, {1});
        tap(1, behavior);
        expect(controller.selectedIndexes, isEmpty);
        expect(notifications, 2);
      });

      test("A limit blocks selecting, but not unselecting.", () {
        createController({0, 1});
        tap(2, behavior, canSelect: limitOf(2));
        expect(controller.selectedIndexes, {0, 1});
        expect(notifications, 0);

        tap(0, behavior, canSelect: limitOf(2));
        expect(controller.selectedIndexes, {1});
      });
    });

    group("Replace.", () {
      const behavior = DragSelectTap.replace();

      test("Selects only the tapped item.", () {
        tap(1, behavior);
        expect(controller.selectedIndexes, {1});

        controller.selectedIndexes = {1, 2, 3};
        tap(2, behavior);
        expect(controller.selectedIndexes, {2});
        expect(notifications, 3);
      });

      test("Does nothing on the only selected item.", () {
        createController({1});
        tap(1, behavior);
        expect(controller.selectedIndexes, {1});
        expect(notifications, 0);
      });

      test("Swaps an allowed item at a limit of 1.", () {
        createController({0});
        tap(1, behavior, canSelect: limitOf(1));
        expect(controller.selectedIndexes, {1});
        expect(notifications, 1);
      });

      test("Keeps the selection at a limit of 1 if the item is refused.", () {
        createController({0});
        tap(
          1,
          behavior,
          canSelect: (i) => i != 1 && controller.selectedIndexes.isEmpty,
        );
        expect(controller.selectedIndexes, {0});
        expect(notifications, 0);
      });
    });

    test("Keeps the selection if canSelect throws.", () {
      createController({0});
      for (final behavior in const [
        DragSelectTap.toggleWhenSelecting(),
        DragSelectTap.toggle(),
        DragSelectTap.replace(),
      ]) {
        expect(
          () => tap(1, behavior, canSelect: (_) => throw StateError("")),
          throwsStateError,
        );
        expect(controller.selectedIndexes, {0});
      }
      expect(notifications, 0);
    });

    test("Ends a drag if it changes the selection.", () {
      final drag = startDrag(5);
      tap(1, const DragSelectTap.toggle());
      drag.moveTo(6, canSelect: null);
      expect(drag.isActive, isFalse);
      expect(controller.selectedIndexes, {1, 5});
    });

    test("Doesn't end a drag if it changes nothing.", () {
      final drag = startDrag(5);
      tap(1, const DragSelectTap.toggle(), canSelect: (_) => false);
      tap(5, const DragSelectTap.replace());
      drag.moveTo(6, canSelect: null);
      expect(controller.selectedIndexes, {5, 6});
    });
  });

  group("canSelect can't change the controller.", () {
    final changes = <String, void Function()>{
      "Setting a selection": () => controller.selectedIndexes = {9},
      "Clearing": () => controller.clear(),
      "Entering the selection mode": () => controller.enterSelectionMode(),
    };

    for (final MapEntry(key: name, value: change) in changes.entries) {
      test("$name fails, and nothing changes.", () {
        bool canSelect(int index) {
          change();
          return true;
        }

        createController({0});
        final gestures = [
          () => tap(1, const DragSelectTap.toggle(), canSelect: canSelect),
          () => tap(1, const DragSelectTap.replace(), canSelect: canSelect),
          () => startDrag(1, canSelect: canSelect),
        ];
        for (final gesture in gestures) {
          expect(gesture, throwsAssertionError);
        }
        expect(controller.selectedIndexes, {0});
        expect(notifications, 0);

        controller.clear();
        expect(controller.selectedIndexes, isEmpty);
      });
    }

    test("The selection it reads can't be modified.", () {
      expect(
        () => startDrag(
          1,
          canSelect: (_) => controller.selectedIndexes.add(9),
        ),
        throwsUnsupportedError,
      );
      expect(controller.selectedIndexes, isEmpty);
    });
  });

  group("Drag.", () {
    test("Selects from the start to the finger, both ways.", () {
      final drag = startDrag(5);
      expect(controller.selectedIndexes, {5});
      drag.moveTo(7, canSelect: null);
      expect(controller.selectedIndexes, {5, 6, 7});
      drag.moveTo(3, canSelect: null);
      expect(controller.selectedIndexes, {3, 4, 5});
      expect(notifications, 3);
    });

    test("Pulling back restores what was selected before.", () {
      createController({0, 2, 4});
      startDrag(1)
        ..moveTo(3, canSelect: null)
        ..moveTo(1, canSelect: null);
      expect(controller.selectedIndexes, {0, 1, 2, 4});
    });

    test("Only selects by default, even from a selected item.", () {
      createController({1, 2});
      startDrag(1).moveTo(3, canSelect: null);
      expect(controller.selectedIndexes, {1, 2, 3});
    });

    test("A step that changes nothing tells nobody.", () {
      createController({1, 2});
      startDrag(1).moveTo(2, canSelect: null);
      expect(notifications, 0);
    });

    test("Staying on the same item asks nothing again.", () {
      final drag = startDrag(1)..moveTo(2, canSelect: null);
      drag.moveTo(2, canSelect: (_) => fail("Shouldn't be asked."));
      expect(notifications, 2);
    });

    group("Select or unselect.", () {
      const behavior = DragSelectDrag.selectOrUnselect();

      test("Selects when it starts on an unselected item.", () {
        createController({2});
        startDrag(1, behavior: behavior).moveTo(3, canSelect: null);
        expect(controller.selectedIndexes, {1, 2, 3});
      });

      test("Unselects when it starts on a selected item.", () {
        createController({1, 2, 4, 5});
        startDrag(1, behavior: behavior).moveTo(4, canSelect: null);
        expect(controller.selectedIndexes, {5});
      });

      test("Pulling back restores what was selected before.", () {
        createController({1, 2, 4});
        startDrag(1, behavior: behavior)
          ..moveTo(4, canSelect: null)
          ..moveTo(1, canSelect: null);
        expect(controller.selectedIndexes, {2, 4});
      });

      test("canSelect isn't asked when unselecting.", () {
        createController({1, 2});
        bool canSelect(int index) => fail("Shouldn't be asked.");
        startDrag(1, behavior: behavior, canSelect: canSelect)
            .moveTo(3, canSelect: canSelect);
        expect(controller.selectedIndexes, isEmpty);
      });
    });

    group("With canSelect.", () {
      test("A limit of 3 dragging from 11 to 0 keeps 11, 10 and 9.", () {
        final canSelect = limitOf(3);
        startDrag(11, canSelect: canSelect).moveTo(0, canSelect: canSelect);
        expect(controller.selectedIndexes, {11, 10, 9});
        expect(notifications, 2);
      });

      test("A limit never drops what was selected before.", () {
        createController({0, 1, 8});
        final canSelect = limitOf(4);
        final drag = startDrag(5, canSelect: canSelect)
          ..moveTo(9, canSelect: canSelect);
        expect(controller.selectedIndexes, {0, 1, 5, 8});
        drag.moveTo(0, canSelect: canSelect);
        expect(controller.selectedIndexes, {0, 1, 5, 8});
      });

      test("A selection already over the limit is kept.", () {
        createController({0, 1, 2});
        final canSelect = limitOf(2);
        startDrag(1, canSelect: canSelect).moveTo(5, canSelect: canSelect);
        expect(controller.selectedIndexes, {0, 1, 2});
      });

      test("Is asked from the start on, only about unselected items.", () {
        createController({4});
        final asked = <int>[];
        final seen = <Set<int>>[];
        bool canSelect(int index) {
          asked.add(index);
          seen.add({...controller.selectedIndexes});
          return index != 3;
        }

        startDrag(5, canSelect: canSelect).moveTo(2, canSelect: canSelect);
        expect(asked, [5, 3, 2]);
        expect(seen, [
          {4},
          {4, 5},
          {4, 5},
        ]);
        expect(controller.selectedIndexes, {2, 4, 5});
      });

      test("Is asked again only about items it pulled back from.", () {
        final asked = <int>[];
        bool canSelect(int index) {
          asked.add(index);
          return index != 6;
        }

        List<int> takeAsked() {
          final taken = [...asked];
          asked.clear();
          return taken;
        }

        final drag = startDrag(5, canSelect: canSelect);
        expect(takeAsked(), [5]);
        drag.moveTo(7, canSelect: canSelect);
        expect(takeAsked(), [6, 7]);
        drag.moveTo(6, canSelect: canSelect);
        expect(takeAsked(), isEmpty);
        drag.moveTo(8, canSelect: canSelect);
        expect(takeAsked(), [7, 8]);
        // The other way, all but the start are new.
        drag.moveTo(4, canSelect: canSelect);
        expect(takeAsked(), [4]);
        expect(controller.selectedIndexes, {4, 5});
        drag.moveTo(7, canSelect: canSelect);
        expect(takeAsked(), [6, 7]);
        expect(controller.selectedIndexes, {5, 7});
      });

      test("Skips refused items, also the one it starts on.", () {
        bool canSelect(int index) => index.isOdd;
        startDrag(2, canSelect: canSelect).moveTo(5, canSelect: canSelect);
        expect(controller.selectedIndexes, {3, 5});
      });

      test("Throwing restores the previous selection, and the drag goes on.",
          () {
        createController({0});
        final drag = startDrag(1)..moveTo(2, canSelect: null);
        notifications = 0;

        expect(
          () => drag.moveTo(
            4,
            canSelect: (i) => i == 4 ? throw StateError("") : true,
          ),
          throwsStateError,
        );
        expect(controller.selectedIndexes, {0, 1, 2});
        expect(notifications, 0);

        drag.moveTo(4, canSelect: null);
        expect(controller.selectedIndexes, {0, 1, 2, 3, 4});
      });

      test("Throwing at the start keeps the previous selection.", () {
        createController({0});
        expect(
          () => startDrag(1, canSelect: (_) => throw StateError("")),
          throwsStateError,
        );
        expect(controller.selectedIndexes, {0});
        expect(notifications, 0);
      });
    });

    group("Ending.", () {
      test("Keeps the selection, and later moves do nothing.", () {
        final drag = startDrag(1)..moveTo(2, canSelect: null);
        expect(drag.isActive, isTrue);
        drag
          ..end()
          ..moveTo(5, canSelect: null);
        expect(drag.isActive, isFalse);
        expect(controller.selectedIndexes, {1, 2});
      });

      test("Setting a different selection ends it.", () {
        final drag = startDrag(1);
        controller.selectedIndexes = {8};
        drag.moveTo(3, canSelect: null);
        expect(drag.isActive, isFalse);
        expect(controller.selectedIndexes, {8});
      });

      test("Setting the same selection doesn't.", () {
        final drag = startDrag(1);
        controller.selectedIndexes = {1};
        drag.moveTo(2, canSelect: null);
        expect(controller.selectedIndexes, {1, 2});
      });

      test("Entering the selection mode doesn't.", () {
        final drag = startDrag(1);
        controller.enterSelectionMode();
        drag.moveTo(2, canSelect: null);
        expect(controller.selectedIndexes, {1, 2});
      });

      test("Clearing ends it, even with nothing selected.", () {
        final drag = startDrag(1, canSelect: (_) => false);
        controller.clear();
        drag.moveTo(3, canSelect: null);
        expect(drag.isActive, isFalse);
        expect(controller.selectedIndexes, isEmpty);
      });

      test("A listener can end it by setting another selection.", () {
        final drag = startDrag(1);
        void keepOnlyTheFirst() => controller.selectedIndexes = {1};
        controller.addListener(keepOnlyTheFirst);
        drag.moveTo(3, canSelect: null);
        expect(drag.isActive, isFalse);
        expect(controller.selectedIndexes, {1});
      });

      test("Another drag ends it, and ending it again leaves that one.", () {
        final first = startDrag(1);
        final second = startDrag(5);
        expect(first.isActive, isFalse);

        first
          ..moveTo(3, canSelect: null)
          ..end();
        second.moveTo(6, canSelect: null);
        expect(second.isActive, isTrue);
        expect(controller.selectedIndexes, {1, 5, 6});
      });
    });

    test("Moving step by step matches calculating the range from scratch.", () {
      const itemCount = 20;
      final random = Random(98);

      for (var round = 0; round < 500; round++) {
        Set<int> randomIndexes() => {
              for (var i = 0; i < itemCount; i++)
                if (random.nextInt(4) == 0) i,
            };

        final before = randomIndexes();
        final locked = randomIndexes();
        final limit = random.nextInt(itemCount);
        final start = random.nextInt(itemCount);
        final behavior = random.nextBool()
            ? const DragSelectDrag.select()
            : const DragSelectDrag.selectOrUnselect();
        final unselects = behavior == const DragSelectDrag.selectOrUnselect() &&
            before.contains(start);

        Set<int> fromScratch(int end) {
          final range = [
            for (var i = min(start, end); i <= max(start, end); i++) i,
          ];
          if (unselects) return before.difference(range.toSet());
          final candidates = (end < start ? range.reversed : range)
              .where((i) => !before.contains(i) && !locked.contains(i));
          return {
            ...before,
            ...candidates.take(max(0, limit - before.length)),
          };
        }

        createController(before);
        bool canSelect(int index) =>
            !locked.contains(index) &&
            controller.selectedIndexes.length < limit;

        final drag = startDrag(start, behavior: behavior, canSelect: canSelect);
        expect(controller.selectedIndexes, fromScratch(start));

        for (var move = 0; move < 10; move++) {
          final end = random.nextInt(itemCount);
          final previous = controller.selectedIndexes;
          notifications = 0;
          drag.moveTo(end, canSelect: canSelect);

          final expected = fromScratch(end);
          final reason = "round $round: from $start to $end, $before selected, "
              "$locked locked, limit $limit, unselects: $unselects";
          // The order too: apps may show the items as they were selected.
          expect(
            controller.selectedIndexes.toList(),
            expected.toList(),
            reason: reason,
          );
          final changed = previous.length != expected.length ||
              !previous.containsAll(expected);
          expect(notifications, changed ? 1 : 0, reason: reason);
        }
      }
    });
  });
}
