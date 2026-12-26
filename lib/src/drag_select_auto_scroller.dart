import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'drag_select_auto_scroll.dart';
import 'drag_select_controller.dart';
import 'drag_select_glide.dart';
import 'drag_select_items.dart';
import 'drag_select_scrollable.dart';

/// Scrolls while the finger of a drag is near an edge, and slows down before it
/// stops.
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
  /// When any part of it changes, another scroll starts. While it slows down, the
  /// finger isn't at the edge anymore.
  ({
    ScrollableState scrollable,
    AxisDirection edge,
    DragSelectAutoScroll autoScroll,
  })? _scroll;

  /// How [_scroll] slows down before it stops, or null if it doesn't yet.
  DragSelectGlide? _glide;

  /// How long [_scroll] has been going on, or slowing down if there's a [_glide],
  /// without what [_longestStep] cut.
  var _scrollTime = Duration.zero;

  /// What moved since the last [follow], or null if nothing did.
  ///
  /// It's how the drag gets to what the last frame of a scroll brought, when
  /// there's nothing to scroll anymore.
  ScrollableState? _moved;

  /// Starts or stops scrolling, now that the finger of [drag] is at
  /// [globalPosition], or that something changed under it.
  ///
  /// Returns what it scrolls, or just did, or null if there's none.
  DragSelectScrollable? follow(SelectionDrag drag, Offset globalPosition) {
    _drag = drag;
    _finger = globalPosition;
    final moved = _moved;
    _moved = null;

    final target = _findTarget();
    if (target != null) {
      if (!_ticker.isActive) {
        _lastTick = Duration.zero;
        _ticker.start();
      }
      return target.scrollable;
    }
    if (!_slowDown()) _pause();
    return moved != null && drag.isActive && _items.isShown(moved)
        ? DragSelectScrollable(moved)
        : null;
  }

  /// Stops following the finger, because it was lifted.
  ///
  /// If the drag was still active, the scroll slows down first. Must be called
  /// before the drag ends.
  void release() {
    final slowsDown = _slowDown();
    _drag = null;
    _finger = null;
    _moved = null;
    _scrollables = const [];
    if (slowsDown) {
      _beginActivity(_scroll!.scrollable, shouldIgnorePointer: true);
    } else {
      _pause();
    }
  }

  /// Stops slowing down after [release], because a finger touched the view.
  ///
  /// The scrollable does the same by itself, except if the user can't scroll it.
  void handleTouch() {
    if (_drag == null) _pause();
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

  void _pause() {
    _ticker.stop();
    _activity?.end();
    _activity = null;
    _scroll = null;
    _glide = null;
  }

  /// Makes [_scroll] slow down, if it doesn't yet.
  ///
  /// Returns false if it must stop at once instead, or there's no scroll.
  bool _slowDown() {
    final scroll = _scroll;
    if (scroll == null || (_activity?.isDisposed ?? true)) return false;
    // Something else ended the drag, or auto-scroll was turned off.
    if (_drag?.isActive == false || autoScroll.hotspotExtent == 0) return false;
    if (!_items.isShown(scroll.scrollable) ||
        !DragSelectScrollable(scroll.scrollable).canScrollTo(scroll.edge)) {
      return false;
    }
    if (_glide == null) {
      // It didn't move yet.
      if (_scrollTime == Duration.zero) return false;
      _glide = DragSelectGlide(scroll.autoScroll.speedAfter(_scrollTime));
      _scrollTime = Duration.zero;
    }
    return true;
  }

  void _handleTick(Duration elapsed) {
    var step = elapsed - _lastTick;
    if (step > _longestStep) step = _longestStep;
    _lastTick = elapsed;

    final target = _findTarget();
    if (target == null) {
      if (_slowDown()) {
        _tickGlide(step);
      } else {
        _pause();
      }
      return;
    }
    final (:scrollable, :edge) = target;
    if (!_takeOver(scrollable.state)) {
      _scroll = null;
      _glide = null;
      return;
    }

    final scroll =
        (scrollable: scrollable.state, edge: edge, autoScroll: autoScroll);
    if (scroll != _scroll || _glide != null) {
      _scroll = scroll;
      _glide = null;
      _scrollTime = Duration.zero;
    }
    final before = autoScroll.distanceAfter(_scrollTime);
    _scrollTime += step;
    final distance = autoScroll.distanceAfter(_scrollTime) - before;
    _scrollBy(scrollable, edge, distance);
  }

  void _tickGlide(Duration step) {
    final glide = _glide!;
    final (:scrollable, :edge, autoScroll: _) = _scroll!;
    final before = glide.distanceAfter(_scrollTime);
    _scrollTime += step;
    final distance = glide.distanceAfter(_scrollTime) - before;
    _scrollBy(DragSelectScrollable(scrollable), edge, distance);
    if (glide.isOverAfter(_scrollTime)) _pause();
  }

  void _scrollBy(
    DragSelectScrollable scrollable,
    AxisDirection edge,
    double distance,
  ) {
    if (!scrollable.scrollTo(edge, distance)) return;
    // After the finger was lifted, nothing follows it.
    if (_drag != null) _moved = scrollable.state;
    _onScroll();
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
  bool _takeOver(ScrollableState scrollable) {
    final current = _activity;
    if (current != null && !current.isDisposed) {
      if (current.scrollable == scrollable) return true;
      current.end();
    }
    _activity = null;

    if (scrollable.position.isScrollingNotifier.value) return false;
    return _beginActivity(scrollable, shouldIgnorePointer: false);
  }

  /// Replaces what moves [scrollable]. Listeners aren't told if it was
  /// auto-scroll already.
  ///
  /// Returns false if its position doesn't allow that.
  bool _beginActivity(
    ScrollableState scrollable, {
    required bool shouldIgnorePointer,
  }) {
    final position = scrollable.position;
    // All positions of Flutter are delegates.
    if (position case final ScrollActivityDelegate delegate) {
      final activity = _AutoScrollActivity(
        delegate,
        scrollable: scrollable,
        shouldIgnorePointer: shouldIgnorePointer,
      );
      _activity = activity;
      position.beginActivity(activity);
      return true;
    }
    return false;
  }
}

/// Tells a scrollable that auto-scroll is moving it.
///
/// Unlike [ScrollPosition.animateTo], it can leave the items in reach of hit
/// testing, which the drag needs. Unlike a [ScrollPosition.jumpTo] on each
/// frame, it's a single scroll for whoever listens, with one start and one end,
/// and it leaves the other scrollables of a [NestedScrollView] where they are.
class _AutoScrollActivity extends ScrollActivity {
  _AutoScrollActivity(
    super.delegate, {
    required this.scrollable,
    required this.shouldIgnorePointer,
  });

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

  /// Once the finger was lifted, as with a fling: the first touch only stops the
  /// scroll, instead of also tapping an item that moves.
  @override
  final bool shouldIgnorePointer;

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
