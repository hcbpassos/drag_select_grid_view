import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'drag_select_back_entries.dart';
import 'drag_select_drag.dart';
import 'drag_select_tap.dart';

/// Holds which items are selected, and tells its listeners when that changes.
///
/// It's the only place the selection lives: gestures change it, and so can the
/// app, at any time.
class DragSelectController extends ChangeNotifier {
  /// Creates a controller with [selectedIndexes] already selected.
  DragSelectController({Set<int> selectedIndexes = const {}})
      : _selectedIndexes = Set.unmodifiable(selectedIndexes);

  /// The indexes of the selected items.
  ///
  /// The set can't be modified, and doesn't change when the selection does: to
  /// change the selection, set a new one. While `canSelect` runs, this is the
  /// selection built so far, and `canSelect` must only read it: changing the
  /// controller from there fails an assertion.
  ///
  /// Setting a different selection ends the current drag. Setting the same one
  /// does nothing.
  Set<int> get selectedIndexes => _selectedIndexes;
  Set<int> _selectedIndexes;

  set selectedIndexes(Set<int> selectedIndexes) {
    assert(_debugCanChange());
    if (setEquals(selectedIndexes, _selectedIndexes)) return;
    _activeDrag = null;
    _selectedIndexes = Set.unmodifiable(selectedIndexes);
    notifyListeners();
  }

  /// Whether the user is selecting: something is selected, or
  /// [enterSelectionMode] was called and the mode wasn't left yet.
  bool get isSelecting => _enteredSelectionMode || _selectedIndexes.isNotEmpty;
  var _enteredSelectionMode = false;

  SelectionDrag? _activeDrag;

  late final _backEntries = DragSelectBackEntries(
    isSelecting: () => isSelecting,
    onBack: clear,
  );

  /// Whether [_runWithSelection] is running, so `canSelect` may be too.
  var _isAskingCanSelect = false;

  bool _debugCanChange() {
    assert(
      !_isAskingCanSelect,
      'canSelect changed the DragSelectController. It must only say whether an '
      'item can be selected: the change would be lost.',
    );
    return true;
  }

  /// Makes [isSelecting] true even with nothing selected, for example from a
  /// "Select" button.
  ///
  /// It stays true when the user unselects the last item. [clear] and the back
  /// button leave the mode.
  void enterSelectionMode() {
    assert(_debugCanChange());
    final wasSelecting = isSelecting;
    _enteredSelectionMode = true;
    if (!wasSelecting) notifyListeners();
  }

  /// Unselects everything, leaves the selection mode and ends the current drag.
  void clear() {
    assert(_debugCanChange());
    _activeDrag = null;
    if (!isSelecting) return;
    _enteredSelectionMode = false;
    _selectedIndexes = const {};
    notifyListeners();
  }

  /// Tells the listeners that the selection changed.
  @override
  void notifyListeners() {
    // First, so that a listener that leaves the page once there's no selection
    // doesn't find the back entry still there.
    _backEntries.update();
    super.notifyListeners();
  }

  /// Runs [action], which may call `canSelect`, with [selection] as the
  /// [selectedIndexes], then puts the previous ones back, even if it throws.
  T _runWithSelection<T>(Set<int> selection, T Function() action) {
    final previous = _selectedIndexes;
    _selectedIndexes = UnmodifiableSetView(selection);
    _isAskingCanSelect = true;
    try {
      return action();
    } finally {
      _isAskingCanSelect = false;
      _selectedIndexes = previous;
    }
  }

  /// Sets the selection a drag step resulted in, without ending the drag.
  ///
  /// Takes [selection] over instead of copying it: the caller must not modify
  /// it afterwards.
  void _applyDragStep(Set<int> selection) {
    if (setEquals(selection, _selectedIndexes)) return;
    _selectedIndexes = UnmodifiableSetView(selection);
    notifyListeners();
  }
}

/// How a view tells the controller which page it's on.
///
/// Internal to the package: it must not be exported.
extension DragSelectControllerBack on DragSelectController {
  /// What makes the back button leave the selection.
  DragSelectBackEntries get backEntries => _backEntries;
}

/// How a view turns gestures into a selection.
///
/// Internal to the package: it must not be exported.
extension DragSelectControllerGestures on DragSelectController {
  /// Whether a drag is changing the selection.
  @visibleForTesting
  bool get hasActiveDrag => _activeDrag != null;

  /// Changes the selection as a tap on the item at [index] does.
  ///
  /// If that changes the selection, the current drag ends.
  void tap(
    int index, {
    required DragSelectTap behavior,
    required bool Function(int index)? canSelect,
  }) {
    bool isAllowedWith(Set<int> selection) =>
        _runWithSelection(selection, () => canSelect?.call(index) ?? true);

    if (behavior == const DragSelectTap.replace()) {
      if (isAllowedWith(const {})) selectedIndexes = {index};
      return;
    }

    if (behavior == const DragSelectTap.toggleWhenSelecting() && !isSelecting) {
      return;
    }

    if (selectedIndexes.contains(index)) {
      selectedIndexes = {...selectedIndexes}..remove(index);
    } else if (isAllowedWith(selectedIndexes)) {
      selectedIndexes = {...selectedIndexes, index};
    }
  }

  /// Starts a drag on the item at [index], which is the first one it changes.
  ///
  /// Ends the current drag, even one from another view.
  SelectionDrag startDrag(
    int index, {
    required DragSelectDrag behavior,
    required bool Function(int index)? canSelect,
  }) {
    final drag = SelectionDrag._(
      this,
      startIndex: index,
      unselects: behavior == const DragSelectDrag.selectOrUnselect() &&
          selectedIndexes.contains(index),
    );
    _activeDrag = drag;
    drag.moveTo(index, canSelect: canSelect);
    return drag;
  }
}

/// A drag that changes the selection of a [DragSelectController], from
/// [DragSelectControllerGestures.startDrag] until it ends.
///
/// Internal to the package: it must not be exported.
class SelectionDrag {
  SelectionDrag._(
    this._controller, {
    required int startIndex,
    required bool unselects,
  })  : _startIndex = startIndex,
        _unselects = unselects,
        _selectionBefore = Set.of(_controller.selectedIndexes);

  final DragSelectController _controller;
  final int _startIndex;
  final bool _unselects;

  /// The selection before the drag, which pulling back restores.
  final Set<int> _selectionBefore;

  /// The selection that the last step resulted in.
  ///
  /// Never modified, because the controller handed it out. It's kept without the
  /// view that the controller puts around it, because Dart copies a plain set
  /// much faster, and each step makes a copy.
  late Set<int> _selection = _selectionBefore;

  /// The last index the drag moved to, or null before the first step.
  int? _currentIndex;

  /// The index of the last item the drag reached.
  int get currentIndex => _currentIndex ?? _startIndex;

  /// Whether the drag still changes the selection.
  ///
  /// False after [end], and once the app changes the selection or another drag
  /// starts on the same controller.
  bool get isActive => identical(_controller._activeDrag, this);

  /// Extends the drag to the item at [index], or pulls it back there.
  ///
  /// Listeners are told at most once. Does nothing if the drag isn't active or
  /// is already at [index]. If [canSelect] throws, the selection stays as it
  /// was before this step.
  ///
  /// [canSelect] isn't asked again about the items the drag is already over:
  /// the list may have got shorter since, and they may be gone.
  void moveTo(int index, {required bool Function(int index)? canSelect}) {
    if (!isActive || index == _currentIndex) return;

    final selection =
        _unselects ? _unselectUpTo(index) : _selectUpTo(index, canSelect);
    _currentIndex = index;
    _selection = selection;
    _controller._applyDragStep(selection);
  }

  /// Ends the drag, keeping the selection as it is.
  void end() {
    if (isActive) _controller._activeDrag = null;
  }

  /// The selection before the drag, without the items up to [index].
  Set<int> _unselectUpTo(int index) {
    final selection = Set.of(_selectionBefore);
    final last = math.max(_startIndex, index);
    for (var i = math.min(_startIndex, index); i <= last; i++) {
      selection.remove(i);
    }
    return selection;
  }

  /// The selection of the last step, with only what changes from there to
  /// [index]: a long drag has thousands of items, and auto-scroll takes a step
  /// in almost every frame.
  ///
  /// The items that stay between the start and the finger keep what [canSelect]
  /// said about them. That's right even with a limit, because each answer only
  /// depends on the items before it.
  Set<int> _selectUpTo(int index, bool Function(int index)? canSelect) {
    final selection = Set.of(_selection);
    final first = math.min(_startIndex, index);
    final last = math.max(_startIndex, index);

    void selectIfAllowed(int i) {
      if (selection.contains(i)) return;
      if (canSelect == null || canSelect(i)) selection.add(i);
    }

    _controller._runWithSelection(selection, () {
      if (_currentIndex == null) selectIfAllowed(_startIndex);
      var i = currentIndex;
      // Pulls back from what's not on the way to index.
      while (i < first || i > last) {
        if (!_selectionBefore.contains(i)) selection.remove(i);
        i += i > last ? -1 : 1;
      }
      while (i != index) {
        i += i < index ? 1 : -1;
        selectIfAllowed(i);
      }
    });
    return selection;
  }
}
