import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Keeps track of the items of a `DragSelectView`, to report mistakes in how
/// they're set up.
///
/// Only used in debug mode. Internal to the package: it must not be exported.
class DragSelectDebugItems {
  /// Creates the record of the items of the view at [_view].
  DragSelectDebugItems(this._view);

  final BuildContext _view;
  final _indexes = <BuildContext, int>{};
  var _isCheckScheduled = false;

  /// Whether the view has no item.
  bool get isEmpty => _indexes.isEmpty;

  /// Records that [item] was built with [index].
  void add(BuildContext item, int index) {
    _indexes[item] = index;

    // Items may swap indexes, so they can only be compared once all of them
    // are built. After the layout, it's also known which ones are kept alive.
    if (_isCheckScheduled) return;
    _isCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isCheckScheduled = false;
      if (_view.mounted) _checkIndexes();
    });
  }

  /// Forgets [item].
  void remove(BuildContext item) => _indexes.remove(item);

  void _checkIndexes() {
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
          item.describeOwnershipChain('One of the items is in'),
        ]);
      }
    }
  }

  /// Whether [item] is shown, instead of hidden by a widget such as [Offstage]
  /// or [IndexedStack], or kept alive after being scrolled away.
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
      object = object.parent;
    }
    return true;
  }
}
