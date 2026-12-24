import 'package:flutter/widgets.dart';

import 'drag_select_items.dart';

/// What a `DragSelectView` tells the items inside it.
///
/// Each widget is only told about the change it asked for, so a selection
/// change rebuilds just the items that it selects or unselects.
///
/// It's an [InheritedTheme] because that's what Flutter takes along when it
/// shows an item outside the view, as a reorderable list does with the item
/// that's being moved.
///
/// Internal to the package: it must not be exported.
class DragSelectScope extends InheritedTheme {
  /// Creates a scope.
  const DragSelectScope({
    super.key,
    required this.items,
    required this.selectedIndexes,
    required this.tapsSelect,
    required this.onTapItem,
    required this.longPressSelects,
    required this.onLongPressItem,
    required super.child,
  });

  /// The items of the view, which also identify it when views are nested.
  ///
  /// Null for an item that's shown outside the view.
  final DragSelectItems? items;

  /// The indexes of the selected items.
  final Set<int> selectedIndexes;

  /// Whether a tap on an item may change the selection.
  ///
  /// If it can't, taps are left to the app.
  final bool tapsSelect;

  /// Called with the index of an item when it's tapped.
  final ValueChanged<int> onTapItem;

  /// Whether a long press on an item may change the selection.
  ///
  /// The view itself handles the touch. This is for the item to tell screen
  /// readers.
  final bool longPressSelects;

  /// Called with the index of an item when a screen reader long-presses it.
  final ValueChanged<int> onLongPressItem;

  /// The scope of the closest view, or null if there's none.
  ///
  /// [context] rebuilds when [tapsSelect] or [longPressSelects] changes, but not
  /// when the selection does. It must not call [isSelectedOf] too: only the last
  /// call counts.
  static DragSelectScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType(aspect: _gesturesAspect);

  static const _gesturesAspect = #gestures;

  /// Whether the item at [index] is selected in the closest view.
  ///
  /// [context] rebuilds when that changes. It must not call [maybeOf] too, and
  /// only the [index] of the last call counts.
  static bool isSelectedOf(BuildContext context, int index) {
    final scope = context.dependOnInheritedWidgetOfExactType<DragSelectScope>(
        aspect: index);
    return scope?.selectedIndexes.contains(index) ?? false;
  }

  /// Wraps an item that's shown outside the view.
  ///
  /// It looks as it did in the view, but can't be found or tapped to select it.
  @override
  Widget wrap(BuildContext context, Widget child) => DragSelectScope(
        items: null,
        selectedIndexes: selectedIndexes,
        tapsSelect: false,
        onTapItem: onTapItem,
        longPressSelects: false,
        onLongPressItem: onLongPressItem,
        child: child,
      );

  @override
  bool updateShouldNotify(DragSelectScope oldWidget) =>
      _haveGesturesChanged(oldWidget) ||
      !identical(selectedIndexes, oldWidget.selectedIndexes);

  bool _hasChanged(DragSelectScope oldWidget, Object? aspect) => aspect is int
      ? selectedIndexes.contains(aspect) !=
          oldWidget.selectedIndexes.contains(aspect)
      : _haveGesturesChanged(oldWidget);

  bool _haveGesturesChanged(DragSelectScope oldWidget) =>
      tapsSelect != oldWidget.tapsSelect ||
      longPressSelects != oldWidget.longPressSelects;

  @override
  InheritedElement createElement() => _DragSelectScopeElement(this);
}

/// Keeps what each widget depends on.
///
/// Unlike [InheritedModel], it forgets the previous index of an item when that
/// changes, so the item doesn't rebuild for it anymore.
class _DragSelectScopeElement extends InheritedElement {
  _DragSelectScopeElement(DragSelectScope super.widget);

  @override
  void updateDependencies(Element dependent, Object? aspect) =>
      setDependencies(dependent, aspect);

  @override
  void notifyDependent(DragSelectScope oldWidget, Element dependent) {
    final scope = widget as DragSelectScope;
    if (scope._hasChanged(oldWidget, getDependencies(dependent))) {
      super.notifyDependent(oldWidget, dependent);
    }
  }
}

/// Marks the area of an item, so that hit testing tells its view which item is
/// at a position.
///
/// Internal to the package: it must not be exported.
@immutable
class DragSelectItemTag {
  /// Creates the tag of the item at [index] of the view that has [items].
  const DragSelectItemTag({required this.items, required this.index});

  /// The [DragSelectScope.items] of the view the item belongs to.
  final DragSelectItems items;

  /// The index of the item.
  final int index;
}
