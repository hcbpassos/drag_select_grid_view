import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'drag_select_scrollable.dart';

/// The items a `DragSelectView` has built, with their indexes.
///
/// Internal to the package: it must not be exported.
class DragSelectItems {
  /// Creates the record of the items of the view at [_view].
  ///
  /// It calls [onChange] when an item is added or removed, or gets another
  /// index, which can be during build.
  DragSelectItems(this._view, {required VoidCallback onChange})
      : _onChange = onChange;

  final BuildContext _view;
  final VoidCallback _onChange;
  final _indexes = <BuildContext, int>{};

  /// The entries of [_indexes] from the lowest index to the highest, or null if
  /// they changed since they were sorted.
  List<MapEntry<BuildContext, int>>? _sortedEntries;

  /// The highest index that's known to exist, or -1 if there's none.
  ///
  /// The item may not be built now, if it was scrolled away. If the list got
  /// shorter where it can't be seen, the item may even be gone.
  int get lastKnownIndex => _lastKnownIndex;
  var _lastKnownIndex = -1;

  /// The scrollables around the last item that was laid out.
  var _scrollablesOfLast = const <ScrollableState>[];

  var _debugIsCheckScheduled = false;

  /// Whether the view has no item.
  bool get isEmpty => _indexes.isEmpty;

  /// Records that [item] was built with [index].
  void add(BuildContext item, int index) {
    if (_indexes[item] != index) {
      _indexes[item] = index;
      _sortedEntries = null;
      _onChange();
    }
    assert(_debugScheduleCheck());
  }

  /// Forgets [item].
  void remove(BuildContext item) {
    _indexes.remove(item);
    _sortedEntries = null;
    _onChange();
  }

  /// Finds [lastKnownIndex] from what's laid out now, when a drag starts.
  void startFollowingEnd() {
    _lastKnownIndex = -1;
    updateEnd();
  }

  /// Updates [lastKnownIndex] from what's laid out now.
  ///
  /// Nobody tells the view how many items there are, and an item that isn't
  /// built anymore may just have been scrolled away. So the list only counts as
  /// shorter if there's nothing left to scroll after the last item.
  ///
  /// A known limit: if it got shorter before a footer that still has something to
  /// scroll, it isn't noticed.
  ///
  /// Must be called after each layout that changed something.
  void updateEnd() {
    final last = _findVisibleEnds()?.last;
    final index = last?.value ?? -1;
    if (last != null) _scrollablesOfLast = _scrollablesAround(last.key);

    final isEnd = _scrollablesOfLast
        .every(last == null ? _showsEverything : _isScrolledToEnd);
    if (isEnd || index > _lastKnownIndex) _lastKnownIndex = index;
  }

  static bool _showsEverything(ScrollableState scrollable) =>
      !scrollable.mounted || !DragSelectScrollable(scrollable).overflows;

  static bool _isScrolledToEnd(ScrollableState scrollable) =>
      !DragSelectScrollable(scrollable).canScrollTo(scrollable.axisDirection);

  /// The index of the last item if [globalPosition] is past it, or of the first
  /// one if it's before it.
  ///
  /// Null if it's elsewhere, such as between two items. Must only be called
  /// when there's no item at [globalPosition].
  ///
  /// The first item only counts if it's before [currentIndex], where the drag
  /// is. If it's after, the items in between were unloaded, as when a tall
  /// header fills the view, and the drag didn't get to that item yet. The same
  /// goes for the last item, if it's before [currentIndex].
  ///
  /// If the item at [currentIndex] is gone because the list got shorter, it's
  /// the last one wherever the finger is, unless it's before the first one.
  int? findEndAt(Offset globalPosition, {required int currentIndex}) {
    final ends = _findVisibleEnds();
    if (ends == null) return null;
    final (:first, :last) = ends;
    final isCurrentGone = currentIndex > _lastKnownIndex;

    // Items go from the first to the last one along the scrollable that has
    // both, whatever else scrolls inside it.
    final scrollable = _findScrollableOfBoth(first.key, last.key);
    final mainAxis = scrollable?.axisDirection ?? AxisDirection.down;
    final crossAxis = switch (axisDirectionToAxis(mainAxis)) {
      Axis.vertical => textDirectionToAxisDirection(
          Directionality.maybeOf(last.key) ?? TextDirection.ltr,
        ),
      Axis.horizontal => AxisDirection.down,
    };

    // Some items are laid out beyond the visible area. The finger is kept
    // inside it, so that it's never past an item that can't be seen yet.
    final visibleArea = _findVisibleArea(scrollable);
    if (visibleArea.isEmpty) return null;
    final viewBox = _view.findRenderObject()! as RenderBox;
    final finger = viewBox.globalToLocal(globalPosition);
    final position = Offset(
      finger.dx.clamp(visibleArea.left, visibleArea.right),
      finger.dy.clamp(visibleArea.top, visibleArea.bottom),
    );

    final main = _positionAlong(mainAxis, position);
    final cross = _positionAlong(crossAxis, position);
    final lastRect = _rectOf(last.key);
    final lastMain = _spanAlong(mainAxis, lastRect);
    final lastCross = _spanAlong(crossAxis, lastRect);
    // A finger kept at the edge isn't in a line that only starts there.
    final visibleEnd = _spanAlong(mainAxis, visibleArea).end;
    final isInLastLine =
        main >= lastMain.start && !_isAtOrPast(lastMain.start, visibleEnd);
    if (_isAtOrPast(main, lastMain.end) ||
        (isInLastLine && _isAtOrPast(cross, lastCross.end))) {
      return last.value >= currentIndex || isCurrentGone ? last.value : null;
    }

    final firstMain = _spanAlong(mainAxis, _rectOf(first.key));
    if (first.value < currentIndex && _isAtOrPast(firstMain.start, main)) {
      return first.value;
    }
    return isCurrentGone ? last.value : null;
  }

  /// The closest position to [globalPosition] that's on an item of [scrollable]
  /// in the same line, such as when it's between two columns.
  ///
  /// Null if there's no item beside it, as on a header or between two lines.
  /// Something else may cover the item there.
  Offset? findPositionBeside(
    Offset globalPosition,
    ScrollableState scrollable,
  ) {
    final viewBox = _view.findRenderObject()! as RenderBox;
    final position = viewBox.globalToLocal(globalPosition);
    final (mainAxis, crossAxis) =
        switch (axisDirectionToAxis(scrollable.axisDirection)) {
      Axis.vertical => (AxisDirection.down, AxisDirection.right),
      Axis.horizontal => (AxisDirection.right, AxisDirection.down),
    };
    bool isWithin(Rect rect, AxisDirection direction) {
      final (:start, :end) = _spanAlong(direction, rect);
      final along = _positionAlong(direction, position);
      return along >= start && along < end;
    }

    bool shareLine(Rect a, Rect b) {
      final spanOfA = _spanAlong(mainAxis, a);
      final spanOfB = _spanAlong(mainAxis, b);
      return !_isAtOrPast(spanOfA.start, spanOfB.end) &&
          !_isAtOrPast(spanOfB.start, spanOfA.end);
    }

    final rects = <Rect>[];
    for (final item in _indexes.keys.where(_isVisible)) {
      final wholeRect = _rectOf(item);
      // Most of the items are in other lines and columns. Skipping them now
      // saves looking for what cuts each one off.
      if (!isWithin(wholeRect, mainAxis) && !isWithin(wholeRect, crossAxis)) {
        continue;
      }
      final scrollables = _scrollablesAround(item);
      if (!scrollables.contains(scrollable)) continue;
      // Some items are laid out beyond the edges of what scrolls them.
      final rect = scrollables.map(_findVisibleArea).fold(
            wholeRect,
            (rect, visibleArea) => rect.intersect(visibleArea),
          );
      if (!rect.isEmpty) rects.add(rect);
    }
    Rect? nearest;
    var nearestPosition = Offset.infinite;
    for (final rect in rects.where((rect) => isWithin(rect, mainAxis))) {
      final closest = _closestIn(rect, position);
      if ((closest - position).distanceSquared <
          (nearestPosition - position).distanceSquared) {
        nearest = rect;
        nearestPosition = closest;
      }
    }
    if (nearest == null) return null;

    // With items of different sizes, it can be between two of its own column,
    // next to a longer one of another. That's between two lines.
    final line = nearest;
    if (rects
        .any((rect) => isWithin(rect, crossAxis) && shareLine(rect, line))) {
      return null;
    }
    return viewBox.localToGlobal(nearestPosition);
  }

  /// The scrollables that can bring other items to where the one at [index] is,
  /// from the closest to the item.
  ///
  /// The last one is the closest that has all the items, because what's between
  /// it and the view, such as a [PageView] with the grid in one of its pages,
  /// would move them all away. But if everything fits in that one, as in a grid
  /// that shrinks to its items, it's what scrolls it along the same axis.
  ///
  /// A known limit: a [PageView] that also builds the pages next to the current
  /// one, with items in them, has all the items, so it turns at its side edges.
  ///
  /// Empty if the item isn't built.
  List<DragSelectScrollable> findScrollablesAround(int index) {
    final item = _findItem(index);
    final ends = _findVisibleEnds();
    if (item == null || ends == null) return const [];

    final scrollableOfAll =
        _findScrollableOfBoth(ends.first.key, ends.last.key);
    final scrollables = <DragSelectScrollable>[];
    Axis? axisOfAll;
    for (final state in _scrollablesAround(item)) {
      final axis = axisDirectionToAxis(state.axisDirection);
      if (axisOfAll != null && axis != axisOfAll) break;

      final scrollable = DragSelectScrollable(state);
      scrollables.add(scrollable);
      if (state == scrollableOfAll) axisOfAll = axis;
      if (axisOfAll != null && scrollable.overflows) break;
    }
    return scrollables;
  }

  /// The axis across the one that the item at [index] scrolls along.
  ///
  /// It goes by the closest scrollable to the item. If nothing scrolls, it's
  /// [Axis.horizontal], as if it scrolled up and down.
  Axis findCrossAxisAt(int index) {
    final item = _findItem(index);
    final scrollable =
        item == null ? null : _scrollablesAround(item).firstOrNull;
    return flipAxis(
      axisDirectionToAxis(scrollable?.axisDirection ?? AxisDirection.down),
    );
  }

  /// The visible item at [index], or null if there's none.
  BuildContext? _findItem(int index) => _indexes.entries
      .where((entry) => entry.value == index && _isVisible(entry.key))
      .firstOrNull
      ?.key;

  /// Whether [scrollable] is still in the view, and not hidden.
  bool isShown(ScrollableState scrollable) =>
      scrollable.mounted && _isVisible(scrollable.context);

  /// The first and the last of the visible items, or null if there's none.
  ///
  /// It's needed several times per frame of auto-scroll, and there can be
  /// hundreds of items. So it only looks at whether an item is visible from both
  /// ends on, until it finds one that is.
  ({MapEntry<BuildContext, int> first, MapEntry<BuildContext, int> last})?
      _findVisibleEnds() {
    final entries = _sortedEntries ??= _indexes.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    bool isVisible(MapEntry<BuildContext, int> entry) => _isVisible(entry.key);

    final first = entries.where(isVisible).firstOrNull;
    if (first == null) return null;
    return (first: first, last: entries.reversed.firstWhere(isVisible));
  }

  /// The closest scrollable that has both items, or null if there's none.
  ScrollableState? _findScrollableOfBoth(BuildContext a, BuildContext b) {
    final scrollablesOfA = _scrollablesAround(a);
    return _scrollablesAround(b).where(scrollablesOfA.contains).firstOrNull;
  }

  /// The scrollables between [item] and the view, from the closest to the item.
  List<ScrollableState> _scrollablesAround(BuildContext item) {
    final scrollables = <ScrollableState>[];
    item.visitAncestorElements((ancestor) {
      if (ancestor == _view) return false;
      if (ancestor case StatefulElement(:final ScrollableState state)) {
        scrollables.add(state);
      }
      return true;
    });
    return scrollables;
  }

  /// The area of the widget at [context], from the view's top left corner.
  Rect _rectOf(BuildContext context) {
    final box = context.findRenderObject()! as RenderBox;
    return MatrixUtils.transformRect(
      box.getTransformTo(_view.findRenderObject()),
      Offset.zero & box.size,
    );
  }

  /// The part of the view that [scrollable] fills, or all of it if that's null.
  Rect _findVisibleArea(ScrollableState? scrollable) {
    final area = _rectOf(_view);
    return scrollable == null
        ? area
        : area.intersect(_rectOf(scrollable.context));
  }

  /// Whether the widget at [context] is shown, instead of moved out of the view,
  /// hidden by a widget such as [Offstage], [SliverOffstage] or [IndexedStack],
  /// or kept alive after being scrolled away.
  ///
  /// Only looks inside the view: a whole page can start hidden, just until its
  /// transition begins.
  bool _isVisible(BuildContext context) {
    if (!Visibility.of(context)) return false;

    final viewObject = _view.findRenderObject();
    RenderObject? object = context.findRenderObject();
    while (object != null && object != viewObject) {
      final parentData = object.parentData;
      if (parentData is KeepAliveParentDataMixin && parentData.keptAlive) {
        return false;
      }
      if (object is RenderOffstage && object.offstage) return false;
      if (object is RenderSliverOffstage && object.offstage) return false;
      object = object.parent;
    }
    return object == viewObject;
  }

  /// Checks the indexes once all items are built, because they may swap them,
  /// and laid out, because only then it's known which ones are kept alive.
  bool _debugScheduleCheck() {
    if (_debugIsCheckScheduled) return true;
    _debugIsCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _debugIsCheckScheduled = false;
      if (_view.mounted) _debugCheckIndexes();
    });
    return true;
  }

  void _debugCheckIndexes() {
    final visibleIndexes = <int>{};
    for (final MapEntry(key: item, value: index) in _indexes.entries) {
      if (!_isVisible(item)) continue;
      if (!visibleIndexes.add(index)) {
        throw FlutterError.fromParts([
          ErrorSummary('Two visible DragSelectItems have the index $index.'),
          ErrorDescription(
            'A DragSelectView tells its items apart by their index, so each '
            'one needs its own.',
          ),
          ErrorHint(
            'With several sections in the same DragSelectView, keep counting '
            'across them: the first index of a section is the number of items '
            'before it.',
          ),
          ErrorHint(
            'While an item is being removed, for example with '
            'AnimatedList.removeItem, build it without DragSelectItem: the '
            'next item already has its index.',
          ),
          item.describeOwnershipChain('One of the items is in'),
        ]);
      }
    }
  }
}

/// Whether [position] is at [edge] or past it, allowing for rounding: a finger
/// outside the visible area counts as being exactly at its edge.
bool _isAtOrPast(double position, double edge) =>
    position >= edge - precisionErrorTolerance;

/// The closest position to [position] that's in [rect].
Offset _closestIn(Rect rect, Offset position) {
  // The end of an area isn't part of it.
  double keep(double position, double start, double end) =>
      position.clamp(start, math.max(start, end - 1));
  return Offset(
    keep(position.dx, rect.left, rect.right),
    keep(position.dy, rect.top, rect.bottom),
  );
}

/// How far [offset] is along [direction].
double _positionAlong(AxisDirection direction, Offset offset) =>
    switch (direction) {
      AxisDirection.down => offset.dy,
      AxisDirection.up => -offset.dy,
      AxisDirection.right => offset.dx,
      AxisDirection.left => -offset.dx,
    };

/// Where [rect] starts and ends along [direction].
({double start, double end}) _spanAlong(AxisDirection direction, Rect rect) {
  final a = _positionAlong(direction, rect.topLeft);
  final b = _positionAlong(direction, rect.bottomRight);
  return a < b ? (start: a, end: b) : (start: b, end: a);
}
