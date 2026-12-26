# From 0.7 to 1.0

In 1.0, you keep your own grid and add the selection to it with `DragSelectView`. `DragSelectGridView` is still there as a shortcut, with other parameters.

There are no deprecated names to help you: your code stops compiling until you change it. For most apps, that's the controller and one widget.

## The common case

Before:

```dart
final controller = DragSelectGridViewController();

DragSelectGridView(
  gridController: controller,
  itemCount: photos.length,
  gridDelegate: gridDelegate,
  itemBuilder: (context, index, selected) =>
      PhotoTile(photos[index], selected),
)

Text('${controller.value.amount} selected')
```

After:

```dart
final controller = DragSelectController();

DragSelectView(
  controller: controller,
  child: GridView.builder(
    itemCount: photos.length,
    gridDelegate: gridDelegate,
    itemBuilder: (context, index) => DragSelectItem(
      index: index,
      builder: (context, isSelected) => PhotoTile(photos[index], isSelected),
    ),
  ),
)

Text('${controller.selectedIndexes.length} selected')
```

Or, with the smallest change:

```dart
DragSelectGridView(
  controller: controller,
  itemCount: photos.length,
  gridDelegate: gridDelegate,
  itemBuilder: (context, index, isSelected) =>
      PhotoTile(photos[index], isSelected),
)
```

## Names

| 0.7 | 1.0 |
|---|---|
| `DragSelectGridView` | `DragSelectView` around your own grid, or `DragSelectGridView` with the parameters below |
| `DragSelectGridView.defaultAutoScrollHotspotHeight` | Gone. The default is still 64. |
| `DragSelectGridViewController()` | `DragSelectController()` |
| `DragSelectGridViewController(Selection({0, 1}))` | `DragSelectController(selectedIndexes: {0, 1})` |
| `controller.value` | `controller.selectedIndexes`, a `Set<int>` |
| `controller.value = Selection({0, 1})` | `controller.selectedIndexes = {0, 1}` |
| `controller.clear()` | The same. It also leaves the selection mode. |
| `Selection` and `Selection.empty()` | A `Set<int>`. To compare two of them, use `setEquals`. |
| `Selection.selectedIndexes` | `controller.selectedIndexes` |
| `Selection.amount` | `controller.selectedIndexes.length` |
| `Selection.isSelecting` | `controller.isSelecting` |
| `SelectableWidgetBuilder` | Gone. Write the function's type: `Widget Function(BuildContext context, int index, bool isSelected)`. |
| `SelectionChangedCallback` | Gone. Write the function's type: `void Function(Set<int> selectedIndexes)`. |

The controller is a `ChangeNotifier` now, and no longer a `ValueNotifier`. `addListener` works as before. Instead of a `ValueListenableBuilder`, use a `ListenableBuilder`.

## Parameters of DragSelectGridView

| 0.7 | 1.0 |
|---|---|
| `gridController`, optional | `controller`, required |
| `triggerSelectionOnTap: true` | `tapBehavior: const DragSelectTap.toggle()` |
| `autoScrollHotspotHeight: 80` | `autoScroll: const DragSelectAutoScroll.steady(hotspotExtent: 80)` |
| `itemBuilder` | The same. It can also return null, to end the grid there. |
| `itemCount`, `gridDelegate`, `padding`, `scrollController`, `scrollDirection`, `reverse`, `physics`, `shrinkWrap`, `impliesAppBarDismissal` | The same |

The other parameters are gone. If you use one of them, switch to `DragSelectView` and set it on your own `GridView.builder`, where it has the same name:

- `primary`
- `findChildIndexCallback`. It finds items by their key, which goes on the `DragSelectItem`.
- `addAutomaticKeepAlives`
- `addRepaintBoundaries`
- `addSemanticIndexes`
- `semanticChildCount`
- `cacheExtent`
- `dragStartBehavior`
- `keyboardDismissBehavior`
- `restorationId`
- `clipBehavior`
- `hitTestBehavior`

## What behaves differently

These change even if your code already compiles:

- **Dragging back restores what was selected before the drag.** In 0.7, it unselected those items.
- **Auto-scroll stops a bit sooner** when the finger leaves the edge or is lifted: it slows down over about 75 pixels, in 0.3 seconds. In 0.7, it went on for about 100 pixels in the same time.
- **While auto-scrolling with the finger beyond the edge**, the drag selects up to the items at that edge. In 0.7, it could also select items that weren't on the screen yet.
- **While auto-scrolling with the finger beside the items**, such as between two columns or on a side margin, the drag selects up to the nearest item of that line. In 0.7, it selected nothing until the finger was on an item.
- **A hotspot of 0 turns auto-scroll off.** In 0.7, the grid still scrolled with the finger beyond its edge.
- **Without a `scrollController`, `DragSelectGridView` behaves like any `GridView`.** In 0.7, it created a controller of its own. Now, on mobile, a vertical grid may use the `PrimaryScrollController` of the page, and it can be dragged even when its items fit on the screen. The `scrollController` property of the widget can be null.
- **An item is only built again when it's selected or unselected**, or when the grid itself is rebuilt. In 0.7, any change of the selection built all the visible items again. If your items show something else about the selection, such as how many are selected, make them listen to the controller.
- **A tap handler around the grid** gets the taps that don't select an item. In 0.7, the grid kept them.

Two things to mind when you wrap your items in `DragSelectItem`:

- A `Hero` goes inside its `builder`, not around it.
- Build an item that's being removed with an animation, as in `AnimatedList.removeItem`, without `DragSelectItem`.

The selection is still made of positions, so set `selectedIndexes`, or call `clear()`, when you remove or move items. And you still dispose the controller yourself.

## Workarounds you can remove

- A listener that trims the selection to a limit: use [`canSelect`](https://github.com/hcbpassos/drag_select_grid_view#limits-and-locked-items).
- Your own selection mode next to the grid's, with two back presses to leave: use [`enterSelectionMode()`](https://github.com/hcbpassos/drag_select_grid_view#a-select-button).
