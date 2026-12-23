# Setting the selection through the controller ends the drag

- **Type:** decision
- **Status:** decided (expected behaviour for now; the cap's rules are input for the API design pass)
- **Who:** the owner (Hugo), testing [#83](https://github.com/hcbpassos/drag_select_grid_view/pull/83) and [#84](https://github.com/hcbpassos/drag_select_grid_view/pull/84) by hand; written up by his assistant
- **Revisit if:** a user reports it (for example, an app that caps the selection and expects dragging back to unselect), or the API design pass ([#74](https://github.com/hcbpassos/drag_select_grid_view/issues/74)) builds a cap into the grid ([#9](https://github.com/hcbpassos/drag_select_grid_view/issues/9))

## Context
Testing #84 by hand with a 3-item cap done through the controller (#9's workaround: a listener trims the selection), the owner found that once the cap trims the selection, dragging back no longer unselects anything, and dragging sideways only works while the selection stays under the cap.

## Findings
- It's not caused by #83 or #84. `SelectionManager`'s `selectedIndexes` setter calls `endDrag()`, so any selection set through the controller ends the drag in progress. It has done so since [980864f](https://github.com/hcbpassos/drag_select_grid_view/commit/980864f) (2019-09-29). #84 only stops the auto-scroll that used to outlive that drag.
- A cap that keeps the drag going (refusing to add more items while dragging back still unselects) can't be built by an app through the controller. It needs the cap inside the grid.

## Outcome and why
- **Expected behaviour for now:** a selection set through the controller ends the drag. The owner didn't like changing it just for this; if someone else complains, we think of a fix then.
- **For a cap in the grid (#9), when the design pass gets to it:** never drop items the user already selected, for example when the cap is turned on while the selection is already over it. Block new additions until the selection is back under the cap. Unselecting always works.

## Links
[#9](https://github.com/hcbpassos/drag_select_grid_view/issues/9), [#74](https://github.com/hcbpassos/drag_select_grid_view/issues/74), [#82](https://github.com/hcbpassos/drag_select_grid_view/issues/82), [#84](https://github.com/hcbpassos/drag_select_grid_view/pull/84), [2026-12-18-api-design-before-features.md](2026-12-18-api-design-before-features.md)
