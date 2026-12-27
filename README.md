# drag_select_grid_view

[![Pub package](https://img.shields.io/pub/v/drag_select_grid_view.svg)](https://pub.dev/packages/drag_select_grid_view)
[![CI](https://github.com/hcbpassos/drag_select_grid_view/actions/workflows/main.yml/badge.svg?branch=master)](https://github.com/hcbpassos/drag_select_grid_view/actions/workflows/main.yml)

Select items by tapping and dragging, in any Flutter grid, list or scroll view.

![Dragging across sections, with auto-scroll](https://raw.githubusercontent.com/hcbpassos/drag_select_grid_view/master/media/drag-selecting.gif)

- **Works with your own grid.** Wrap a `GridView`, a `ListView` or a `CustomScrollView`, and keep every parameter it has.
- **Scrolls while dragging,** at a steady speed or faster and faster.
- **Your choice of gestures:** long press, sideways swipe and taps.
- **[Limits and locked items](#limits-and-locked-items),** a [selection mode](#a-select-button), and a back button that clears the selection.
- **Horizontal, reversed and right-to-left** layouts, and [screen readers](#screen-readers).

Coming from 0.7? See the [migration guide](https://github.com/hcbpassos/drag_select_grid_view/blob/master/MIGRATION.md).

## Getting started

```sh
flutter pub add drag_select_grid_view
```

Create a controller, which holds the selection, and dispose it with your widget:

```dart
final controller = DragSelectController();
```

Then put a `DragSelectView` around your grid, and a `DragSelectItem` around each item:

```dart
DragSelectView(
  controller: controller,
  child: GridView.builder(
    gridDelegate: gridDelegate,
    itemCount: photos.length,
    itemBuilder: (context, index) => DragSelectItem(
      index: index,
      builder: (context, isSelected) => PhotoTile(photos[index], isSelected),
    ),
  ),
)
```

That's all you need. By default:

- A long press selects an item, and dragging from there selects more. Dragging back undoes it.
- Dragging near an edge scrolls.
- While something is selected, a tap selects or unselects an item.
- The back button clears the selection.

There's a [complete app](https://github.com/hcbpassos/drag_select_grid_view/blob/master/example/lib/example.dart) to copy from, and the [example](https://github.com/hcbpassos/drag_select_grid_view/tree/master/example/lib) has a page for each of the cases below.

## The selection

Read it and change it through the controller, at any time:

```dart
controller.selectedIndexes; // Which items are selected.
controller.isSelecting; // Whether the user is selecting.
controller.selectedIndexes = {15, 20, 25}; // Selects these, and only these.
controller.clear(); // Unselects everything.
```

The controller is a `ChangeNotifier`, so an app bar can follow it:

```dart
ListenableBuilder(
  listenable: controller,
  builder: (context, _) => Text('${controller.selectedIndexes.length} selected'),
)
```

**The selection is made of positions.** If you add, remove or reorder items, the same positions stay selected. So set `selectedIndexes`, or call `clear()`, when you change the list.

## Gestures

| Parameter | Options, the default first |
|---|---|
| `tapBehavior`: what a tap does | `DragSelectTap.toggleWhenSelecting()`: selects or unselects the item, but only while selecting<br>`DragSelectTap.toggle()`: the same, at any time<br>`DragSelectTap.replace()`: selects the item and unselects all others |
| `dragBehavior`: what a drag does | `DragSelectDrag.select()`: selects the items it goes over<br>`DragSelectDrag.selectOrUnselect()`: unselects them if it started on a selected item |
| `dragTriggers`: what starts a drag | `DragSelectTrigger.longPress()`: a long press<br>`DragSelectTrigger.crossAxis()`: a swipe across the scroll direction, which is sideways in a vertical grid |

`dragTriggers` is a list, so you can have both, one or none. With `onlyWhenSelecting: true`, a trigger leaves the gesture to your app until the user is selecting. Here, a long press starts selecting, and from then on a sideways swipe selects more:

```dart
DragSelectView(
  controller: controller,
  dragTriggers: const [
    DragSelectTrigger.longPress(),
    DragSelectTrigger.crossAxis(onlyWhenSelecting: true),
  ],
  child: grid,
)
```

If your app uses the same gestures:

- **Long press:** put your handler around the `DragSelectItem`, where it goes first. One around the `DragSelectView` doesn't get long presses. To keep them all, for example to reorder the items, leave `longPress()` out.
- **Sideways swipe:** with `crossAxis()`, swiping over the items doesn't turn a `TabBarView` or `PageView` around the `DragSelectView`. What's inside goes first, such as a `Dismissible` around an item.

## Auto-scroll

It needs no `ScrollController`. For long lists, make it speed up while the finger stays at the edge:

```dart
DragSelectView(
  controller: controller,
  autoScroll: const DragSelectAutoScroll.accelerating(),
  child: grid,
)
```

| Parameter | Default | |
|---|---|---|
| `hotspotExtent` | 64 | How close to the edge the finger has to be. 0 turns auto-scroll off. |
| `speed` | 500 | How fast it scrolls, in logical pixels per second. With `accelerating()`, it's the speed at the start. |
| `maxSpeed` | 2000 | How fast `accelerating()` gets, in about 5 seconds. |

## A "Select" button

`enterSelectionMode()` makes `isSelecting` true with nothing selected yet. Unselecting the last item stays in that mode. `clear()` and the back button leave it.

```dart
TextButton(
  onPressed: controller.enterSelectionMode,
  child: const Text('Select'),
)
```

## Limits and locked items

`canSelect` says whether an item may be selected. While it runs, `controller.selectedIndexes` is up to date, so a limit is one comparison:

```dart
DragSelectView(
  controller: controller,
  canSelect: (index) =>
      !photos[index].isLocked && controller.selectedIndexes.length < 10,
  child: grid,
)
```

It's only asked when a tap or a drag would select an item. What you set yourself is taken as it is, so a "Select all" has to respect the limit on its own, as [this example](https://github.com/hcbpassos/drag_select_grid_view/blob/master/example/lib/limit_page.dart) does.

## Sections and slivers

Put the `DragSelectView` around the `CustomScrollView`. What isn't in a `DragSelectItem`, such as a header, isn't selectable. The `index` keeps counting from one section to the next:

```dart
DragSelectView(
  controller: controller,
  child: CustomScrollView(
    slivers: [
      const SliverToBoxAdapter(child: Text('January')),
      SliverGrid.builder(
        gridDelegate: gridDelegate,
        itemCount: january.length,
        itemBuilder: (context, i) => DragSelectItem(
          index: i,
          builder: (context, isSelected) => PhotoTile(january[i], isSelected),
        ),
      ),
      const SliverToBoxAdapter(child: Text('February')),
      SliverGrid.builder(
        gridDelegate: gridDelegate,
        itemCount: february.length,
        itemBuilder: (context, i) => DragSelectItem(
          index: january.length + i,
          builder: (context, isSelected) => PhotoTile(february[i], isSelected),
        ),
      ),
    ],
  ),
)
```

## Screen readers

A screen reader can select items with taps and long presses, as by touch. While a tap selects, it reads everything in the `DragSelectItem` as one element. How to say which ones are selected is up to your app, so add it in the `builder`:

```dart
DragSelectItem(
  index: index,
  builder: (context, isSelected) => Semantics(
    selected: isSelected,
    child: PhotoTile(photos[index], isSelected),
  ),
)
```

## Good to know

- **Nested scrolling:** auto-scroll only moves what's inside the `DragSelectView`. If your grid is inside something else that scrolls, put the view around the outer one.
- **`Hero`:** put it inside the `builder` of `DragSelectItem`, not around it.
- **`Draggable`:** its `feedback` is shown outside the `DragSelectView`, so give it the tile itself, without `DragSelectItem`.
- **Removal animations:** while an item is being removed, as in `AnimatedList.removeItem`, build it without `DragSelectItem`.
- **`PopScope(canPop: false)`** on the page gets the back press first, and the selection stays. To have it cleared first, make `canPop` true while selecting.
- **App bar:** an `AppBar` shows a back button while selecting, even on the first page of the app. To turn that off, set `impliesAppBarDismissal` to false.
- **Tabs that are kept alive:** going back on another tab first clears the selection that's out of sight. To avoid it, call `controller.clear()` when the user changes tabs.

The [API docs](https://pub.dev/documentation/drag_select_grid_view/latest/) have the rest.

## DragSelectGridView

A shortcut for a simple grid, with the same options:

```dart
DragSelectGridView(
  controller: controller,
  gridDelegate: gridDelegate,
  itemCount: photos.length,
  itemBuilder: (context, index, isSelected) =>
      PhotoTile(photos[index], isSelected),
)
```

It isn't deprecated, but prefer `DragSelectView`: this one only has a few of the parameters of `GridView`, and won't get more.

## Compatibility

Tested on Flutter 3.50.4 (Dart 3.14.4), the latest stable release as of December 2026; CI runs on the latest stable release. Flutter 3.24 (Dart 3.5) is the oldest version the package supports.

The example needs Flutter 3.47 or later. To run it, from a checkout of the [repository](https://github.com/hcbpassos/drag_select_grid_view):

```sh
cd example
flutter create .
flutter run
```

## Thanks ❤️

To [Simon Lightfoot](https://github.com/slightfoot), who wrote [what this package started from](https://gist.github.com/slightfoot/a002dd1e031f5f012f810c6d5da14a11) when I asked for help at the [Flutter Study Group](https://flutterstudygroup.com/), and to [Aidan Follestad](https://github.com/afollestad), whose [drag-select-recyclerview](https://github.com/afollestad/drag-select-recyclerview) for Android inspired it.
