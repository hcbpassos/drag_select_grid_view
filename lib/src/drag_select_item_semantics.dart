import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Gives an item the long-press action of screen readers, unless its content
/// already has one.
///
/// A [Semantics] around the content would be simpler. But when both have the
/// action, Flutter keeps them apart, and a screen reader stops twice at the
/// item: once at the content, and once at something without a label.
///
/// Internal to the package: it must not be exported.
class DragSelectItemSemantics extends SingleChildRenderObjectWidget {
  /// Gives the action to [child].
  const DragSelectItemSemantics({
    super.key,
    required this.onLongPress,
    required super.child,
  });

  /// Called when a screen reader long-presses the item.
  ///
  /// If null, the item has no such action.
  final VoidCallback? onLongPress;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderItemSemantics(onLongPress);

  @override
  void updateRenderObject(
    BuildContext context,
    // ignore: library_private_types_in_public_api
    _RenderItemSemantics renderObject,
  ) =>
      renderObject.onLongPress = onLongPress;
}

class _RenderItemSemantics extends RenderProxyBox {
  _RenderItemSemantics(this._onLongPress);

  VoidCallback? _onLongPress;
  set onLongPress(VoidCallback? onLongPress) {
    final hadAction = _onLongPress != null;
    _onLongPress = onLongPress;
    if (hadAction != (onLongPress != null)) markNeedsSemanticsUpdate();
  }

  /// Whether the content had the action when it was last looked at.
  var _contentHasAction = false;
  var _isUpdateScheduled = false;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (_onLongPress != null && !_contentHasAction) {
      config.onLongPress = () => _onLongPress?.call();
    }
  }

  /// Flutter calls it after layout, whenever the semantics of the item or of its
  /// content changed. The configuration is described before layout, too early to
  /// know what the content has and how large it is. So a change gets there one
  /// frame later.
  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    super.visitChildrenForSemantics(visitor);
    if (_onLongPress != null && hasSize) _scheduleUpdateIfContentChanged();
  }

  void _scheduleUpdateIfContentChanged() {
    if (_isUpdateScheduled || _findActionInContent() == _contentHasAction) {
      return;
    }
    _isUpdateScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _isUpdateScheduled = false;
      if (!attached || !hasSize) return;
      _contentHasAction = _findActionInContent();
      markNeedsSemanticsUpdate();
    });
  }

  /// Whether something as large as the item, or nearly, gets its long presses.
  ///
  /// At least half of each side counts, to allow for margins.
  bool _findActionInContent() {
    var hasAction = false;
    void visit(RenderObject object) {
      if (hasAction ||
          object is RenderIgnorePointer && object.ignoring ||
          object is RenderAbsorbPointer && object.absorbing) {
        return;
      }
      if (_handlesLongPress(object)) {
        final area = MatrixUtils.transformRect(
          object.getTransformTo(this),
          object.semanticBounds,
        );
        hasAction =
            area.width >= size.width / 2 && area.height >= size.height / 2;
      }
      object.visitChildrenForSemantics(visit);
    }

    super.visitChildrenForSemantics(visit);
    return hasAction;
  }

  static bool _handlesLongPress(RenderObject object) =>
      object is RenderSemanticsGestureHandler && object.onLongPress != null ||
      object is RenderSemanticsAnnotations &&
          object.properties.onLongPress != null;
}
