# drag_select_grid_view  
  
[![Pub package](https://img.shields.io/pub/v/drag_select_grid_view.svg)](https://pub.dartlang.org/packages/drag_select_grid_view)
[![CI workflow](https://github.com/hcbpassos/drag_select_grid_view/workflows/CI/badge.svg)](https://github.com/hcbpassos/drag_select_grid_view/actions?workflow=CI)
[![Awesome](https://img.shields.io/badge/Awesome-Flutter-blue.svg?longCache=true&style=flat-square)](https://github.com/Solido/awesome-flutter)
  
Select items by tapping and dragging, in any Flutter grid, list or scroll view.

![Selecting](https://raw.githubusercontent.com/hcbpassos/drag_select_grid_view/master/media/selecting.gif)

This page is about version 1.0. Coming from 0.7? See the [migration guide](https://github.com/hcbpassos/drag_select_grid_view/blob/master/MIGRATION.md), or the [page of 0.7.8](https://pub.dev/packages/drag_select_grid_view/versions/0.7.8).

1.0 is a preview for now, so ask for it by its version:

```sh
flutter pub add drag_select_grid_view:^1.0.0-dev.1
```

## Basic usage

Put a `DragSelectView` around your grid, and a `DragSelectItem` around each item. A `DragSelectController` holds the selection.

```dart
import 'package:drag_select_grid_view/drag_select_grid_view.dart';
// Or package:material_ui/material_ui.dart, if your app uses that package.
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: PhotosPage()));

class PhotosPage extends StatefulWidget {
  const PhotosPage({super.key});

  @override
  State<PhotosPage> createState() => _PhotosPageState();
}

class _PhotosPageState extends State<PhotosPage> {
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
        title: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Text(
            controller.isSelecting
                ? '${controller.selectedIndexes.length} selected'
                : 'Photos',
          ),
        ),
      ),
      body: DragSelectView(
        controller: controller,
        child: GridView.builder(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 120,
          ),
          itemCount: 90,
          itemBuilder: (context, index) => DragSelectItem(
            index: index,
            builder: (context, isSelected) => ColoredBox(
              color: isSelected ? Colors.blue : Colors.grey,
              child: Center(child: Text('$index')),
            ),
          ),
        ),
      ),
    );
  }
}
```

A long press selects an item, and dragging from there selects more. Dragging back restores what was there before. Near an edge, the grid scrolls. While something is selected, a tap selects or unselects an item, and the back button clears the selection.

The grid is your own, so every parameter it has is there for you.

The [example app](https://github.com/hcbpassos/drag_select_grid_view/tree/master/example/lib) has a page for each of the cases below, and one to try all the options. Feel free to copy from it.

## The controller

`DragSelectController` is the only place where the selection lives. Listen to it to update your app bar, and change it whenever you want:

```dart
controller.selectedIndexes; // Which items are selected.
controller.isSelecting; // Whether the user is selecting.
controller.selectedIndexes = {15, 20, 25}; // Selects these, and only these.
controller.clear(); // Unselects everything.
```

![Directly changing selection](https://raw.githubusercontent.com/hcbpassos/drag_select_grid_view/master/media/directly-changing-selection.gif)

- To start with some items selected, use `DragSelectController(selectedIndexes: {0, 1})`.
- Whoever creates the controller disposes it.
- The set you read never changes. To change the selection, set a new one.
- **The selection is made of positions.** If you remove, add or reorder items, it stays on the same positions. So set `selectedIndexes`, or call `clear()`, when you change the list.

## A "Select" button

`enterSelectionMode()` makes `isSelecting` true with nothing selected yet. Unselecting the last item stays in that mode. `clear()` and the back button leave it.

```dart
TextButton(
  onPressed: controller.enterSelectionMode,
  child: const Text('Select'),
)
```

See the [example](https://github.com/hcbpassos/drag_select_grid_view/blob/master/example/lib/select_button_page.dart).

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

It never keeps the user from unselecting, and it never drops what's already selected. It's only asked about taps and drags: a selection that you set yourself is taken as it is. So for a "Select all" with a limit, build the set first and assign it once, as [this example](https://github.com/hcbpassos/drag_select_grid_view/blob/master/example/lib/limit_page.dart) does.

## Sections, slivers and lists

`DragSelectView` works around a `CustomScrollView`, a `ListView` or anything else that has the items. What isn't in a `DragSelectItem`, such as a header, isn't selectable.

The `index` counts from 0 across all the items, so keep counting from one section to the next:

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

See the [example](https://github.com/hcbpassos/drag_select_grid_view/blob/master/example/lib/sections_page.dart), with headers that stay at the top.

- If the grid is inside something else that scrolls, put the `DragSelectView` around the outer one. It only scrolls what's inside it.
- A `Hero` goes inside the `builder` of `DragSelectItem`, not around it.
- Build an item that's being removed with an animation, as in `AnimatedList.removeItem`, without `DragSelectItem`.

## What a tap does

| `tapBehavior` | A tap |
|---|---|
| `DragSelectTap.toggleWhenSelecting()`, the default | Selects or unselects the item, but only while selecting. Otherwise, it's left to your item. |
| `DragSelectTap.toggle()` | Selects or unselects the item, so it can start a selection. |
| `DragSelectTap.replace()` | Selects the item and unselects all others. |

## What a drag does

| `dragBehavior` | A drag |
|---|---|
| `DragSelectDrag.select()`, the default | Selects the items it goes over. |
| `DragSelectDrag.selectOrUnselect()` | Unselects them if it started on a selected item, and selects them otherwise. |

## What starts a drag

`dragTriggers` is a list, so you can have both, one or none:

- `DragSelectTrigger.longPress()`, the default: long-press an item, then drag.
- `DragSelectTrigger.crossAxis()`: swipe across the scroll direction, which is sideways in a grid that scrolls up and down. It selects right away. Swiping along the scroll direction still scrolls.

A drag selects, so either of them can start a selection. With `onlyWhenSelecting: true`, a trigger does nothing while the user isn't selecting, and the gesture is left to your app. Here, a long press starts selecting, and from then on a sideways swipe selects more:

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

If no trigger can start a selection, give the user another way, such as a "Select" button.

Your app may use the same gestures. This is who gets them:
- **Long presses:** put your handler around the `DragSelectItem`, where it always goes first. One around the `DragSelectView` gets none, not even where there's no item. With `onlyWhenSelecting: true`, it gets them while not selecting. To keep all long presses for yourself, for example to reorder the items, leave `longPress()` out.
- **Sideways swipes:** `crossAxis()` goes before what's around the `DragSelectView`. So a `TabBarView` or `PageView` there doesn't turn when the user swipes over the items. It does when they swipe where there's no item. With `onlyWhenSelecting: true`, it also does while not selecting. What's inside the view goes first, such as a `Dismissible` around an item.
- If your app lets the mouse drag to scroll (`dragDevices`), a slanted drag with the mouse scrolls instead of selecting.

## Auto-scroll

Dragging near an edge scrolls, and the selection follows. It needs no `ScrollController`.

- `DragSelectAutoScroll.steady()`, the default, always goes at the same speed.
- `DragSelectAutoScroll.accelerating()` goes faster the longer the finger stays at the edge. It suits long lists.

| Parameter | Default | |
|---|---|---|
| `hotspotExtent` | 64 | How close to the edge the finger has to be. 0 turns auto-scroll off. |
| `speed` | 500 | How fast it scrolls, in logical pixels per second. With `accelerating()`, it's the speed at the start. |
| `maxSpeed` | 2000 | How fast `accelerating()` gets, about 5 seconds after it started. |

```dart
DragSelectView(
  controller: controller,
  autoScroll: const DragSelectAutoScroll.accelerating(
    hotspotExtent: 96,
    maxSpeed: 3000,
  ),
  child: grid,
)
```

When the finger leaves the edge or is lifted, the scroll slows down and stops within a third of a second. The selection follows the finger until it's lifted, and doesn't change after that. Once it's lifted, a touch stops the scroll sooner.

## The back button

While selecting, going back clears the selection and leaves the selection mode. Going back again leaves the page.

- An `AppBar` shows its back button while selecting, even on the first page of the app. To turn that off, set `impliesAppBarDismissal` to false.
- A page with `PopScope(canPop: false)` gets the back press first, and the selection stays. To have it cleared first, make `canPop` true while selecting.
- With tabs that are kept alive, going back on another tab first clears the selection that's out of sight. To avoid it, call `controller.clear()` when the user changes tabs.

## Screen readers

A screen reader's long press selects the item the user is on, whenever a long press can start a drag. A tap works as it does by touch. A long-press handler of your own, around the `DragSelectItem` or inside it, goes first here too.

The package doesn't say which items are selected, because how to say it is up to your app. Add it in the `builder`:

```dart
DragSelectItem(
  index: index,
  builder: (context, isSelected) => Semantics(
    selected: isSelected,
    child: PhotoTile(photos[index], isSelected),
  ),
)
```

## DragSelectGridView

`DragSelectGridView` is a shortcut for a simple grid. It selects the same way and takes the same options:

```dart
DragSelectGridView(
  controller: controller,
  gridDelegate: gridDelegate,
  itemCount: photos.length,
  itemBuilder: (context, index, isSelected) =>
      PhotoTile(photos[index], isSelected),
)
```

It isn't deprecated, but prefer `DragSelectView`. `DragSelectGridView` only has a few of the parameters of `GridView`, and won't get more. With `DragSelectView`, the grid is yours, so you have them all.

## Compatibility

Tested on Flutter 3.50.3 (Dart 3.14.3), the latest stable release as of December 2026; CI runs on the latest stable release. Flutter 3.24 (Dart 3.5) is the oldest version the package supports.

## Running the example

The example needs Flutter 3.47 or later (it uses the `material_ui` package); the package itself doesn't. From a checkout of the [repository](https://github.com/hcbpassos/drag_select_grid_view):

```bash
cd example
flutter create .
flutter run
```

## Thanks ❤️  
  
Once upon a time I asked at [Flutter Study Group](https://flutterstudygroup.com/) how to implement a specific feature that I intended to add to this library. [Simon Lightfoot](https://github.com/slightfoot) offered to help me and effortlessly implemented what eventually became part of this library ([check this gist](https://gist.github.com/slightfoot/a002dd1e031f5f012f810c6d5da14a11)). A big thanks to him.  
  
I took a lot of inspiration from [Aidan Follestad](https://github.com/afollestad)'s Android implementation, [drag-select-recyclerview](https://github.com/afollestad/drag-select-recyclerview). Also a big thanks to him.
