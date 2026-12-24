import 'package:drag_select_grid_view/drag_select_grid_view.dart';
import 'package:material_ui/material_ui.dart';

import 'selectable_item.dart';

/// [DragSelectGridView], a shortcut for a simple grid.
///
/// Pulling down adds items, even while they all fit on the screen.
class GridViewPage extends StatefulWidget {
  const GridViewPage({super.key});

  @override
  State<GridViewPage> createState() => _GridViewPageState();
}

class _GridViewPageState extends State<GridViewPage> {
  final controller = DragSelectController();
  var itemCount = 6;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> addItems() async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (mounted) setState(() => itemCount += 30);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Text(
            controller.isSelecting
                ? '${controller.selectedIndexes.length} selected'
                : 'Pull down to add items',
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: addItems,
        child: DragSelectGridView(
          controller: controller,
          padding: const EdgeInsets.all(8),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 120,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
          ),
          itemCount: itemCount,
          itemBuilder: (context, index, isSelected) =>
              SelectableItem(label: '$index', isSelected: isSelected),
        ),
      ),
    );
  }
}
