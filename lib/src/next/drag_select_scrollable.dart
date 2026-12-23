import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A scrollable inside a `DragSelectView`, as auto-scroll sees it: its edges,
/// and whether it can scroll towards them.
///
/// Internal to the package: it must not be exported.
class DragSelectScrollable {
  /// Describes [state], which scrolls `content`.
  DragSelectScrollable(this.state, {required BuildContext content})
      : _content = content;

  /// The scrollable.
  final ScrollableState state;

  /// The item in it, or the scrollable in it that has the item.
  final BuildContext _content;

  /// Whether its content is longer than what fits in it.
  bool get overflows {
    final position = state.position;
    return position.hasContentDimensions &&
        position.maxScrollExtent > position.minScrollExtent;
  }

  /// The edge that [globalPosition] is beyond, or less than [hotspotExtent]
  /// from, or null if there's none.
  ///
  /// Where both hotspots overlap, it's the top or the left one.
  AxisDirection? findEdgeAt(
    Offset globalPosition, {
    required double hotspotExtent,
  }) {
    final area = _findVisibleArea();
    if (area.isEmpty) return null;
    final position = _box.globalToLocal(globalPosition);
    switch (axisDirectionToAxis(state.axisDirection)) {
      case Axis.vertical:
        if (position.dy <= area.top + hotspotExtent) return AxisDirection.up;
        if (position.dy > area.bottom - hotspotExtent) {
          return AxisDirection.down;
        }
      case Axis.horizontal:
        if (position.dx <= area.left + hotspotExtent) return AxisDirection.left;
        if (position.dx > area.right - hotspotExtent) {
          return AxisDirection.right;
        }
    }
    return null;
  }

  /// Whether there's something left to scroll towards [edge].
  bool canScrollTo(AxisDirection edge) {
    final position = state.position;
    if (!position.hasPixels || !position.hasContentDimensions) return false;
    final next = _offsetTowards(edge, 1);
    if ((next - position.pixels) * _signOf(edge) <= precisionErrorTolerance) {
      return false;
    }
    // The physics may hold it before the end.
    final refused = position.physics.applyBoundaryConditions(position, next);
    return refused.abs() <= precisionErrorTolerance;
  }

  /// Scrolls by [distance] towards [edge], but never beyond the end.
  ///
  /// Returns whether it moved.
  bool scrollTo(AxisDirection edge, double distance) {
    final before = state.position.pixels;
    state.position.setPixels(_offsetTowards(edge, distance));
    return state.position.pixels != before;
  }

  /// The closest position to [globalPosition] between both edges.
  Offset keepBetweenEdges(Offset globalPosition) {
    final area = _findVisibleArea();
    if (area.isEmpty) return globalPosition;
    // The end of an area isn't part of it: there's no item exactly there.
    double keep(double position, double start, double end) =>
        position.clamp(start, math.max(start, end - 1));

    final position = _box.globalToLocal(globalPosition);
    return _box.localToGlobal(
      switch (axisDirectionToAxis(state.axisDirection)) {
        Axis.vertical =>
          Offset(position.dx, keep(position.dy, area.top, area.bottom)),
        Axis.horizontal =>
          Offset(keep(position.dx, area.left, area.right), position.dy),
      },
    );
  }

  RenderBox get _box => state.context.findRenderObject()! as RenderBox;

  /// 1 if scrolling towards [edge] increases the scroll offset, or else -1.
  int _signOf(AxisDirection edge) => edge == state.axisDirection ? 1 : -1;

  double _offsetTowards(AxisDirection edge, double distance) {
    final position = state.position;
    return (position.pixels + distance * _signOf(edge))
        .clamp(position.minScrollExtent, position.maxScrollExtent);
  }

  /// The part of the scrollable that nothing outside it cuts off, and no pinned
  /// header inside it covers, from its own top left corner.
  ///
  /// It's empty if no part is visible.
  Rect _findVisibleArea() {
    final box = _box;
    var area = Offset.zero & box.size;

    // Below the scrollable, only what its viewport says about its slivers
    // counts: a clip closer to the item is just the item's shape.
    var object = _content.mounted ? _content.findRenderObject() : null;
    while (object != null && object != box) {
      final parent = object.parent;
      if (object is RenderSliver && parent is RenderAbstractViewport) {
        final clip = parent.describeApproximatePaintClip(object);
        if (clip != null) {
          area = area.intersect(
            MatrixUtils.transformRect(parent.getTransformTo(box), clip),
          );
        }
      }
      object = parent;
    }

    object = box;
    while (object != null) {
      final parent = object.parent;
      final clip = parent?.describeApproximatePaintClip(object);
      if (clip != null) {
        area = area.intersect(
          MatrixUtils.inverseTransformRect(box.getTransformTo(parent), clip),
        );
      }
      object = parent;
    }
    return area;
  }
}
