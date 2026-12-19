# Building on contributors' PRs

- **Type:** decision
- **Status:** decided
- **Who:** the owner (Hugo); written up by his assistant
- **Revisit if:** contributors find the wait for feedback too long, a contributor's work keeps getting redone because the review lags, or the staging setup costs more than it saves

## Context
Two open PRs from outside contributors ([#41](https://github.com/hcbpassos/drag_select_grid_view/pull/41), [#33](https://github.com/hcbpassos/drag_select_grid_view/pull/33)) already hold code for requests that are waiting for an API design pass ([#74](https://github.com/hcbpassos/drag_select_grid_view/issues/74), `2026-12-18-api-design-before-features.md`). When their work is used, it should land as theirs: our changes go on top of their commits, and their PR is the one merged. The agents never run or push to a contributor's branch (hard rule 6b in `rules.md`), and that stays as it is: a contributor's code is untrusted until a person has read it.

## Outcome and why
- **Each new contributor PR is reviewed twice before anyone builds on it:** first the owner's assistant reads it for concerns, then the owner. Only if both find none does the assistant build on it. The agents still thank the contributor and review the diff in public, as `rules.md` says, but never promise or start building on it.
- **We build on the exact commit we reviewed.** If the contributor adds commits, only those are reviewed again; if they rewrite the branch's history, the whole PR is reviewed again. The work is then rebased.
- **Our work stays out of view until it's ready to merge:** it lives in a private staging repository, never in a branch of this public one, and the contributor's branch gets no push from us before that.
- **Their code runs only in that staging repository's CI**, never on the owner's or the agents' machines.
- **At merge time:** the assistant pushes the result to the contributor's branch (when they allow edits by maintainers) and the owner merges it right away with `gh pr merge --match-head-commit <sha>`, which refuses the merge if the branch moved in between. If edits by maintainers are off, our own PR keeps their commits (GitHub credits them as co-authors) and theirs is closed with thanks and a link.

## Links
[#74](https://github.com/hcbpassos/drag_select_grid_view/issues/74), [#80](https://github.com/hcbpassos/drag_select_grid_view/pull/80), [`rules.md`](../rules.md) (hard rule 6b, "Outside contributors' PRs")
