# Feature requests wait for an API design pass

- **Type:** decision
- **Status:** decided (the approach); the design is in [2026-12-22-api-design-1-0.md](2026-12-22-api-design-1-0.md)
- **Who:** the owner (Hugo); written up by his assistant
- **Revisit if:** the design pass finds no abstraction worth its cost, or a request turns out to be a plain bug

## Context
Four old feature requests were put to the owner in [#74](https://github.com/hcbpassos/drag_select_grid_view/issues/74): a selection limit ([#9](https://github.com/hcbpassos/drag_select_grid_view/issues/9)), a tap that replaces the selection ([#26](https://github.com/hcbpassos/drag_select_grid_view/issues/26)), opting out of the back-button entry ([#32](https://github.com/hcbpassos/drag_select_grid_view/issues/32)), and a drag that deselects ([#43](https://github.com/hcbpassos/drag_select_grid_view/issues/43)). The agents recommended building #32 as an opt-in flag.

Only #9 works today without an API change, through the controller (undo changes over the limit), and roughly: undoing through the controller also ends a drag in progress. #26, #32 and #43 each need a new parameter, or a change to the default behaviour.

## Outcome and why
- **No request is built as its own flag.** Adding a parameter per request ends in a large API of one-off flags. The owner wants an API that scales instead: an abstraction that covers these requests and the next ones, even if the API gets slightly harder to use. It must be pragmatic, with no abstraction for its own sake.
- **First an API design pass, with a Gemini review**, once Gemini is available again. It looks at the four requests together (and other open requests and PRs that touch selection behaviour, such as [#41](https://github.com/hcbpassos/drag_select_grid_view/pull/41) and [#33](https://github.com/hcbpassos/drag_select_grid_view/pull/33)). The owner decides from it.
- **Until then:** agents don't build any of the four, and don't close them.

## Links
[#74](https://github.com/hcbpassos/drag_select_grid_view/issues/74)
