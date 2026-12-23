import 'package:drag_select_grid_view/drag_select_grid_view.dart';
import 'package:material_ui/material_ui.dart';

import 'selectable_item.dart';

/// One [DragSelectView] around a [CustomScrollView] with several grids.
///
/// The headers aren't selectable, because they aren't in a [DragSelectItem].
class SectionsPage extends StatefulWidget {
  const SectionsPage({super.key});

  @override
  State<SectionsPage> createState() => _SectionsPageState();
}

class _SectionsPageState extends State<SectionsPage> {
  static const months = {
    'January': 14,
    'February': 9,
    'March': 40,
    'April': 3,
    'May': 25,
  };

  final controller = DragSelectController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The index keeps counting from one section to the next, so each one has to
    // know how many items come before it.
    final sections = <Widget>[];
    var itemsBefore = 0;
    for (final MapEntry(key: month, value: itemCount) in months.entries) {
      sections.add(
        _Section(title: month, firstIndex: itemsBefore, itemCount: itemCount),
      );
      itemsBefore += itemCount;
    }

    return Scaffold(
      appBar: AppBar(
        title: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Text(
            controller.isSelecting
                ? '${controller.selectedIndexes.length} selected'
                : 'Sections',
          ),
        ),
      ),
      body: DragSelectView(
        controller: controller,
        child: CustomScrollView(slivers: sections),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.firstIndex,
    required this.itemCount,
  });

  final String title;
  final int firstIndex;
  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(
      slivers: [
        PinnedHeaderSliver(
          child: Container(
            color: Theme.of(context).colorScheme.surface,
            padding: const EdgeInsets.all(16),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(8),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 120,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: itemCount,
            itemBuilder: (context, i) => DragSelectItem(
              index: firstIndex + i,
              builder: (context, isSelected) => SelectableItem(
                label: '$title ${i + 1}',
                isSelected: isSelected,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
