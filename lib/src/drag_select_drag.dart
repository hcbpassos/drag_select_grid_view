import 'package:flutter/foundation.dart';

/// What a drag does to the items between where it started and the finger.
///
/// Dragging back restores the items left behind to how they were before the
/// drag.
@immutable
final class DragSelectDrag {
  /// Selects the items, whether or not the drag started on a selected one.
  const DragSelectDrag.select() : _kind = _DragKind.select;

  /// Unselects the items if the drag started on a selected one, and selects
  /// them otherwise.
  const DragSelectDrag.selectOrUnselect() : _kind = _DragKind.selectOrUnselect;

  final _DragKind _kind;

  @override
  bool operator ==(Object other) =>
      other is DragSelectDrag && other._kind == _kind;

  @override
  int get hashCode => _kind.hashCode;
}

enum _DragKind { select, selectOrUnselect }
