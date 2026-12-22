import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The items a `DragSelectView` has built, with their indexes.
///
/// Internal to the package: it must not be exported.
class DragSelectItems {
  /// Creates the record of the items of the view at [_view].
  DragSelectItems(this._view);

  final BuildContext _view;
  final _indexes = <BuildContext, int>{};
  var _debugIsCheckScheduled = false;

  /// Whether the view has no item.
  bool get isEmpty => _indexes.isEmpty;

  /// Records that [item] was built with [index].
  void add(BuildContext item, int index) {
    _indexes[item] = index;
    assert(_debugScheduleCheck());
  }

  /// Forgets [item].
  void remove(BuildContext item) => _indexes.remove(item);

  /// The index of the last item if [globalPosition] is past it, or of the first
  /// one if it's before it.
  ///
  /// Null if it's elsewhere, such as between two items. Must only be called
  /// when there's no item at [globalPosition].
  int? findEndAt(Offset globalPosition) {
    final visible = _indexes.entries.where((entry) => _isVisible(entry.key));
    if (visible.isEmpty) return null;
    final first = visible.reduce((a, b) => a.value <= b.value ? a : b);
    final last = visible.reduce((a, b) => a.value >= b.value ? a : b);

    // Items go from the first to the last one along the scrollable that has
    // both, whatever else scrolls inside it.
    final scrollablesOfFirst = _scrollablesAround(first.key);
    final scrollable = _scrollablesAround(last.key)
        .where(scrollablesOfFirst.contains)
        .firstOrNull;
    final mainAxis = scrollable?.axisDirection ?? AxisDirection.down;
    final crossAxis = switch (axisDirectionToAxis(mainAxis)) {
      Axis.vertical => textDirectionToAxisDirection(
          Directionality.maybeOf(last.key) ?? TextDirection.ltr,
        ),
      Axis.horizontal => AxisDirection.down,
    };

    // Some items are laid out beyond the visible area. The finger is kept
    // inside it, so that it's never past an item that can't be seen yet.
    var visibleArea = _rectOf(_view);
    if (scrollable != null) {
      visibleArea = visibleArea.intersect(_rectOf(scrollable.context));
    }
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
      return last.value;
    }

    final firstMain = _spanAlong(mainAxis, _rectOf(first.key));
    return _isAtOrPast(firstMain.start, main) ? first.value : null;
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

  /// Whether [item] is shown, instead of hidden by a widget such as
  /// [Offstage], [SliverOffstage] or [IndexedStack], or kept alive after being
  /// scrolled away.
  ///
  /// Only looks inside the view: a whole page can start hidden, just until its
  /// transition begins.
  bool _isVisible(BuildContext item) {
    if (!Visibility.of(item)) return false;

    final viewObject = _view.findRenderObject();
    RenderObject? object = item.findRenderObject();
    while (object != null && object != viewObject) {
      final parentData = object.parentData;
      if (parentData is KeepAliveParentDataMixin && parentData.keptAlive) {
        return false;
      }
      if (object is RenderOffstage && object.offstage) return false;
      if (object is RenderSliverOffstage && object.offstage) return false;
      object = object.parent;
    }
    return true;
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
