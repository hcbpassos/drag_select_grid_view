## [1.0.2] - 29/12/2026

* Make auto-scroll do a little less work in each frame while an accessibility service is on, when items animate as they're selected ([#136](https://github.com/hcbpassos/drag_select_grid_view/issues/136)).

## [1.0.1] - 28/12/2026

* Fix screen readers stopping twice at an item while selecting, once without its label, when its content has a tap handler or is a `Card`: the item is now one element, with its label and its actions ([#126](https://github.com/hcbpassos/drag_select_grid_view/issues/126)).
* Make auto-scroll smoother with thousands of small items: each frame does less work to find the items and to extend the selection ([#128](https://github.com/hcbpassos/drag_select_grid_view/issues/128)).
* Fix the error of a `DragSelectItem` in the `feedback` of a `Draggable` not saying what to do: give `feedback` the tile itself, without `DragSelectItem` ([#127](https://github.com/hcbpassos/drag_select_grid_view/issues/127)).

## [1.0.0] - 25/12/2026

**Breaking change** if you come from 0.7: the API is new. You keep your own grid, list or scroll view, and add the selection to it with `DragSelectView`. The [migration guide](https://github.com/hcbpassos/drag_select_grid_view/blob/master/MIGRATION.md) has every old name with its replacement, and what behaves differently. All that's new is listed under 1.0.0-dev.1, below.

Since 1.0.0-dev.1, the API is the same:

* Fix a screen reader's long press selecting the item in the middle of the view: it now selects the item the user is on ([#118](https://github.com/hcbpassos/drag_select_grid_view/issues/118)).
* Fix auto-scroll selecting nothing while the finger is still between two columns, or on the margin beside the items: it now selects up to the nearest item of that line ([#119](https://github.com/hcbpassos/drag_select_grid_view/issues/119)).

## [1.0.0-dev.1] - 23/12/2026

A preview of 1.0. Its API is meant to be final, unless trying it shows a problem. Please [tell us](https://github.com/hcbpassos/drag_select_grid_view/issues) what you find.

* **Breaking change.** A new API. `DragSelectView` adds the selection to your own grid, list or scroll view, and `DragSelectController` replaces `DragSelectGridViewController` and `Selection`. `DragSelectGridView` is still there, with other parameters. The [migration guide](https://github.com/hcbpassos/drag_select_grid_view/blob/master/MIGRATION.md) has every old name with its replacement, and what behaves differently.
* Add `DragSelectView` and `DragSelectItem`, which work with slivers, several sections and lists too ([#12](https://github.com/hcbpassos/drag_select_grid_view/issues/12)).
* Add `canSelect`, to limit how many items can be selected or to lock some of them ([#9](https://github.com/hcbpassos/drag_select_grid_view/issues/9)).
* Add `DragSelectController.enterSelectionMode()` and `isSelecting`, for a "Select" button. A single back press leaves the mode and clears the selection ([#32](https://github.com/hcbpassos/drag_select_grid_view/issues/32)).
* Add `DragSelectTap.replace()`: a tap selects the item and unselects all others ([#26](https://github.com/hcbpassos/drag_select_grid_view/issues/26)).
* Add `DragSelectDrag.selectOrUnselect()`: a drag that starts on a selected item unselects ([#43](https://github.com/hcbpassos/drag_select_grid_view/issues/43)).
* Add `DragSelectAutoScroll.accelerating()`: auto-scroll that speeds up. Built on the work of [@ujwalbasnet1](https://github.com/ujwalbasnet1) ([#33](https://github.com/hcbpassos/drag_select_grid_view/pull/33)).
* Add `DragSelectTrigger.crossAxis()`: a sideways swipe selects, without a long press. Built on the work of [@andrzejchm](https://github.com/andrzejchm) ([#41](https://github.com/hcbpassos/drag_select_grid_view/pull/41)).
* Add `onlyWhenSelecting` to both triggers, `DragSelectTrigger.longPress()` and `.crossAxis()`: while not selecting, the gesture is left to your app ([#112](https://github.com/hcbpassos/drag_select_grid_view/issues/112)).
* Add `speed` to both kinds of auto-scroll, and `maxSpeed` to `DragSelectAutoScroll.accelerating()` ([#112](https://github.com/hcbpassos/drag_select_grid_view/issues/112)).
* Dragging back now restores what was selected before the drag, instead of unselecting it ([#94](https://github.com/hcbpassos/drag_select_grid_view/issues/94)).
* Auto-scroll now slows down over about 75 pixels when the finger leaves the edge or is lifted, instead of going on for about 100. From a higher speed, it's up to 150 pixels ([#112](https://github.com/hcbpassos/drag_select_grid_view/issues/112)).
* Fix auto-scroll going the wrong way in a horizontal grid in a right-to-left language ([#109](https://github.com/hcbpassos/drag_select_grid_view/pull/109)).
* Fix Android's predictive back closing the app, instead of clearing the selection, on the first page of an app ([#108](https://github.com/hcbpassos/drag_select_grid_view/pull/108)).
* Fix dragging into empty space in a horizontal or right-to-left grid selecting the wrong items: crossing the gap between two items of a horizontal grid selected everything up to the last item, and dragging past the last item, to the right of a horizontal grid or to the left of a right-to-left one, didn't select up to it ([#91](https://github.com/hcbpassos/drag_select_grid_view/issues/91)).
* The package no longer depends on `collection`.

## [0.7.8] - 20/12/2026

* Fix the back button throwing, and not popping the route, after the grid is removed from the tree while items are selected ([#72](https://github.com/hcbpassos/drag_select_grid_view/issues/72)).
* Declare Flutter 3.24 (Dart 3.5) as the minimum version: since 0.7.0 the package passes `hitTestBehavior` to `GridView.builder`, which older Flutter doesn't have, so 0.7.0 to 0.7.7 don't compile there. On Flutter older than 3.24, use 0.6.2 ([#58](https://github.com/hcbpassos/drag_select_grid_view/issues/58)).
* Fix the `DragSelectGridView` constructor docs, which still described `unselectOnWillPop` (removed in 0.5.0): they now say how a back press clears the selection ([#73](https://github.com/hcbpassos/drag_select_grid_view/issues/73)).
* Fix the grid ignoring a new `gridController` passed when it's rebuilt: it kept following the old controller, and stayed subscribed to it after being removed ([#81](https://github.com/hcbpassos/drag_select_grid_view/issues/81)).
* Fix the grid auto-scrolling on, with nothing being selected, after the drag is ended by setting the selection through the `gridController` (for example, to limit how many items can be selected) or by a back press, while the finger is still in an auto-scroll hotspot ([#82](https://github.com/hcbpassos/drag_select_grid_view/issues/82)).

## [0.7.7] - 27/08/2026

* Silence `cacheExtent` deprecation warnings introduced by Flutter 3.41, restoring the full pub.dev static analysis score. No functional changes.

## [0.7.6] - 16/02/2026

* Fix back button popping the route instead of cancelling selection when the grid is created with a non-empty controller ([#34](https://github.com/hcbpassos/drag_select_grid_view/pull/34)).
* Fix grid not updating when selection is changed programmatically via controller ([#34](https://github.com/hcbpassos/drag_select_grid_view/pull/34)).

## [0.7.5] - 16/02/2026

* Fix auto-scroll stopping when dragging beyond the grid's area ([#5](https://github.com/hcbpassos/drag_select_grid_view/issues/5)).
* Fix drag selection not reaching first items when pointer is above the grid.

## [0.7.4] - 16/02/2026

* Support `ScrollView.scrollDirection` with axis-aware auto-scroll hotspots ([#4](https://github.com/hcbpassos/drag_select_grid_view/issues/4)).

## [0.7.3] - 16/02/2026

* Select last item when dragging to trailing empty space in partial last row ([#1](https://github.com/hcbpassos/drag_select_grid_view/issues/1)).

## [0.7.2] - 16/02/2026

* Fix memory leak when no `ScrollController` is provided.
* Fix auto-scroll hotspot bounds going stale on widget resize.
* Add null safety check for `findRenderObject()`.
* Improve auto-scroll architecture (post-frame callback instead of build side effect).
* Remove incorrect `@immutable` annotation from `AutoScroll`.
* Improve element lookup performance during gestures.

## [0.7.1] - 16/02/2026

* Fix README images not displaying on pub.dev.

## [0.7.0] - 16/02/2026

* **Breaking change**. Drop support for Dart < 3.0.0.
* Bump dependencies (`collection` ^1.18.0, `flutter_lints` ^6.0.0).
* Adopt Dart 3 language features (super parameters, remove unnecessary library directive).
* Add pub.dev topics for discoverability.
* Forward missing `GridView.builder` parameters: `findChildIndexCallback` and `hitTestBehavior`.

## [0.6.2] - 29/08/2023

* Bump Dart SDK constraints.
* Support `LocalHistoryEntry.impliesAppBarDismissal` ([#31](https://github.com/hcbpassos/drag_select_grid_view/issues/31)).
* Fix lack of local history update on controller changes ([#31](https://github.com/hcbpassos/drag_select_grid_view/issues/31)).

## [0.6.1] - 24/07/2022

* Fix format.

## [0.6.0] - 11/06/2022

* **Breaking change**. Drop support for flutter < 3.0.0.
* Fix null aware operator warning ([#28](https://github.com/hcbpassos/drag_select_grid_view/issues/28)).
* Use `flutter_lints`.

## [0.5.1] - 03/05/2021

* Fix pointer ignoring when grid is in selection mode.

## [0.5.0] - 02/05/2021

* Support selection trigger on tap instead of on long-press.
* Add missing `GridView` fields.
* Replace `WillPopScope` widget by adding entry on local-history. This fixes iOS route navigation (swipe left to pop). 
* **Breaking change**. Remove `DragSelectiGridView.unselectOnWillPop`: turn this behavior mandatory. 

## [0.4.0] - 21/03/2021

* Migrate to null safety.

## [0.3.1] - 10/08/2020

* Fix format.

## [0.3.0] - 08/08/2020

* **Breaking change**. Fix the constructor of `Selection`, which now creates a copy of the received `Set`. Consequently, the constructor is no longer constant. To keep `Selection.empty` constant, another constructor has been created: `Selection.empty()`. 
* **Breaking change**. Make `DragSelectGridViewController` extend `ValueNotifier` instead of `ChangeNotifier`. The getter and setter `selection` are now `ValueNotifier`'s default: `value`.
* Support initial selection ([#14](https://github.com/hcbpassos/drag_select_grid_view/issues/14)).

## [0.2.1] - 28/07/2020

*  Fix `DragSelectGridViewController` dispose ([#13](https://github.com/hcbpassos/drag_select_grid_view/issues/13)).

## [0.2.0] - 05/04/2020

* Improve code safety with `assert`s.
* Remove author section from `pubspec.yaml`.

## [0.1.1] - 26/10/2019

* Update authors.

## [0.1.0] - 06/10/2019

* Initial release.
