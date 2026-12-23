import 'package:drag_select_grid_view/drag_select_grid_view.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const MaterialApp(home: SimpleGridPage()));

/// Long-press an item, then drag to select more.
///
/// While selecting, a tap selects or unselects an item, and the back button
/// clears the selection.
class SimpleGridPage extends StatefulWidget {
  const SimpleGridPage({super.key});

  @override
  State<SimpleGridPage> createState() => _SimpleGridPageState();
}

class _SimpleGridPageState extends State<SimpleGridPage> {
  final controller = DragSelectController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // Rebuilds only the title when the selection changes.
        title: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Text(
            controller.isSelecting
                ? '${controller.selectedIndexes.length} selected'
                : 'Simple grid',
          ),
        ),
      ),
      body: DragSelectView(
        controller: controller,
        child: GridView.builder(
          padding: const EdgeInsets.all(8),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 120,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
          ),
          itemCount: 90,
          itemBuilder: (context, index) => DragSelectItem(
            index: index,
            builder: (context, isSelected) => ColoredBox(
              color: isSelected ? Colors.blue.shade900 : Colors.blue,
              child: Center(
                child: Text(
                  '$index',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
