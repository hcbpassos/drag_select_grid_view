import 'package:flutter/widgets.dart';

import 'drag_select_debug_items.dart';

/// What a `DragSelectView` tells the items inside it.
///
/// Each item is only told about the changes that affect it, so a selection
/// change rebuilds just the items that it selects or unselects.
///
/// Internal to the package: it must not be exported.
class DragSelectScope extends InheritedModel<Object> {
  /// Creates the scope of [view].
  const DragSelectScope({
    super.key,
    required this.view,
    required this.selectedIndexes,
    required this.tapsSelect,
    required this.onTapItem,
    required this.debugItems,
    required super.child,
  });

  /// Identifies the view, so that it can find its own items when views are
  /// nested.
  final Object view;

  /// The indexes of the selected items.
  final Set<int> selectedIndexes;

  /// Whether a tap on an item may change the selection.
  ///
  /// If it can't, taps are left to the app.
  final bool tapsSelect;

  /// Called with the index of an item when it's tapped.
  final ValueChanged<int> onTapItem;

  /// The items of the view, filled in debug mode only.
  final DragSelectDebugItems debugItems;

  static const _tapsSelectAspect = #tapsSelect;

  /// The scope of the closest view, or null if there's none.
  ///
  /// [context] rebuilds when [tapsSelect] changes, but not when the selection
  /// does: see [isSelectedOf].
  static DragSelectScope? maybeOf(BuildContext context) =>
      InheritedModel.inheritFrom(context, aspect: _tapsSelectAspect);

  /// Whether the item at [index] is selected in the closest view.
  ///
  /// [context] rebuilds when that changes.
  static bool isSelectedOf(BuildContext context, int index) =>
      InheritedModel.inheritFrom<DragSelectScope>(context, aspect: index)!
          .selectedIndexes
          .contains(index);

  @override
  bool updateShouldNotify(DragSelectScope oldWidget) =>
      tapsSelect != oldWidget.tapsSelect ||
      !identical(selectedIndexes, oldWidget.selectedIndexes);

  @override
  bool updateShouldNotifyDependent(
    DragSelectScope oldWidget,
    Set<Object> dependencies,
  ) =>
      dependencies.any(
        (aspect) => aspect is int
            ? selectedIndexes.contains(aspect) !=
                oldWidget.selectedIndexes.contains(aspect)
            : tapsSelect != oldWidget.tapsSelect,
      );
}

/// Marks the area of an item, so that hit testing tells its view which item is
/// at a position.
///
/// Internal to the package: it must not be exported.
@immutable
class DragSelectItemTag {
  /// Creates the tag of the item at [index] of [view].
  const DragSelectItemTag({required this.view, required this.index});

  /// The [DragSelectScope.view] the item belongs to.
  final Object view;

  /// The index of the item.
  final int index;
}
