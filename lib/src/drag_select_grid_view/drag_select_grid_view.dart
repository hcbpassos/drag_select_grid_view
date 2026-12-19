// Copyright (c) 2019 Simon Lightfoot
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in
// all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' hide SelectionChangedCallback;

import '../auto_scroll/auto_scroller_mixin.dart';
import '../drag_select_grid_view/selectable.dart';
import 'drag_select_grid_view_controller.dart';
import 'selection.dart';

/// Function signature for creating widgets based on the index and whether
/// it is selected or not.
typedef SelectableWidgetBuilder = Widget Function(
  BuildContext context,
  int index,
  bool selected,
);

/// Grid that supports both dragging and tapping to select its items.
///
/// By default, a long-press enables selection. The user may select/unselect any
/// item by tapping on it. Dragging allows cascade select/unselect. The flag
/// [triggerSelectionOnTap] allows selection to be enabled by tapping.
///
/// Through auto-scroll, this widget adds the ability to select items that go
/// beyond screen bounds without having to stop the drag. To do so, this widget
/// creates two imaginary zones that, if reached by the pointer while dragging,
/// triggers the auto-scroll.
///
/// For vertical scrolling, the first zone is at the top, and triggers backward
/// auto-scrolling. The second is at the bottom, and triggers forward
/// auto-scrolling.
///
/// For horizontal scrolling, the first zone is at the left, and triggers
/// backward auto-scrolling. The second is at the right, and triggers forward
/// auto-scrolling.
class DragSelectGridView extends StatefulWidget {
  /// Default height of the hotspot that enables auto-scroll.
  static const defaultAutoScrollHotspotHeight = 64.0;

  /// Creates a grid that supports both dragging and tapping to select its
  /// items.
  ///
  /// It is possible to customize the height of the hotspot that enables
  /// auto-scroll by specifying [autoScrollHotspotHeight].
  ///
  /// The [gridController] provides information that can be used to update the
  /// UI to indicate whether there are selected items and how many are selected,
  /// besides allowing to directly update the selected items.
  ///
  /// While items are selected, a back press (or [Navigator.maybePop]) clears
  /// the selection instead of popping the route. Whether the app bar shows a
  /// back button for this is controlled by [impliesAppBarDismissal].
  ///
  /// The [itemBuilder] must be used to create widgets based on the index and
  /// whether they are selected or not.
  ///
  /// For information about the clause of the other parameters, refer to
  /// [GridView.builder].
  DragSelectGridView({
    super.key,
    double? autoScrollHotspotHeight,
    ScrollController? scrollController,
    this.gridController,
    this.triggerSelectionOnTap = false,
    this.enableSelectionModeDrag = false,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.primary,
    this.physics,
    this.shrinkWrap = false,
    this.padding,
    required this.gridDelegate,
    required this.itemBuilder,
    this.itemCount,
    this.findChildIndexCallback,
    this.addAutomaticKeepAlives = true,
    this.addRepaintBoundaries = true,
    this.addSemanticIndexes = true,
    this.cacheExtent,
    this.semanticChildCount,
    this.dragStartBehavior = DragStartBehavior.start,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.manual,
    this.restorationId,
    this.clipBehavior = Clip.hardEdge,
    this.hitTestBehavior = HitTestBehavior.opaque,
    this.impliesAppBarDismissal = true,
  })  : autoScrollHotspotHeight =
            autoScrollHotspotHeight ?? defaultAutoScrollHotspotHeight,
        scrollController = scrollController ?? ScrollController(),
        _ownsScrollController = scrollController == null;

  /// The extent of the hotspot that enables auto-scroll, measured along the
  /// scroll axis.
  ///
  /// For vertical scrolling, this is the height of the top and bottom hotspots.
  /// For horizontal scrolling, this is the width of the left and right hotspots.
  ///
  /// Defaults to [defaultAutoScrollHotspotHeight].
  final double autoScrollHotspotHeight;

  /// {@macro flutter.widgets.scroll_view.controller}
  ///
  /// Refer to [ScrollView.controller].
  final ScrollController scrollController;

  /// Whether the [scrollController] was created internally and should be
  /// disposed when the widget is removed from the tree.
  final bool _ownsScrollController;

  /// Controller of the grid.
  ///
  /// Provides information that can be used to update the UI to indicate whether
  /// there are selected items and how many are selected.
  ///
  /// Also allows to directly update the selected items.
  ///
  /// This controller may not be used after [DragSelectGridViewState] disposes,
  /// since [DragSelectGridViewController.dispose] will get called and the
  /// listeners are going to be cleaned up.
  final DragSelectGridViewController? gridController;

  /// Whether should start selection by tapping instead of long-pressing.
  ///
  /// Defaults to false.
  final bool triggerSelectionOnTap;

  /// Whether, once selection mode is active, a drag along the axis
  /// perpendicular to [scrollDirection] continues range selection without
  /// requiring another long press.
  ///
  /// For [Axis.vertical] scrolling this is a horizontal drag; for
  /// [Axis.horizontal] scrolling this is a vertical drag. Long-press-and-drag
  /// keeps working in any direction regardless of this flag.
  ///
  /// While selecting with this flag on, swipes along that perpendicular axis
  /// go to selection, so a vertical grid inside a horizontal [PageView] or
  /// `TabBarView` won't swipe between pages until the selection ends.
  ///
  /// Defaults to false.
  final bool enableSelectionModeDrag;

  /// {@macro flutter.widgets.scroll_view.scrollDirection}
  ///
  /// Refer to [ScrollView.scrollDirection].
  final Axis scrollDirection;

  /// {@macro flutter.widgets.scroll_view.reverse}
  ///
  /// Refer to [ScrollView.reverse].
  final bool reverse;

  /// {@macro flutter.widgets.scroll_view.primary}
  ///
  /// Refer to [ScrollView.primary].
  final bool? primary;

  /// {@macro flutter.widgets.scroll_view.physics}
  ///
  /// Refer to [ScrollView.physics].
  final ScrollPhysics? physics;

  /// {@macro flutter.widgets.scroll_view.shrinkWrap}
  ///
  /// Refer to [ScrollView.shrinkWrap].
  final bool shrinkWrap;

  /// Refer to [BoxScrollView.padding].
  final EdgeInsetsGeometry? padding;

  /// Refer to [GridView.gridDelegate].
  final SliverGridDelegate gridDelegate;

  /// Called whenever a child needs to be built.
  ///
  /// The client should use this to build the children dynamically, based on
  /// the index and whether it is selected or not.
  ///
  /// Also refer to [SliverChildBuilderDelegate.builder].
  final SelectableWidgetBuilder itemBuilder;

  /// Refer to [SliverChildBuilderDelegate.childCount].
  final int? itemCount;

  /// {@macro flutter.widgets.SliverChildBuilderDelegate.findChildIndexCallback}
  ///
  /// Refer to [SliverChildBuilderDelegate.findChildIndexCallback].
  final ChildIndexGetter? findChildIndexCallback;

  /// {@macro flutter.widgets.SliverChildBuilderDelegate.addAutomaticKeepAlives}
  ///
  /// Refer to [SliverChildBuilderDelegate.addAutomaticKeepAlives].
  final bool addAutomaticKeepAlives;

  /// {@macro flutter.widgets.SliverChildBuilderDelegate.addRepaintBoundaries}
  ///
  /// Refer to [SliverChildBuilderDelegate.addRepaintBoundaries].
  final bool addRepaintBoundaries;

  /// {@macro flutter.widgets.SliverChildBuilderDelegate.addSemanticIndexes}
  ///
  /// Refer to [SliverChildBuilderDelegate.addSemanticIndexes].
  final bool addSemanticIndexes;

  /// {@macro flutter.rendering.RenderViewportBase.cacheExtent}
  ///
  /// Refer to `ScrollView.cacheExtent`.
  final double? cacheExtent;

  /// Refer to [ScrollView.semanticChildCount].
  final int? semanticChildCount;

  /// {@macro flutter.widgets.scrollable.dragStartBehavior}
  ///
  /// Refer to [ScrollView.dragStartBehavior].
  final DragStartBehavior dragStartBehavior;

  /// {@macro flutter.widgets.scroll_view.keyboardDismissBehavior}
  ///
  /// Refer to [ScrollView.keyboardDismissBehavior].
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;

  /// {@macro flutter.widgets.scrollable.restorationId}
  ///
  /// Refer to [ScrollView.restorationId].
  final String? restorationId;

  /// {@macro flutter.material.Material.clipBehavior}
  ///
  /// Refer to [ScrollView.clipBehavior].
  final Clip clipBehavior;

  /// {@macro flutter.widgets.scrollable.hitTestBehavior}
  ///
  /// Refer to [ScrollView.hitTestBehavior].
  final HitTestBehavior hitTestBehavior;

  /// Refer to [LocalHistoryEntry.impliesAppBarDismissal].
  final bool impliesAppBarDismissal;

  @override
  DragSelectGridViewState createState() => DragSelectGridViewState();
}

/// The state for a grid that supports both dragging and tapping to select its
/// items.
@visibleForTesting
class DragSelectGridViewState extends State<DragSelectGridView>
    with AutoScrollerMixin<DragSelectGridView> {
  final _elements = <SelectableElement>{};
  final _selectionManager = SelectionManager();
  Offset? _lastDragPosition;
  LocalHistoryEntry? _historyEntry;

  /// The route [_historyEntry] was added to, kept so that [dispose] can remove
  /// it: [ModalRoute.of] can't be called there.
  ModalRoute<Object?>? _historyRoute;

  Offset? _constrainedDragAnchor;

  DragSelectGridViewController? get _gridController => widget.gridController;

  /// Indexes selected by dragging or tapping.
  Set<int> get selectedIndexes => _selectionManager.selectedIndexes;

  /// Whether any item got selected.
  bool get isSelecting => selectedIndexes.isNotEmpty;

  /// Whether drag gesture is being performed.
  bool get isDragging =>
      (_selectionManager.dragStartIndex != -1) &&
      (_selectionManager.dragEndIndex != -1);

  bool get _constrainedDragEnabled =>
      widget.enableSelectionModeDrag && isSelecting;

  @override
  double get autoScrollHotspotHeight => widget.autoScrollHotspotHeight;

  @override
  Axis get scrollDirection => widget.scrollDirection;

  @override
  ScrollController get scrollController => widget.scrollController;

  @override
  void handleScroll() {
    final position = _lastDragPosition;
    if (position != null) _updateDragSelection(position);
  }

  @override
  void initState() {
    super.initState();
    _gridController?.addListener(_onSelectionChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _onSelectionChanged();
  }

  @override
  void dispose() {
    _gridController?.removeListener(_onSelectionChanged);
    _removeLocalHistoryEntryOnDispose();
    if (widget._ownsScrollController) {
      scrollController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      triggerAutoScrollIfNeeded();
    });
    final constrainedDragEnabled = _constrainedDragEnabled;
    final isHorizontalConstraint = widget.scrollDirection == Axis.vertical;

    return GestureDetector(
      onTapUp: _handleTapUp,
      onLongPressStart: _handleLongPressStart,
      onLongPressMoveUpdate: _handleLongPressMoveUpdate,
      onLongPressEnd: _handleLongPressEnd,
      onHorizontalDragDown: constrainedDragEnabled && isHorizontalConstraint
          ? _handleConstrainedDragDown
          : null,
      onHorizontalDragUpdate: constrainedDragEnabled && isHorizontalConstraint
          ? _handleConstrainedDragUpdate
          : null,
      onHorizontalDragEnd: constrainedDragEnabled && isHorizontalConstraint
          ? _handleConstrainedDragEnd
          : null,
      onHorizontalDragCancel: constrainedDragEnabled && isHorizontalConstraint
          ? _handleConstrainedDragCancel
          : null,
      onVerticalDragDown: constrainedDragEnabled && !isHorizontalConstraint
          ? _handleConstrainedDragDown
          : null,
      onVerticalDragUpdate: constrainedDragEnabled && !isHorizontalConstraint
          ? _handleConstrainedDragUpdate
          : null,
      onVerticalDragEnd: constrainedDragEnabled && !isHorizontalConstraint
          ? _handleConstrainedDragEnd
          : null,
      onVerticalDragCancel: constrainedDragEnabled && !isHorizontalConstraint
          ? _handleConstrainedDragCancel
          : null,
      behavior: HitTestBehavior.translucent,
      child: IgnorePointer(
        ignoring: isDragging,
        child: GridView.builder(
          controller: widget.scrollController,
          scrollDirection: widget.scrollDirection,
          reverse: widget.reverse,
          primary: widget.primary,
          physics: widget.physics,
          shrinkWrap: widget.shrinkWrap,
          padding: widget.padding,
          gridDelegate: widget.gridDelegate,
          itemCount: widget.itemCount,
          findChildIndexCallback: widget.findChildIndexCallback,
          addAutomaticKeepAlives: widget.addAutomaticKeepAlives,
          addRepaintBoundaries: widget.addRepaintBoundaries,
          addSemanticIndexes: widget.addSemanticIndexes,
          // Deprecated since Flutter 3.41 in favour of `scrollCacheExtent`,
          // which older Flutter versions the package supports don't have.
          // ignore: deprecated_member_use
          cacheExtent: widget.cacheExtent,
          semanticChildCount: widget.semanticChildCount,
          dragStartBehavior: widget.dragStartBehavior,
          keyboardDismissBehavior: widget.keyboardDismissBehavior,
          restorationId: widget.restorationId,
          clipBehavior: widget.clipBehavior,
          hitTestBehavior: widget.hitTestBehavior,
          itemBuilder: (context, index) {
            return IgnorePointer(
              ignoring: isSelecting || widget.triggerSelectionOnTap,
              child: Selectable(
                index: index,
                onMountElement: _elements.add,
                onUnmountElement: _elements.remove,
                child: widget.itemBuilder(
                  context,
                  index,
                  selectedIndexes.contains(index),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _onSelectionChanged() {
    final controller = _gridController;
    if (controller != null) {
      final controllerSelectedIndexes = controller.value.selectedIndexes;
      if (!setEquals(controllerSelectedIndexes, selectedIndexes)) {
        setState(() =>
            _selectionManager.selectedIndexes = controllerSelectedIndexes);
        _updateLocalHistory();
      }
    }
  }

  void _handleTapUp(TapUpDetails details) {
    if (isSelecting || widget.triggerSelectionOnTap) {
      final tapIndex = _findIndexOfSelectable(details.localPosition);

      if (tapIndex != -1) {
        setState(() => _selectionManager.tap(tapIndex));
        _notifySelectionChange();
        _updateLocalHistory();
      }
    }
  }

  void _handleLongPressStart(LongPressStartDetails details) =>
      _startDragSelection(details.localPosition);

  void _handleLongPressMoveUpdate(LongPressMoveUpdateDetails details) =>
      _updateDragSelection(details.localPosition);

  void _handleLongPressEnd(LongPressEndDetails details) => _endDragSelection();

  void _handleConstrainedDragDown(DragDownDetails details) {
    _constrainedDragAnchor = details.localPosition;
  }

  void _handleConstrainedDragUpdate(DragUpdateDetails details) {
    final anchor = _constrainedDragAnchor;
    if (anchor != null) {
      if (!_isDominantAlongConstrainedAxis(anchor, details.localPosition)) {
        return;
      }
      _constrainedDragAnchor = null;
      _startDragSelection(anchor);
    }
    _updateDragSelection(details.localPosition);
  }

  void _handleConstrainedDragEnd(DragEndDetails details) {
    if (_constrainedDragAnchor == null) _endDragSelection();
    _constrainedDragAnchor = null;
  }

  void _handleConstrainedDragCancel() {
    _constrainedDragAnchor = null;
  }

  bool _isDominantAlongConstrainedAxis(Offset anchor, Offset current) {
    final delta = current - anchor;
    return widget.scrollDirection == Axis.vertical
        ? delta.dx.abs() >= delta.dy.abs()
        : delta.dy.abs() >= delta.dx.abs();
  }

  void _startDragSelection(Offset localPosition) {
    final pressIndex = _findIndexOfSelectable(localPosition);

    if (pressIndex != -1) {
      setState(() => _selectionManager.startDrag(pressIndex));
      _notifySelectionChange();
      _updateLocalHistory();
    }
  }

  void _updateDragSelection(Offset localPosition) {
    if (!isDragging) return;

    _lastDragPosition = localPosition;
    var dragIndex = _findIndexOfSelectable(localPosition);

    if (dragIndex == -1) {
      dragIndex = _findIndexOfSelectableInEmptySpace(localPosition);
    }

    if ((dragIndex != -1) && (dragIndex != _selectionManager.dragEndIndex)) {
      setState(() => _selectionManager.updateDrag(dragIndex));
      _notifySelectionChange();
    }

    if (isInsideStartAutoScrollHotspot(localPosition)) {
      if (widget.reverse) {
        startAutoScrollingForward();
      } else {
        startAutoScrollingBackward();
      }
    } else if (isInsideEndAutoScrollHotspot(localPosition)) {
      if (widget.reverse) {
        startAutoScrollingBackward();
      } else {
        startAutoScrollingForward();
      }
    } else {
      stopScrolling();
    }
  }

  void _endDragSelection() {
    setState(_selectionManager.endDrag);
    stopScrolling();
  }

  void _updateLocalHistory() {
    final route = ModalRoute.of(context);
    if (route == null) return;

    if (isSelecting) {
      if (_historyEntry == null) {
        final entry = LocalHistoryEntry(
          impliesAppBarDismissal: widget.impliesAppBarDismissal,
          onRemove: () {
            // Removed by [_removeLocalHistoryEntryOnDispose]: the state is
            // going away, so there's no selection left to clear.
            if (_historyEntry == null) return;
            setState(_selectionManager.clear);
            _notifySelectionChange();
            _historyEntry = null;
            _historyRoute = null;
          },
        );
        route.addLocalHistoryEntry(entry);
        _historyEntry = entry;
        _historyRoute = route;
      }
    } else {
      final entry = _historyEntry;
      if (entry != null) {
        route.removeLocalHistoryEntry(entry);
        _historyEntry = null;
        _historyRoute = null;
      }
    }
  }

  /// Removes [_historyEntry] from its route, so that the next back press pops
  /// the route instead of reaching this disposed state.
  void _removeLocalHistoryEntryOnDispose() {
    final entry = _historyEntry;
    final route = _historyRoute;
    _historyEntry = null;
    _historyRoute = null;
    if (entry != null) route?.removeLocalHistoryEntry(entry);
  }

  int _findIndexOfSelectable(Offset offset) {
    final ancestor = context.findRenderObject();
    if (ancestor == null) return -1;

    var elementFinder = _elements.firstWhereOrNull;

    // Conceptually, `Set.singleWhere()` is the safer option, however we're
    // avoiding to iterate over the whole `Set` to improve the performance.
    assert(() {
      elementFinder = _elements.singleWhereOrNull;
      return true;
    }());

    final element = elementFinder(
      (element) => element.containsOffset(ancestor, offset),
    );

    return (element == null) ? -1 : element.widget.index;
  }

  /// Finds the nearest item index when the drag position is outside all items.
  ///
  /// Returns -1 if the offset is not in any empty space around the items.
  int _findIndexOfSelectableInEmptySpace(Offset offset) {
    final ancestor = context.findRenderObject();
    if (ancestor == null || _elements.isEmpty) return -1;

    return _findLastIndexPastItems(ancestor, offset) ??
        _findFirstIndexBeforeItems(ancestor, offset) ??
        -1;
  }

  /// Returns the last item's index if [offset] is past or beside it,
  /// or `null` otherwise.
  ///
  /// Handles trailing empty space in a partial last row and offsets
  /// that are entirely past all items.
  int? _findLastIndexPastItems(RenderObject ancestor, Offset offset) {
    final lastElement = _elements.reduce(
      (a, b) => a.widget.index > b.widget.index ? a : b,
    );

    final lastRect = _elementRect(lastElement, ancestor);

    final isOnSameRow =
        offset.dy >= lastRect.top && offset.dy < lastRect.bottom;
    final isPastLastItemHorizontally = offset.dx >= lastRect.right;

    final isPastAllItems = widget.reverse
        ? offset.dy < lastRect.top
        : offset.dy >= lastRect.bottom;

    if ((isOnSameRow && isPastLastItemHorizontally) || isPastAllItems) {
      return lastElement.widget.index;
    }

    return null;
  }

  /// Returns the first item's index if [offset] is before all items,
  /// or `null` otherwise.
  int? _findFirstIndexBeforeItems(RenderObject ancestor, Offset offset) {
    final firstElement = _elements.reduce(
      (a, b) => a.widget.index < b.widget.index ? a : b,
    );

    final firstRect = _elementRect(firstElement, ancestor);

    final isBeforeAllItems = widget.reverse
        ? offset.dy >= firstRect.bottom
        : offset.dy < firstRect.top;

    return isBeforeAllItems ? firstElement.widget.index : null;
  }

  Rect _elementRect(SelectableElement element, RenderObject ancestor) {
    final box = element.renderObject as RenderBox;
    return box.localToGlobal(Offset.zero, ancestor: ancestor) & box.size;
  }

  void _notifySelectionChange() {
    _gridController?.value = Selection(_selectionManager.selectedIndexes);
  }
}
