import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'drag_select_auto_scroll.dart';
import 'drag_select_controller.dart';
import 'drag_select_items.dart';
import 'drag_select_scrollable.dart';

/// Scrolls while the finger of a drag is near an edge.
///
/// Internal to the package: it must not be exported.
class DragSelectAutoScroller {
  /// Creates an auto-scroller for the view that has [items].
  ///
  /// It calls [onScroll] on each frame in which it scrolled, before layout.
  DragSelectAutoScroller({
    required TickerProvider vsync,
    required DragSelectItems items,
    required VoidCallback onScroll,
    required this.autoScroll,
  })  : _items = items,
        _onScroll = onScroll {
    _ticker = vsync.createTicker(_handleTick);
  }

  /// The most time a single step makes up for.
  ///
  /// It keeps the content from leaping after a frame that took too long, or
  /// after [TickerMode] had stopped the animations for a while.
  static const _longestStep = Duration(milliseconds: 100);

  /// How it scrolls. A change applies from the next frame, or [follow], on.
  DragSelectAutoScroll autoScroll;

  final DragSelectItems _items;
  final VoidCallback _onScroll;
  late final Ticker _ticker;
  var _lastTick = Duration.zero;

  SelectionDrag? _drag;
  Offset? _finger;

  /// The scrollables around the last item the drag reached, the closest first.
  ///
  /// They're kept for when that item is gone, such as while a long header goes
  /// by under the finger.
  var _scrollables = const <DragSelectScrollable>[];

  _AutoScrollActivity? _activity;

  /// The scroll that's going on, or null if there's none.
  ///
  /// When any part of it changes, another scroll starts.
  ({
    ScrollableState scrollable,
    AxisDirection edge,
    DragSelectAutoScroll autoScroll,
  })? _scroll;

  /// How long [_scroll] has been going on, without what [_longestStep] cut.
  var _scrollTime = Duration.zero;

  /// Starts or stops scrolling, now that the finger of [drag] is at
  /// [globalPosition], or that something changed under it.
  void follow(SelectionDrag drag, Offset globalPosition) {
    _drag = drag;
    _finger = globalPosition;
    if (_findTarget() == null) {
      _pause();
    } else if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  /// Stops, because the drag ended.
  void stop() {
    _drag = null;
    _finger = null;
    _scrollables = const [];
    _pause();
  }

  /// Stops for good, without telling any listener of the scrollable right away,
  /// because it's called while widgets are being removed.
  void dispose() {
    _ticker.dispose();
    final activity = _activity;
    if (activity == null || activity.isDisposed) return;
    // The scrollable was moved out of the view instead of removed with it.
    WidgetsBinding.instance.addPostFrameCallback((_) => activity.end());
  }

  /// Where the finger is, or would be at the edge that it's beyond. Null if it's
  /// not scrolling.
  Offset? get fingerAtEdge => _ticker.isActive
      ? _findTarget()?.scrollable.keepBetweenEdges(_finger!)
      : null;

  void _pause() {
    _ticker.stop();
    _activity?.end();
    _activity = null;
    _scroll = null;
  }

  void _handleTick(Duration elapsed) {
    var step = elapsed - _lastTick;
    if (step > _longestStep) step = _longestStep;
    _lastTick = elapsed;

    final target = _findTarget();
    if (target == null) {
      _pause();
      return;
    }
    final (:scrollable, :edge) = target;
    if (!_beginActivityOn(scrollable.state)) {
      _scroll = null;
      return;
    }

    final scroll =
        (scrollable: scrollable.state, edge: edge, autoScroll: autoScroll);
    if (scroll != _scroll) {
      _scroll = scroll;
      _scrollTime = Duration.zero;
    }
    final before = autoScroll.distanceAfter(_scrollTime);
    _scrollTime += step;
    final distance = autoScroll.distanceAfter(_scrollTime) - before;
    if (scrollable.scrollTo(edge, distance)) _onScroll();
  }

  /// What to scroll and which way, or null if there's nothing to scroll.
  ///
  /// If the finger is at an edge of several scrollables, it's the one closest
  /// to the item that still has something to scroll that way.
  ({DragSelectScrollable scrollable, AxisDirection edge})? _findTarget() {
    final drag = _drag;
    final finger = _finger;
    if (drag == null || finger == null || !drag.isActive) return null;
    if (autoScroll.hotspotExtent == 0) return null;

    final scrollables = _items.findScrollablesAround(drag.currentIndex);
    if (scrollables.isNotEmpty) _scrollables = scrollables;

    for (final scrollable in _scrollables) {
      if (!_items.isShown(scrollable.state)) continue;
      final edge = scrollable.findEdgeAt(
        finger,
        hotspotExtent: autoScroll.hotspotExtent,
      );
      if (edge != null && scrollable.canScrollTo(edge)) {
        return (scrollable: scrollable, edge: edge);
      }
    }
    return null;
  }

  /// Makes auto-scroll what moves [scrollable], if it isn't yet.
  ///
  /// Returns false while something else moves it, such as an animation of the
  /// app: that one goes first.
  bool _beginActivityOn(ScrollableState scrollable) {
    final current = _activity;
    if (current != null && !current.isDisposed) {
      if (current.scrollable == scrollable) return true;
      current.end();
    }
    _activity = null;

    final position = scrollable.position;
    if (position.isScrollingNotifier.value) return false;
    // All positions of Flutter are delegates.
    if (position case final ScrollActivityDelegate delegate) {
      final activity = _AutoScrollActivity(delegate, scrollable: scrollable);
      _activity = activity;
      position.beginActivity(activity);
      return true;
    }
    return false;
  }
}

/// Tells a scrollable that auto-scroll is moving it.
///
/// Unlike [ScrollPosition.animateTo], it leaves the items in reach of hit
/// testing. Unlike a [ScrollPosition.jumpTo] on each frame, it's a single
/// scroll for whoever listens, with one start and one end, and it leaves the
/// other scrollables of a [NestedScrollView] where they are.
class _AutoScrollActivity extends ScrollActivity {
  _AutoScrollActivity(super.delegate, {required this.scrollable});

  final ScrollableState scrollable;

  /// Whether something else moves the scrollable now, or it's gone.
  bool get isDisposed => _isDisposed;
  var _isDisposed = false;

  /// Leaves the scrollable to its physics, which may settle it, for example on
  /// a page.
  void end() {
    if (!_isDisposed) delegate.goBallistic(0);
  }

  @override
  bool get isScrolling => true;

  @override
  bool get shouldIgnorePointer => false;

  // Not the speed of auto-scroll: with 0, the content is kept in range if it
  // gets shorter meanwhile.
  @override
  double get velocity => 0;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
