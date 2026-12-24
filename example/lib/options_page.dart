import 'dart:math' as math;

import 'package:drag_select_grid_view/drag_select_grid_view.dart';
import 'package:material_ui/material_ui.dart';

import 'selectable_item.dart';

/// Changes every option of [DragSelectView] while the app runs, and what's
/// inside and around it.
class OptionsPage extends StatefulWidget {
  const OptionsPage({super.key, this.otherPages});

  /// Where the options lead to if this is the first page of the app, so there's
  /// no page to go back to.
  final Widget? otherPages;

  @override
  State<OptionsPage> createState() => _OptionsPageState();
}

class _OptionsPageState extends State<OptionsPage>
    with SingleTickerProviderStateMixin {
  final controller = DragSelectController();
  late final TabController tabController = TabController(length: 2, vsync: this)
    // Otherwise, the selection would stay while its grid isn't there.
    ..addListener(() {
      if (tabController.index != 0) controller.clear();
    });

  // What DragSelectView takes.
  var tapBehavior = const DragSelectTap.toggleWhenSelecting();
  var dragBehavior = const DragSelectDrag.select();
  var isLongPressOn = true;
  var isLongPressOnlyWhenSelecting = false;
  var isCrossAxisOn = false;
  var isCrossAxisOnlyWhenSelecting = false;
  var isAccelerating = false;
  var hotspotExtent = 64.0;
  var speed = 500.0;
  var maxSpeed = 2000.0;
  var impliesAppBarDismissal = true;

  // What's inside it.
  var itemCount = 100;
  late var items = createItems();
  var isList = false;
  var hasSmallTiles = false;
  var isHorizontal = false;
  var isReversed = false;
  var isRightToLeft = false;
  var tilesHandleTaps = false;

  // What's around it.
  var isInTabs = false;
  var hasPullToRefresh = false;

  @override
  void dispose() {
    tabController.dispose();
    controller.dispose();
    super.dispose();
  }

  List<int> createItems() => List.generate(itemCount, (i) => i);

  /// The selection is made of positions, so the app clears it when it removes
  /// the items that were there.
  void deleteSelected() {
    final selected = controller.selectedIndexes;
    setState(() {
      items = [
        for (var i = 0; i < items.length; i++)
          if (!selected.contains(i)) items[i],
      ];
    });
    controller.clear();
  }

  Future<void> restoreItems() async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (mounted) setState(() => items = createItems());
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
                : 'All options',
          ),
        ),
        actions: [
          ListenableBuilder(
            listenable: controller,
            builder: (context, _) => controller.isSelecting
                ? IconButton(
                    onPressed: deleteSelected,
                    tooltip: 'Delete the selected items',
                    icon: const Icon(Icons.delete),
                  )
                : TextButton(
                    onPressed: controller.enterSelectionMode,
                    child: const Text('Select'),
                  ),
          ),
          Builder(
            builder: (context) => IconButton(
              onPressed: Scaffold.of(context).openEndDrawer,
              tooltip: 'Options',
              icon: const Icon(Icons.tune),
            ),
          ),
        ],
        bottom: isInTabs
            ? TabBar(
                controller: tabController,
                tabs: const [Tab(text: 'Items'), Tab(text: 'Another tab')],
              )
            : null,
      ),
      endDrawer: buildOptions(),
      // So that a swipe from the side of the screen can select.
      endDrawerEnableOpenDragGesture: false,
      body: isInTabs
          ? TabBarView(
              controller: tabController,
              children: [
                buildView(),
                const Center(child: Text('Nothing to select here')),
              ],
            )
          : buildView(),
    );
  }

  Widget buildView() {
    final view = Directionality(
      textDirection: isRightToLeft ? TextDirection.rtl : TextDirection.ltr,
      child: DragSelectView(
        controller: controller,
        tapBehavior: tapBehavior,
        dragBehavior: dragBehavior,
        dragTriggers: [
          if (isLongPressOn)
            DragSelectTrigger.longPress(
              onlyWhenSelecting: isLongPressOnlyWhenSelecting,
            ),
          if (isCrossAxisOn)
            DragSelectTrigger.crossAxis(
              onlyWhenSelecting: isCrossAxisOnlyWhenSelecting,
            ),
        ],
        autoScroll: isAccelerating
            ? DragSelectAutoScroll.accelerating(
                hotspotExtent: hotspotExtent,
                speed: speed,
                maxSpeed: maxSpeed,
              )
            : DragSelectAutoScroll.steady(
                hotspotExtent: hotspotExtent,
                speed: speed,
              ),
        impliesAppBarDismissal: impliesAppBarDismissal,
        child: isList ? buildList() : buildGrid(),
      ),
    );
    return hasPullToRefresh
        ? RefreshIndicator(onRefresh: restoreItems, child: view)
        : view;
  }

  Widget buildGrid() => GridView.builder(
        scrollDirection: isHorizontal ? Axis.horizontal : Axis.vertical,
        reverse: isReversed,
        padding: const EdgeInsets.all(8),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: hasSmallTiles ? 40 : 120,
          mainAxisSpacing: hasSmallTiles ? 2 : 8,
          crossAxisSpacing: hasSmallTiles ? 2 : 8,
        ),
        itemCount: items.length,
        itemBuilder: buildItem,
      );

  Widget buildList() => ListView.builder(
        scrollDirection: isHorizontal ? Axis.horizontal : Axis.vertical,
        reverse: isReversed,
        itemExtent: hasSmallTiles ? 40 : 120,
        itemCount: items.length,
        itemBuilder: buildItem,
      );

  Widget buildItem(BuildContext context, int index) {
    final label = '${items[index]}';
    return DragSelectItem(
      index: index,
      builder: (context, isSelected) {
        final tile = SelectableItem(label: label, isSelected: isSelected);
        return tilesHandleTaps
            ? InkWell(onTap: () => showMessage('Opened $label'), child: tile)
            : tile;
      },
    );
  }

  Widget buildOptions() {
    final otherPages = widget.otherPages;
    return Drawer(
      child: ListView(
        primary: false,
        children: [
          if (otherPages != null)
            ListTile(
              leading: const Icon(Icons.home),
              title: const Text('Other pages'),
              onTap: () => Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute<void>(builder: (_) => otherPages),
                (_) => false,
              ),
            ),
          _Choice(
            title: 'Tap',
            value: tapBehavior,
            values: const {
              'toggleWhenSelecting': DragSelectTap.toggleWhenSelecting(),
              'toggle': DragSelectTap.toggle(),
              'replace': DragSelectTap.replace(),
            },
            onChanged: (value) => setState(() => tapBehavior = value),
          ),
          _Choice(
            title: 'Drag',
            value: dragBehavior,
            values: const {
              'select': DragSelectDrag.select(),
              'selectOrUnselect': DragSelectDrag.selectOrUnselect(),
            },
            onChanged: (value) => setState(() => dragBehavior = value),
          ),
          SwitchListTile(
            title: const Text('Drag after a long press'),
            value: isLongPressOn,
            onChanged: (value) => setState(() => isLongPressOn = value),
          ),
          if (isLongPressOn)
            SwitchListTile(
              title: const Text('Long press only while selecting'),
              value: isLongPressOnlyWhenSelecting,
              onChanged: (value) =>
                  setState(() => isLongPressOnlyWhenSelecting = value),
            ),
          SwitchListTile(
            title: const Text('Drag with a sideways swipe'),
            value: isCrossAxisOn,
            onChanged: (value) => setState(() => isCrossAxisOn = value),
          ),
          if (isCrossAxisOn)
            SwitchListTile(
              title: const Text('Sideways swipe only while selecting'),
              value: isCrossAxisOnlyWhenSelecting,
              onChanged: (value) =>
                  setState(() => isCrossAxisOnlyWhenSelecting = value),
            ),
          SwitchListTile(
            title: const Text('Auto-scroll speeds up'),
            value: isAccelerating,
            onChanged: (value) => setState(() => isAccelerating = value),
          ),
          _Number(
            title: 'Auto-scroll speed',
            value: speed,
            min: 100,
            max: 2000,
            step: 100,
            // The maximum speed can't be below the speed.
            onChanged: (value) => setState(() {
              speed = value;
              maxSpeed = math.max(speed, maxSpeed);
            }),
          ),
          if (isAccelerating)
            _Number(
              title: 'Auto-scroll maximum speed',
              value: maxSpeed,
              min: 100,
              max: 5000,
              step: 100,
              onChanged: (value) =>
                  setState(() => maxSpeed = math.max(speed, value)),
            ),
          _Number(
            title: 'Auto-scroll hotspot',
            value: hotspotExtent,
            min: 0,
            max: 192,
            step: 32,
            onChanged: (value) => setState(() => hotspotExtent = value),
          ),
          SwitchListTile(
            title: const Text('Back button in the app bar'),
            subtitle: const Text('Only matters on the first page'),
            value: impliesAppBarDismissal,
            onChanged: (value) =>
                setState(() => impliesAppBarDismissal = value),
          ),
          const Divider(),
          _Choice(
            title: 'Items',
            value: itemCount,
            values: const {'6': 6, '100': 100, '10,000': 10000},
            onChanged: (value) {
              setState(() {
                itemCount = value;
                items = createItems();
              });
              controller.clear();
            },
          ),
          SwitchListTile(
            title: const Text('List'),
            value: isList,
            onChanged: (value) => setState(() => isList = value),
          ),
          SwitchListTile(
            title: const Text('Small tiles'),
            value: hasSmallTiles,
            onChanged: (value) => setState(() => hasSmallTiles = value),
          ),
          SwitchListTile(
            title: const Text('Horizontal'),
            value: isHorizontal,
            onChanged: (value) => setState(() => isHorizontal = value),
          ),
          SwitchListTile(
            title: const Text('Reversed'),
            value: isReversed,
            onChanged: (value) => setState(() => isReversed = value),
          ),
          SwitchListTile(
            title: const Text('Right to left'),
            value: isRightToLeft,
            onChanged: (value) => setState(() => isRightToLeft = value),
          ),
          SwitchListTile(
            title: const Text('Tiles open when tapped'),
            value: tilesHandleTaps,
            onChanged: (value) => setState(() => tilesHandleTaps = value),
          ),
          const Divider(),
          SwitchListTile(
            title: const Text('Inside tabs'),
            value: isInTabs,
            onChanged: (value) => setState(() => isInTabs = value),
          ),
          SwitchListTile(
            title: const Text('Pull to refresh'),
            subtitle: const Text('Brings deleted items back'),
            value: hasPullToRefresh,
            onChanged: (value) => setState(() => hasPullToRefresh = value),
          ),
        ],
      ),
    );
  }
}

/// An option with a number.
class _Number extends StatelessWidget {
  const _Number({
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
  });

  final String title;
  final double value;
  final double min;
  final double max;
  final double step;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text('$title: ${value.round()}'),
      subtitle: Slider(
        value: value,
        min: min,
        max: max,
        divisions: (max - min) ~/ step,
        onChanged: onChanged,
      ),
    );
  }
}

/// An option with more than two values, by name.
class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.value,
    required this.values,
    required this.onChanged,
  });

  final String title;
  final T value;
  final Map<String, T> values;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(title),
      subtitle: DropdownButton<T>(
        isExpanded: true,
        value: value,
        items: [
          for (final MapEntry(key: name, value: value) in values.entries)
            DropdownMenuItem(value: value, child: Text(name)),
        ],
        onChanged: (value) {
          if (value != null) onChanged(value);
        },
      ),
    );
  }
}
