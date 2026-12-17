# drag_select_grid_view's log

Decisions about this package, and explorations that ended without one, so any later session (the owner, his assistant or an agent) can find them instead of redoing them. Explorations matter as much as decisions: they record why something was rejected, so we can tell later whether those reasons still hold.

What goes here: anything about this package that outlives one PR (a convention, an API or SDK-floor choice, a rejected approach, how releases or contributions are handled). What doesn't: day-to-day reasoning, which stays in its issue or PR; anything about the agent box itself or other projects, which the owner keeps elsewhere; and anything personal about users or contributors beyond their public GitHub handle.

Agents propose entries in a PR of their own that changes only `.sprinkler/` (the rules, "Changing your rules"); the owner merges it. The owner and his assistant may commit entries directly.

## Format

One file per topic: `YYYY-MM-DD-short-topic.md` (the date the topic started). Update the same file as the topic evolves, adding dated entries, rather than scattering it. Keep entries short, factual and searchable, and link the issues, PRs and commits they come from (`[#12](https://github.com/hcbpassos/drag_select_grid_view/issues/12)`: GitHub doesn't link a bare `#12` in a file).

```
# Title

- **Type:** decision | exploration | incident
- **Status:** decided | rejected | open | superseded by <file>
- **Who:** the owner, his assistant, an agent (with the issue or PR)
- **Revisit if:** what would make this worth reopening

## Context
## Options considered
## Findings (with data and sources)
## Outcome and why
## Links
```
