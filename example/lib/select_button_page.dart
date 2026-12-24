import 'package:drag_select_grid_view/drag_select_grid_view.dart';
import 'package:material_ui/material_ui.dart';

import 'selectable_item.dart';

/// Selecting starts with a button instead of a long press, so the app can use
/// long presses for something else.
///
/// While selecting, swiping sideways over the items selects them. While not
/// selecting, sideways swipes are left to the app too.
class SelectButtonPage extends StatefulWidget {
  const SelectButtonPage({super.key});

  @override
  State<SelectButtonPage> createState() => _SelectButtonPageState();
}

class _SelectButtonPageState extends State<SelectButtonPage> {
  final controller = DragSelectController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, view) => Scaffold(
        appBar: AppBar(
          title: Text(
            controller.isSelecting
                ? '${controller.selectedIndexes.length} selected'
                : 'Select button',
          ),
          actions: [
            // The back button leaves the selection mode too.
            if (controller.isSelecting)
              TextButton(
                onPressed: controller.clear,
                child: const Text('Cancel'),
              )
            else
              TextButton(
                onPressed: controller.enterSelectionMode,
                child: const Text('Select'),
              ),
          ],
        ),
        body: view,
      ),
      child: DragSelectView(
        controller: controller,
        dragTriggers: const [
          DragSelectTrigger.crossAxis(onlyWhenSelecting: true),
        ],
        child: GridView.builder(
          padding: const EdgeInsets.all(8),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 120,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
          ),
          itemCount: 90,
          // Around the item, a long press also works while selecting.
          itemBuilder: (context, index) => GestureDetector(
            onLongPress: () => showMessage('Long press on $index'),
            child: DragSelectItem(
              index: index,
              builder: (context, isSelected) =>
                  SelectableItem(label: '$index', isSelected: isSelected),
            ),
          ),
        ),
      ),
    );
  }
}
