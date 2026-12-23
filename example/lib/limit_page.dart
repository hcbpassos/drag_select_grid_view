import 'package:drag_select_grid_view/drag_select_grid_view.dart';
import 'package:material_ui/material_ui.dart';

import 'selectable_item.dart';

/// At most [limit] items can be selected, and some of them never.
class LimitPage extends StatefulWidget {
  const LimitPage({super.key});

  static const itemCount = 90;
  static const limit = 10;

  @override
  State<LimitPage> createState() => _LimitPageState();
}

class _LimitPageState extends State<LimitPage> {
  final controller = DragSelectController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  bool isLocked(int index) => index % 7 == 3;

  bool canSelect(int index) =>
      !isLocked(index) && controller.selectedIndexes.length < LimitPage.limit;

  /// Builds the whole selection first, and sets it once.
  void selectAll() {
    final selection = {...controller.selectedIndexes};
    for (var i = 0; i < LimitPage.itemCount; i++) {
      if (selection.length >= LimitPage.limit) break;
      if (!isLocked(i)) selection.add(i);
    }
    controller.selectedIndexes = selection;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Text(
            controller.isSelecting
                ? '${controller.selectedIndexes.length} of ${LimitPage.limit}'
                : 'Limit and locked items',
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: selectAll,
        tooltip: 'Select all, up to the limit',
        child: const Icon(Icons.select_all),
      ),
      body: DragSelectView(
        controller: controller,
        canSelect: canSelect,
        child: GridView.builder(
          padding: const EdgeInsets.all(8),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 120,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
          ),
          itemCount: LimitPage.itemCount,
          itemBuilder: (context, index) => DragSelectItem(
            index: index,
            builder: (context, isSelected) => SelectableItem(
              label: isLocked(index) ? 'Locked' : '$index',
              isSelected: isSelected,
              color: isLocked(index) ? Colors.grey : Colors.blue,
            ),
          ),
        ),
      ),
    );
  }
}
