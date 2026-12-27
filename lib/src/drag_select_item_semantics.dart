import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Gives an item the long-press action of screen readers, unless its content
/// already has one, and keeps the label of the content with the item's actions.
///
/// A [Semantics] around the content would be simpler. But when both have the
/// same action, Flutter keeps them apart, and a screen reader stops twice at
/// the item: once at the content, and once at something without a label.
///
/// Internal to the package: it must not be exported.
class DragSelectItemSemantics extends SingleChildRenderObjectWidget {
  /// Describes the item that has [child].
  const DragSelectItemSemantics({
    super.key,
    required this.handlesTaps,
    required this.onLongPress,
    required super.child,
  });

  /// Whether the item gets the taps, and its content no touches at all.
  ///
  /// Flutter leaves out the actions of the content then, but still keeps apart
  /// what had them. So the item merges its content, if that has a label apart.
  final bool handlesTaps;

  /// Called when a screen reader long-presses the item.
  ///
  /// If null, the item has no such action.
  final VoidCallback? onLongPress;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderItemSemantics(handlesTaps, onLongPress);

  @override
  void updateRenderObject(
    BuildContext context,
    // ignore: library_private_types_in_public_api
    _RenderItemSemantics renderObject,
  ) =>
      renderObject
        ..handlesTaps = handlesTaps
        ..onLongPress = onLongPress;
}

class _RenderItemSemantics extends RenderProxyBox {
  _RenderItemSemantics(this._handlesTaps, this._onLongPress);

  bool _handlesTaps;
  set handlesTaps(bool handlesTaps) {
    if (handlesTaps == _handlesTaps) return;
    _handlesTaps = handlesTaps;
    _updateMerging();
    markNeedsSemanticsUpdate();
  }

  VoidCallback? _onLongPress;
  set onLongPress(VoidCallback? onLongPress) {
    final hadAction = _onLongPress != null;
    _onLongPress = onLongPress;
    if (hadAction != (onLongPress != null)) markNeedsSemanticsUpdate();
  }

  /// Whether the content had the action when it was last looked at.
  var _contentHasAction = false;

  /// Whether the content had a label apart when it was last looked at.
  var _contentHasLabelApart = false;
  var _isUpdateScheduled = false;

  var _isMerging = false;

  /// Starts or stops merging the content, if needed.
  ///
  /// Mark the item for a semantics update after this, never before.
  void _updateMerging() {
    final isMerging = _handlesTaps && _contentHasLabelApart;
    if (isMerging == _isMerging) return;
    _isMerging = isMerging;
    // Flutter fails when what it has of a scroll view starts or stops being
    // merged, so the content starts over.
    child?.clearSemantics();
    // While it merges, the item is a semantics boundary. If something already
    // queued it for an update as one, Flutter before 3.50 fails when it stops
    // being one, unless what's around it is marked before the item is.
    parent?.markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (_isMerging) {
      config
        ..isSemanticBoundary = true
        ..isMergingSemanticsOfDescendants = true
        // Otherwise, a disabled button in the content would disable the item.
        ..isEnabled = true;
    }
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
    if (hasSize) _scheduleUpdateIfContentChanged();
  }

  void _scheduleUpdateIfContentChanged() {
    if (_isUpdateScheduled || !_hasContentChanged()) return;
    _isUpdateScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _isUpdateScheduled = false;
      if (!attached || !hasSize) return;
      if (_onLongPress != null) _contentHasAction = _findActionInContent();
      if (_handlesTaps) _contentHasLabelApart = _findLabelApartInContent();
      _updateMerging();
      markNeedsSemanticsUpdate();
    });
  }

  bool _hasContentChanged() =>
      _onLongPress != null && _findActionInContent() != _contentHasAction ||
      _handlesTaps && _findLabelApartInContent() != _contentHasLabelApart;

  /// Whether the content has a label that Flutter keeps apart from the item's
  /// actions: in something with the same actions, or that's always apart, such
  /// as a card.
  bool _findLabelApartInContent() {
    var hasLabelApart = false;
    void visit(RenderObject object, bool isApart) {
      if (hasLabelApart) return;
      final config = SemanticsConfiguration();
      object.describeSemanticsConfiguration(config);
      final isObjectApart = isApart ||
          config.isSemanticBoundary ||
          config.explicitChildNodes ||
          config.onTap != null ||
          config.onLongPress != null && _onLongPress != null;
      hasLabelApart = isObjectApart &&
          (object is RenderParagraph ||
              config.label.isNotEmpty ||
              config.value.isNotEmpty ||
              config.tooltip.isNotEmpty);
      object.visitChildrenForSemantics((child) => visit(child, isObjectApart));
    }

    super.visitChildrenForSemantics((child) => visit(child, false));
    return hasLabelApart;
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
