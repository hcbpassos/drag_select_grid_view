import 'package:flutter/widgets.dart';

import 'drag_select_auto_scroll.dart';
import 'drag_select_controller.dart';
import 'drag_select_drag.dart';
import 'drag_select_item.dart';
import 'drag_select_tap.dart';
import 'drag_select_trigger.dart';
import 'drag_select_view.dart';

/// A grid whose items can be selected by tapping and dragging.
///
/// ```dart
/// DragSelectGridView(
///   controller: controller,
///   itemCount: photos.length,
///   gridDelegate: gridDelegate,
///   itemBuilder: (context, index, isSelected) =>
///       PhotoTile(photos[index], isSelected),
/// )
/// ```
///
/// Prefer a [DragSelectView] around your own [GridView], with each item in a
/// [DragSelectItem]. It selects the same way, and works with everything a
/// [GridView] has, and with lists and slivers too. This widget is a shortcut
/// for a simple grid, and won't get more of the parameters of [GridView] than
/// it has now.
class DragSelectGridView extends StatelessWidget {
  /// Creates a grid that changes the selection of [controller].
  const DragSelectGridView({
    super.key,
    required this.controller,
    this.canSelect,
    this.tapBehavior = const DragSelectTap.toggleWhenSelecting(),
    this.dragBehavior = const DragSelectDrag.select(),
    this.dragTriggers = const [DragSelectTrigger.longPress()],
    this.autoScroll = const DragSelectAutoScroll.steady(),
    this.impliesAppBarDismissal = true,
    this.scrollController,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.physics,
    this.shrinkWrap = false,
    this.padding,
    required this.gridDelegate,
    this.itemCount,
    required this.itemBuilder,
  });

  /// Refer to [DragSelectView.controller].
  final DragSelectController controller;

  /// Refer to [DragSelectView.canSelect].
  final bool Function(int index)? canSelect;

  /// Refer to [DragSelectView.tapBehavior].
  final DragSelectTap tapBehavior;

  /// Refer to [DragSelectView.dragBehavior].
  final DragSelectDrag dragBehavior;

  /// Refer to [DragSelectView.dragTriggers].
  final List<DragSelectTrigger> dragTriggers;

  /// Refer to [DragSelectView.autoScroll].
  final DragSelectAutoScroll autoScroll;

  /// Refer to [DragSelectView.impliesAppBarDismissal].
  final bool impliesAppBarDismissal;

  /// Refer to [ScrollView.controller].
  ///
  /// If null, the grid may use the [PrimaryScrollController] of the page, as
  /// any [GridView] does.
  final ScrollController? scrollController;

  /// Refer to [ScrollView.scrollDirection].
  final Axis scrollDirection;

  /// Refer to [ScrollView.reverse].
  final bool reverse;

  /// Refer to [ScrollView.physics].
  final ScrollPhysics? physics;

  /// Refer to [ScrollView.shrinkWrap].
  final bool shrinkWrap;

  /// Refer to [BoxScrollView.padding].
  final EdgeInsetsGeometry? padding;

  /// Refer to [GridView.gridDelegate].
  final SliverGridDelegate gridDelegate;

  /// How many items there are.
  ///
  /// If null, the grid goes on until [itemBuilder] returns null, or forever.
  final int? itemCount;

  /// Builds the item at `index`, given whether it's selected.
  ///
  /// Returning null ends the grid there, even before [itemCount].
  ///
  /// When the selection changes, it's only called again for the items that got
  /// selected or unselected.
  final Widget? Function(BuildContext context, int index, bool isSelected)
      itemBuilder;

  @override
  Widget build(BuildContext context) => DragSelectView(
        controller: controller,
        canSelect: canSelect,
        tapBehavior: tapBehavior,
        dragBehavior: dragBehavior,
        dragTriggers: dragTriggers,
        autoScroll: autoScroll,
        impliesAppBarDismissal: impliesAppBarDismissal,
        child: GridView.builder(
          controller: scrollController,
          scrollDirection: scrollDirection,
          reverse: reverse,
          physics: physics,
          shrinkWrap: shrinkWrap,
          padding: padding,
          gridDelegate: gridDelegate,
          itemCount: itemCount,
          itemBuilder: _buildItem,
        ),
      );

  Widget? _buildItem(BuildContext context, int index) {
    // The grid has to know now whether it ends here, but the item is only built
    // later. So it's built now, and the item takes it instead of building it
    // again. Only once: after that, what it was built from may have changed.
    var firstBuild = itemBuilder(
      context,
      index,
      controller.selectedIndexes.contains(index),
    );
    if (firstBuild == null) return null;

    return DragSelectItem(
      index: index,
      builder: (context, isSelected) {
        final built = firstBuild;
        firstBuild = null;
        return built ??
            itemBuilder(context, index, isSelected) ??
            // The grid ends here now, and is about to be built again.
            const SizedBox.shrink();
      },
    );
  }
}
