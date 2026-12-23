import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A scrollable inside a `DragSelectView`, as auto-scroll sees it: its edges,
/// and whether it can scroll towards them.
///
/// Internal to the package: it must not be exported.
class DragSelectScrollable {
  /// Describes [state].
  DragSelectScrollable(this.state);

  /// The scrollable.
  final ScrollableState state;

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
    final left = _signOf(edge) > 0
        ? position.maxScrollExtent - position.pixels
        : position.pixels - position.minScrollExtent;
    return left > precisionErrorTolerance;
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

  /// The part of the scrollable that's in sight: nothing outside it cuts it
  /// off, and no header stays over it. From its own top left corner.
  ///
  /// It's empty if no part is in sight.
  Rect _findVisibleArea() {
    final box = _box;
    var area = Offset.zero & box.size;

    final viewport = _findViewportIn(box);
    if (viewport != null) {
      area = area.intersect(
        MatrixUtils.transformRect(
          viewport.getTransformTo(box),
          _findUncoveredArea(viewport),
        ),
      );
    }

    RenderObject object = box;
    for (var parent = object.parent; parent != null; parent = object.parent) {
      final clip = parent.describeApproximatePaintClip(object);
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

/// The viewport of the scrollable at [object], or null if it doesn't scroll
/// slivers, as in a [SingleChildScrollView].
RenderViewportBase? _findViewportIn(RenderObject object) {
  if (object is RenderViewportBase) return object;
  if (object is RenderAbstractViewport) return null;
  RenderViewportBase? viewport;
  object.visitChildren((child) => viewport ??= _findViewportIn(child));
  return viewport;
}

/// The part of [viewport] that no pinned or floating header covers.
///
/// It goes by where the headers are now, instead of adding up what each one
/// covers once pinned: in several [SliverMainAxisGroup]s, they replace each
/// other.
Rect _findUncoveredArea(RenderViewportBase viewport) {
  final headers = _findHeadersIn(viewport)
    ..sort((a, b) => a.start.compareTo(b.start));

  // Headers cover from the edge on, one after the other. One that's further
  // still moves with the content.
  double coveredBy(GrowthDirection growthDirection) {
    var covered = 0.0;
    for (final header in headers) {
      if (header.growthDirection == growthDirection &&
          header.start <= covered + precisionErrorTolerance) {
        covered = math.max(covered, header.end);
      }
    }
    return covered;
  }

  final atStart = coveredBy(GrowthDirection.forward);
  final atEnd = coveredBy(GrowthDirection.reverse);
  final Size(:width, :height) = viewport.size;
  return switch (viewport.axisDirection) {
    AxisDirection.down => Rect.fromLTRB(0, atStart, width, height - atEnd),
    AxisDirection.up => Rect.fromLTRB(0, atEnd, width, height - atStart),
    AxisDirection.right => Rect.fromLTRB(atStart, 0, width - atEnd, height),
    AxisDirection.left => Rect.fromLTRB(atEnd, 0, width - atStart, height),
  };
}

/// Where a header is, from the edge of the viewport where it stays.
///
/// With [GrowthDirection.reverse], which slivers before the center of a
/// [CustomScrollView] have, that's the opposite edge.
typedef _Header = ({
  GrowthDirection growthDirection,
  double start,
  double end,
});

/// The headers in [viewport] that stay, or float over what comes after them.
List<_Header> _findHeadersIn(RenderViewportBase viewport) {
  final headers = <_Header>[];

  void visit(RenderObject object) {
    if (object is! RenderSliver) return;
    // Such as the ones in a SliverMainAxisGroup.
    object.visitChildren(visit);
    final geometry = object.geometry;
    if (geometry == null || !geometry.visible) return;

    final isOverContent =
        geometry.paintExtent > geometry.layoutExtent + precisionErrorTolerance;
    // One that's still shrinking only counts for what will be left of it, so
    // that the edge doesn't move away from the finger as it expands.
    final extent = isOverContent
        ? geometry.paintExtent
        : math.min(geometry.paintExtent, geometry.maxScrollObstructionExtent);
    if (extent == 0) return;

    final growthDirection = object.constraints.growthDirection;
    final rect = MatrixUtils.transformRect(
      object.getTransformTo(viewport),
      object.paintBounds,
    );
    final start = switch (applyGrowthDirectionToAxisDirection(
      viewport.axisDirection,
      growthDirection,
    )) {
      AxisDirection.down => rect.top,
      AxisDirection.up => viewport.size.height - rect.bottom,
      AxisDirection.right => rect.left,
      AxisDirection.left => viewport.size.width - rect.right,
    };
    headers.add(
      (growthDirection: growthDirection, start: start, end: start + extent),
    );
  }

  viewport.visitChildren(visit);
  return headers;
}
