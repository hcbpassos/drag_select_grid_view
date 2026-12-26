/// @docImport 'drag_select_item.dart';
library;

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'drag_select_auto_scroll.dart';
import 'drag_select_auto_scroller.dart';
import 'drag_select_controller.dart';
import 'drag_select_drag.dart';
import 'drag_select_items.dart';
import 'drag_select_scope.dart';
import 'drag_select_swipe_recognizer.dart';
import 'drag_select_tap.dart';
import 'drag_select_trigger.dart';

/// Lets the user select items by tapping and dragging, in any grid, list or
/// scroll view.
///
/// Wrap each selectable item in a [DragSelectItem]:
///
/// ```dart
/// DragSelectView(
///   controller: controller,
///   child: GridView.builder(
///     gridDelegate: gridDelegate,
///     itemCount: photos.length,
///     itemBuilder: (context, index) => DragSelectItem(
///       index: index,
///       builder: (context, isSelected) => PhotoTile(photos[index], isSelected),
///     ),
///   ),
/// )
/// ```
///
/// Anything else inside [child], such as the header of a section, isn't
/// selectable. A drag past the last item, or before the first one, selects up
/// to it. Anywhere else without an item, such as on a header between two
/// sections, the drag stays at the last item it reached.
///
/// Dragging near an edge scrolls what's between the item and this view, as
/// [autoScroll] says. While it scrolls, a finger beyond that edge selects as if
/// it were at it, and one beside the items, such as between two columns or on a
/// side margin, as if it were on the nearest item of that line. Something that
/// has this view inside never scrolls.
///
/// The selection is made of positions: it stays the same when the list changes,
/// even if it got shorter and some of the selected positions are gone. To drop
/// or move them, set [DragSelectController.selectedIndexes] when you change the
/// list. If the list gets shorter during a drag, the drag stops at its new end.
///
/// While [DragSelectController.isSelecting], a back press clears the selection
/// and leaves the selection mode, and the next one leaves the page. A
/// [PopScope] on the page whose `canPop` is false comes first: it gets the back
/// press, and the selection stays. To have the selection cleared first, make
/// its `canPop` true while selecting.
class DragSelectView extends StatefulWidget {
  /// Creates a view that changes the selection of [controller].
  const DragSelectView({
    super.key,
    required this.controller,
    this.canSelect,
    this.tapBehavior = const DragSelectTap.toggleWhenSelecting(),
    this.dragBehavior = const DragSelectDrag.select(),
    this.dragTriggers = const [DragSelectTrigger.longPress()],
    this.autoScroll = const DragSelectAutoScroll.steady(),
    this.impliesAppBarDismissal = true,
    required this.child,
  });

  /// Holds the selection.
  ///
  /// Several views can share one. A drag that starts in one of them ends the
  /// drag of any other.
  final DragSelectController controller;

  /// Whether a tap or a drag may select the item at `index`.
  ///
  /// It's never asked before unselecting an item. While it runs,
  /// `controller.selectedIndexes` is the selection built so far, so it can also
  /// set a limit. It must not change the controller.
  ///
  /// A drag asks about an item when it gets to it, and only again after pulling
  /// back from it. If the list gets shorter during the drag, it doesn't ask
  /// about items that are gone, as far as the view can tell from what's shown.
  ///
  /// If null, all items can be selected.
  final bool Function(int index)? canSelect;

  /// What a tap on an item does.
  final DragSelectTap tapBehavior;

  /// What a drag does to the items it goes over.
  ///
  /// A change applies from the next drag on.
  final DragSelectDrag dragBehavior;

  /// The gestures that start a drag.
  ///
  /// Without [DragSelectTrigger.longPress], long presses are left to the app. If
  /// empty, dragging selects nothing. If a gesture is there twice, it works
  /// whenever either of them does.
  ///
  /// A change applies from the next drag on.
  final List<DragSelectTrigger> dragTriggers;

  /// How dragging near an edge scrolls.
  ///
  /// A change applies right away, even to the current drag.
  final DragSelectAutoScroll autoScroll;

  /// Whether an app bar on the page shows a back button while selecting, even
  /// if there's no page to go back to.
  ///
  /// The back button of the system works the same either way. If several views
  /// with the same [controller] are on a page, one that sets this is enough.
  ///
  /// See [LocalHistoryEntry.impliesAppBarDismissal].
  final bool impliesAppBarDismissal;

  /// The grid, list or scroll view with the items.
  final Widget child;

  @override
  State<DragSelectView> createState() => _DragSelectViewState();
}

class _DragSelectViewState extends State<DragSelectView>
    with SingleTickerProviderStateMixin {
  final _childKey = GlobalKey();
  late final _items =
      DragSelectItems(context, onChange: _followListAfterLayout);
  late final DragSelectAutoScroller _autoScroller;
  var _debugHasWarnedAboutNoItems = false;

  /// The drag of the finger that's down, which may not be active anymore.
  SelectionDrag? _drag;

  /// What started [_drag], or null if there's none.
  ///
  /// Each gesture may follow a different finger, and only the one that started
  /// the drag moves and ends it.
  DragSelectGesture? _dragGesture;

  /// Where that finger last moved to, or null if it didn't move yet.
  Offset? _finger;
  var _isFollowingScheduled = false;

  bool get _isDragging => _drag?.isActive ?? false;

  bool get _tapsSelect =>
      widget.controller.isSelecting ||
      widget.tapBehavior != const DragSelectTap.toggleWhenSelecting();

  @override
  void initState() {
    super.initState();
    _autoScroller = DragSelectAutoScroller(
      vsync: this,
      items: _items,
      onScroll: _followListAfterLayout,
      autoScroll: widget.autoScroll,
    );
    widget.controller.addListener(_handleControllerChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateBackEntries();
  }

  @override
  void didUpdateWidget(DragSelectView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      _drag?.end();
      oldWidget.controller.removeListener(_handleControllerChange);
      oldWidget.controller.backEntries.removeView(this);
      widget.controller.addListener(_handleControllerChange);
    }
    if (widget.autoScroll != oldWidget.autoScroll) {
      _autoScroller.autoScroll = widget.autoScroll;
      _followListAfterLayout();
    }
    _updateBackEntries();
  }

  @override
  void dispose() {
    _drag?.end();
    _autoScroller.dispose();
    widget.controller.removeListener(_handleControllerChange);
    widget.controller.backEntries.removeView(this);
    super.dispose();
  }

  void _updateBackEntries() => widget.controller.backEntries.setView(
        this,
        route: ModalRoute.of(context),
        impliesAppBarDismissal: widget.impliesAppBarDismissal,
      );

  void _handleControllerChange() => setState(() {});

  void _handleTapItem(int index) => widget.controller.tap(
        index,
        behavior: widget.tapBehavior,
        canSelect: widget.canSelect,
      );

  /// Does what a long press without moving does, for a screen reader.
  void _handleLongPressItem(int index) {
    // The selection was cleared, and this view isn't built again yet.
    if (!_canStartWith(DragSelectGesture.longPress)) return;
    widget.controller
        .startDrag(
          index,
          behavior: widget.dragBehavior,
          canSelect: widget.canSelect,
        )
        .end();
  }

  bool _canStartWith(DragSelectGesture gesture) => widget.dragTriggers
      .allow(gesture, isSelecting: widget.controller.isSelecting);

  /// The axis of a swipe that starts a drag from [globalPosition], or null if
  /// swiping from there isn't for this view.
  Axis? _findSwipeAxisAt(Offset globalPosition) {
    if (!_canStartWith(DragSelectGesture.crossAxis)) return null;
    final index = _findItemAt(globalPosition);
    return index == null ? null : _items.findCrossAxisAt(index);
  }

  void _startDrag(DragSelectGesture gesture, Offset globalPosition) {
    // Another finger is dragging.
    if (_drag != null && gesture != _dragGesture) return;
    // The selection was cleared, and this view isn't built again yet.
    if (!_canStartWith(gesture)) return;

    final index = _findItemAt(globalPosition);
    if (index == null) {
      assert(_debugWarnIfNoItems());
      return;
    }
    final drag = widget.controller.startDrag(
      index,
      behavior: widget.dragBehavior,
      canSelect: _canSelect,
    );
    _items.startFollowingEnd();
    setState(() {
      _drag = drag;
      _dragGesture = gesture;
    });
  }

  void _moveDrag(DragSelectGesture gesture, Offset globalPosition) {
    if (gesture != _dragGesture) return;
    _finger = globalPosition;
    _followFinger();
  }

  /// Takes the drag to what's under the finger now, and scrolls if that's near
  /// an edge.
  void _followFinger() {
    final drag = _drag;
    final finger = _finger;
    if (drag == null || finger == null || !drag.isActive) return;

    final index = _findItemAt(finger) ??
        _items.findEndAt(finger, currentIndex: drag.currentIndex);
    if (index != null) _moveDragTo(drag, index);
    final scrollable = _autoScroller.follow(drag, finger);
    if (index != null || scrollable == null) return;

    // Beyond the edge of what's scrolling, the drag goes on at the edge. Beside
    // the items, it goes on at the nearest one.
    final position = scrollable.keepBetweenEdges(finger);
    final indexInLine =
        _findItemAt(position) ?? _findItemBeside(position, scrollable.state);
    if (indexInLine != null) _moveDragTo(drag, indexInLine);
  }

  /// The index of the item of [scrollable] that [globalPosition] is beside, or
  /// null if there's none, or something else covers it.
  int? _findItemBeside(Offset globalPosition, ScrollableState scrollable) {
    final position = _items.findPositionBeside(globalPosition, scrollable);
    return position == null ? null : _findItemAt(position);
  }

  bool _canSelect(int index) => widget.canSelect?.call(index) ?? true;

  /// Takes the drag to the item at [index], which is there now.
  void _moveDragTo(SelectionDrag drag, int index) {
    // On the way from where the drag started, items may be gone.
    final last = math.max(index, _items.lastKnownIndex);
    drag.moveTo(
      index,
      canSelect: (i) => i <= last && _canSelect(i),
    );
  }

  /// Follows the end of the list, and a still finger, once what changed is laid
  /// out: until then, items are found where they were.
  void _followListAfterLayout() {
    if (!_isDragging || _isFollowingScheduled) return;
    _isFollowingScheduled = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _isFollowingScheduled = false;
        if (!mounted || !_isDragging) return;
        _items.updateEnd();
        _followFinger();
      })
      ..ensureVisualUpdate();
  }

  /// The app may scroll during a drag too, and more items may load at the end.
  bool _handleNotification(Notification notification) {
    if (notification is ScrollUpdateNotification ||
        notification is ScrollMetricsNotification) {
      _followListAfterLayout();
    }
    return false;
  }

  void _endDrag(DragSelectGesture gesture) {
    if (gesture != _dragGesture) return;
    _autoScroller.release();
    setState(() {
      _drag?.end();
      _drag = null;
      _dragGesture = null;
    });
    _finger = null;
  }

  /// The index of this view's item at [globalPosition], or null if there's
  /// none, or something else covers it.
  int? _findItemAt(Offset globalPosition) {
    // From the child, because this view itself ignores touches while dragging.
    final child = _childKey.currentContext!.findRenderObject()! as RenderBox;
    final result = BoxHitTestResult();
    child.hitTest(result, position: child.globalToLocal(globalPosition));

    for (final entry in result.path) {
      final target = entry.target;
      if (target is! RenderMetaData) continue;
      final tag = target.metaData;
      if (tag is DragSelectItemTag && tag.items == _items) return tag.index;
    }
    return null;
  }

  bool _debugWarnIfNoItems() {
    if (_items.isEmpty && !_debugHasWarnedAboutNoItems) {
      _debugHasWarnedAboutNoItems = true;
      debugPrint(
        'A DragSelectView was long-pressed, but it has no DragSelectItem, so '
        'nothing can be selected. Wrap each item of its grid, list or scroll '
        'view in a DragSelectItem. If there are no items to show right now, '
        'ignore this message.',
      );
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    // Removing the recognizer would leave the current drag without an end, so
    // it stays until the finger is lifted.
    const longPress = DragSelectGesture.longPress;
    final handlesLongPress =
        _dragGesture == longPress || _canStartWith(longPress);

    final detector = GestureDetector(
      behavior: HitTestBehavior.translucent,
      // A screen reader would long-press the middle of the view. Each item has
      // the action instead.
      excludeFromSemantics: true,
      onLongPressStart: handlesLongPress
          ? (details) => _startDrag(longPress, details.globalPosition)
          : null,
      onLongPressMoveUpdate: handlesLongPress
          ? (details) => _moveDrag(longPress, details.globalPosition)
          : null,
      onLongPressEnd: handlesLongPress ? (_) => _endDrag(longPress) : null,
      onLongPressCancel: handlesLongPress ? () => _endDrag(longPress) : null,
      // While dragging, a second finger can't scroll or tap.
      child: IgnorePointer(
        ignoring: _isDragging,
        child: DragSelectScope(
          key: _childKey,
          items: _items,
          selectedIndexes: widget.controller.selectedIndexes,
          tapsSelect: _tapsSelect,
          onTapItem: _handleTapItem,
          longPressSelects: _canStartWith(longPress),
          onLongPressItem: _handleLongPressItem,
          child: NotificationListener<Notification>(
            onNotification: _handleNotification,
            child: widget.child,
          ),
        ),
      ),
    );

    // Always there, so that a drag never loses it: it ignores any finger that
    // [_findSwipeAxisAt] has no axis for.
    final gestureSettings = MediaQuery.maybeGestureSettingsOf(context);
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      gestures: {
        DragSelectSwipeRecognizer:
            GestureRecognizerFactoryWithHandlers<DragSelectSwipeRecognizer>(
          () => DragSelectSwipeRecognizer(
            debugOwner: this,
            findAxis: _findSwipeAxisAt,
            onStart: (position) =>
                _startDrag(DragSelectGesture.crossAxis, position),
            onMove: (position) =>
                _moveDrag(DragSelectGesture.crossAxis, position),
            onEnd: () => _endDrag(DragSelectGesture.crossAxis),
          ),
          (recognizer) => recognizer.gestureSettings = gestureSettings,
        ),
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _autoScroller.handleTouch(),
        child: detector,
      ),
    );
  }
}
