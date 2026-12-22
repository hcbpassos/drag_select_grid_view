import 'package:flutter/foundation.dart';

/// A gesture that starts dragging to select items.
@immutable
final class DragSelectTrigger {
  /// Long-pressing an item, then dragging without lifting the finger.
  const DragSelectTrigger.longPress() : _kind = _TriggerKind.longPress;

  final _TriggerKind _kind;

  @override
  bool operator ==(Object other) =>
      other is DragSelectTrigger && other._kind == _kind;

  @override
  int get hashCode => _kind.hashCode;
}

enum _TriggerKind { longPress }
