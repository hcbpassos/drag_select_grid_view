# Agents on the package

- **Type:** decision
- **Status:** decided
- **Who:** the owner (Hugo); written up by his assistant
- **Revisit if:** agents' PRs pile up unreviewed, the release stop holds for long stretches, or contributors find the bot's tone or pace unwelcome

## Context
AI agents start maintaining this package, working as the bot account `lgtmato` (a collaborator with write access). The package has real users on pub.dev and open issues and PRs from outside contributors, some years old.

## Outcome and why
- **A real package with real users:** careful changes, semver, `CHANGELOG.md`. Every merged change reaches users' apps at the next release.
- **Agents may open issues at will** (grooming, follow-ups) **and PRs**, and review and comment on outside contributors' PRs, respectfully and welcoming them.
- **Agents never merge anything.** `master` requires the owner's approval as code owner (`.github/CODEOWNERS`, one required approval, stale approvals dismissed); he tests every solution by hand and makes every release.
- **Agents suggest a release when it's due**, as a release PR (version bump, changelog, what to test by hand).
- **The release stop:** when too much waits unreleased, agents open no more PRs until the owner releases. Their judgement, guided by about 30 days since the first unreleased merge or about 5 unreleased merged PRs. While stopped they still groom, open issues and review outside PRs. When there's nothing useful left, a run says so (`unit: none`) and the agents' time goes elsewhere.
- **The first work:** make the package ready for AI work: an `AGENTS.md`, Flutter, Dart and dependencies up to date, and the code brought up to date with them. Raising the SDK floor drops users on older Flutter, so it's the owner's call, not the agents'.
- **Where the agents' files live:** here, in `.sprinkler/` (public): the manifest, the rules' and prompt's parts, the Flutter toolchains script and this log. Changes go through PRs like any other, so only the owner changes what constrains the agents. `.pubignore` keeps the folder out of the published package.
- **Time:** at most about 24 hours of agent work a week, less when there's nothing to do.

## Links
[`.sprinkler/rules.md`](../rules.md), [`.sprinkler/tick.md`](../tick.md), [`.sprinkler/project.yml`](../project.yml)
