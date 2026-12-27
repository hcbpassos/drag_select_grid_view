/// @docImport 'drag_select_view.dart';
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'drag_select_item_semantics.dart';
import 'drag_select_items.dart';
import 'drag_select_scope.dart';

/// An item that a [DragSelectView] above it can select.
///
/// While a tap would change the selection, what [builder] returns gets no
/// touches, so its own buttons don't react. Otherwise, it gets them as usual.
///
/// A handler that wraps this widget isn't affected: that's where to put, for
/// example, a long press that works while selecting too, with an empty
/// [DragSelectView.dragTriggers]. A [Hero] goes inside [builder], because
/// Flutter shows it outside the view while it flies. The same happens to the
/// [Draggable.feedback] of a [Draggable]: give it what [builder] returns, not
/// this widget.
///
/// Screen readers can tap and long-press the item when the user can. While a
/// tap would change the selection, they read what's in the item as one element,
/// but a handler that wraps the item may be another one. They don't say whether
/// it's selected: for that, put a [Semantics] with
/// [SemanticsProperties.selected] in [builder].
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
  /// second one starts at 10.
  ///
  /// Two visible items can't have the same index. So while an item is being
  /// removed, for example with `AnimatedList.removeItem`, build it without
  /// [DragSelectItem]: the next one already has its index.
  final int index;

  /// Builds the item.
  ///
  /// When the selection changes, it's only called again for the items that got
  /// selected or unselected.
  final Widget Function(BuildContext context, bool isSelected) builder;

  @override
  Widget build(BuildContext context) => _ItemTouchArea(
        index: index,
        // Apart from the touch area, so that each one rebuilds only for what
        // it needs.
        child: _ItemContent(index: index, builder: builder),
      );
}

/// Handles taps on an item, and long presses of a screen reader, and lets the view find it.
class _ItemTouchArea extends StatefulWidget {
  const _ItemTouchArea({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_ItemTouchArea> createState() => _ItemTouchAreaState();
}

class _ItemTouchAreaState extends State<_ItemTouchArea> {
  /// Where this item is recorded.
  DragSelectItems? _items;

  void _recordIn(DragSelectItems? items) {
    if (items != _items) _items?.remove(context);
    _items = items;
    items?.add(context, widget.index);
  }

  void _handleLongPress() {
    // Nothing tells the item when a handler around it is added, so it may not
    // have been built since.
    if (_isInsideLongPressHandler()) return;
    DragSelectScope.maybeOf(context)?.onLongPressItem(widget.index);
  }

  /// Whether something between the view and this item handles long presses, and
  /// so gets them before the view does.
  bool _isInsideLongPressHandler() {
    var isInside = false;
    context.visitAncestorElements((ancestor) {
      final widget = ancestor.widget;
      isInside = widget is RawGestureDetector &&
          widget.gestures.containsKey(LongPressGestureRecognizer);
      return !isInside && widget is! DragSelectScope;
    });
    return isInside;
  }

  @override
  void dispose() {
    _items?.remove(context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = DragSelectScope.maybeOf(context);
    assert(
      scope != null,
      'A DragSelectItem must be inside a DragSelectView. Wrap the grid, list '
      'or scroll view that has the item in a DragSelectView. If the item is in '
      'a Hero, put the Hero inside its builder instead: Flutter shows what a '
      'Hero has outside the DragSelectView while it flies. If the item is in '
      'the feedback of a Draggable, use there what its builder returns, without '
      'the DragSelectItem: Flutter shows the feedback outside the '
      'DragSelectView too.',
    );
    // Without a view, a release build still shows the item.
    final items = scope?.items;
    final tapsSelect = scope?.tapsSelect ?? false;
    final longPressSelects =
        (scope?.longPressSelects ?? false) && !_isInsideLongPressHandler();
    _recordIn(items);

    return MetaData(
      metaData: items == null
          ? null
          : DragSelectItemTag(items: items, index: widget.index),
      behavior: HitTestBehavior.opaque,
      child: DragSelectItemSemantics(
        handlesTaps: tapsSelect,
        onLongPress: longPressSelects ? _handleLongPress : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tapsSelect ? () => scope?.onTapItem(widget.index) : null,
          child: IgnorePointer(ignoring: tapsSelect, child: widget.child),
        ),
      ),
    );
  }
}

/// Builds the content of an item again when it's selected or unselected.
class _ItemContent extends StatelessWidget {
  const _ItemContent({required this.index, required this.builder});

  final int index;
  final Widget Function(BuildContext context, bool isSelected) builder;

  @override
  Widget build(BuildContext context) =>
      builder(context, DragSelectScope.isSelectedOf(context, index));
}
