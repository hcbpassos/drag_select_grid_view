import 'package:flutter/widgets.dart';

import 'drag_select_debug_items.dart';
import 'drag_select_scope.dart';

/// Builds an item of a `DragSelectView`, given whether it's selected.
typedef DragSelectItemBuilder = Widget Function(
  BuildContext context,
  bool isSelected,
);

/// An item that a `DragSelectView` above it can select.
///
/// While a tap would change the selection, what [builder] returns gets no
/// touches, so its own buttons don't react. Otherwise, it gets them as usual.
///
/// A handler that wraps this widget isn't affected: that's where to put, for
/// example, a long press that works while selecting too, with an empty
/// `DragSelectView.dragTriggers`.
class DragSelectItem extends StatelessWidget {
  /// Creates the item at [index].
  const DragSelectItem({
    super.key,
    required this.index,
    required this.builder,
  }) : assert(
            index >= 0, 'The index of a DragSelectItem must not be negative.');

  /// The position of the item among all the selectable ones of the view, from
  /// 0.
  ///
  /// It keeps counting across sections: if the first one has 10 items, the
  /// second one starts at 10. Two visible items can't have the same index.
  final int index;

  /// Builds the item.
  ///
  /// When the selection changes, it's only called again for the items that got
  /// selected or unselected.
  final DragSelectItemBuilder builder;

  @override
  Widget build(BuildContext context) => _ItemTouchArea(
        index: index,
        // Apart from the touch area, so that each one rebuilds only for what
        // it needs.
        child: _ItemContent(index: index, builder: builder),
      );
}

/// Handles taps on an item, and lets the view find it.
class _ItemTouchArea extends StatefulWidget {
  const _ItemTouchArea({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_ItemTouchArea> createState() => _ItemTouchAreaState();
}

class _ItemTouchAreaState extends State<_ItemTouchArea> {
  /// Where this item is recorded. Always null in release mode.
  DragSelectDebugItems? _debugItems;

  bool _debugRecordIn(DragSelectDebugItems items) {
    if (items != _debugItems) _debugItems?.remove(context);
    _debugItems = items..add(context, widget.index);
    return true;
  }

  @override
  void dispose() {
    _debugItems?.remove(context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = DragSelectScope.maybeOf(context);
    assert(
      scope != null,
      'A DragSelectItem must be inside a DragSelectView. Wrap the grid, list '
      'or scroll view that has the item in a DragSelectView.',
    );
    assert(_debugRecordIn(scope!.debugItems));

    return MetaData(
      metaData: DragSelectItemTag(view: scope!.view, index: widget.index),
      behavior: HitTestBehavior.opaque,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: scope.tapsSelect ? () => scope.onTapItem(widget.index) : null,
        child: IgnorePointer(
          ignoring: scope.tapsSelect,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Builds the content of an item again when it's selected or unselected.
class _ItemContent extends StatelessWidget {
  const _ItemContent({required this.index, required this.builder});

  final int index;
  final DragSelectItemBuilder builder;

  @override
  Widget build(BuildContext context) =>
      builder(context, DragSelectScope.isSelectedOf(context, index));
}
