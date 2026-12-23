/// @docImport 'drag_select_controller.dart';
library;

import 'package:flutter/foundation.dart';

/// What a tap on an item does to the selection.
@immutable
final class DragSelectTap {
  /// Selects or unselects the tapped item, but only while
  /// [DragSelectController.isSelecting] is true.
  ///
  /// Otherwise, a tap doesn't touch the selection.
  const DragSelectTap.toggleWhenSelecting()
      : _kind = _TapKind.toggleWhenSelecting;

  /// Selects or unselects the tapped item, so a tap can start a selection.
  const DragSelectTap.toggle() : _kind = _TapKind.toggle;

  /// Selects the tapped item and unselects all others.
  ///
  /// `canSelect` sees an empty selection, so a limit doesn't block the swap. If
  /// it refuses the item, the selection stays as it was.
  const DragSelectTap.replace() : _kind = _TapKind.replace;

  final _TapKind _kind;

  @override
  bool operator ==(Object other) =>
      other is DragSelectTap && other._kind == _kind;

  @override
  int get hashCode => _kind.hashCode;
}

enum _TapKind { toggleWhenSelecting, toggle, replace }
