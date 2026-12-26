# AGENTS.md

How to build, check and change **drag_select_grid_view**, a Flutter package on
[pub.dev](https://pub.dev/packages/drag_select_grid_view) used in real apps.
What the package does and how it's used is in `README.md`; what changed in each
version is in `CHANGELOG.md`.

## Setup and checks

Work on current stable Flutter (CI uses it), at least Flutter 3.47: the tests and
`example/` use the `material_ui` package, which needs it. Users of the package
don't: `lib/` doesn't use Material. The package was last checked on
Flutter 3.50.4 (Dart 3.14.4). When you check it on a newer stable release, update
that version here and in `README.md`'s "Compatibility". From the repository's root:

```sh
flutter pub get                                   # the package's dependencies
(cd example && flutter pub get)                   # the example app's
dart format --output=none --set-exit-if-changed . # formatting
flutter analyze                                   # lints (flutter_lints)
flutter test                                      # all tests
flutter pub publish --dry-run                     # what pub.dev would get
```

If you changed `example/`, also run `flutter analyze` in `example/`.
All of them must pass after your last change and before every push; never skip
the pre-push hook (`--no-verify`). CI (`.github/workflows/main.yml`) runs
format, analyze (here and in `example/`), test and the publish dry-run on every PR.
Its `minimum-flutter` job also analyzes `lib/` on the oldest Flutter that
`pubspec.yaml` allows, so a newer Flutter API in `lib/` fails there even if
everything passes here.

## Structure

```
lib/drag_select_grid_view.dart   the public API: exports from src/, by name
lib/src/                         one file per public class, and the internal ones:
  drag_select_items.dart         the items a view has built, and where the list starts and ends
  drag_select_scope.dart         what a view tells its items
  drag_select_item_semantics.dart
                                 an item's long press and label, for screen readers
  drag_select_auto_scroller.dart, drag_select_glide.dart, drag_select_scrollable.dart
                                 auto-scroll: when it runs, how it slows down before it
                                 stops, and the edges of what scrolls
  drag_select_back_entries.dart  the back button
  drag_select_swipe_recognizer.dart
                                 the sideways swipe
test/                            the public API: what's exported
test/src/                        a test file per file in lib/src/
example/                         a small app using the package by path (`path: ../`)
example/lib/main.dart            the app: the list of its pages, one file each
example/lib/example.dart         the first page, and the example pub.dev shows
MIGRATION.md                     from 0.7 to 1.0
```

What's internal says so in its dartdoc, and isn't exported. How the API was
designed, and the rules it follows, are in
`.sprinkler/log/2026-12-22-api-design-1-0.md`.

## Conventions

- File names are `snake_case.dart`, one main class per file; a test file is
  named after the file it tests, with `_test` (`drag_select_view.dart` →
  `drag_select_view_test.dart`).
- Test descriptions are double-quoted sentences: `test("Setting the same
  selection does nothing.", ...)`. Widget behaviour is tested with `testWidgets`
  and real gestures. Tests import the package as apps do, and a file of
  `lib/src/` only for something internal.
- `lib/` imports only `dart:` core libraries and Flutter's `widgets`,
  `gestures`, `rendering`, `scheduler` and `foundation` libraries, never Material. Only the tests and
  `example/` use Material, from `package:material_ui/material_ui.dart` (never
  the deprecated `package:flutter/material.dart`).
- Public members have dartdoc comments (`///`); add one to every new one.
- The package prints nothing: no `print` or `debugPrint` in `lib/`. The one
  exception is `DragSelectView`'s warning, in debug mode only, when it's
  long-pressed and has no `DragSelectItem`.
- Every behaviour change has a widget test; every bug fix has a test that fails
  before the fix.
- A change to the public API or to how the package is used updates
  `README.md`, `example/` and the dartdoc in the same PR.

## Changelog and versions

- Every change users can notice gets a line under `## Unreleased` at the top of
  `CHANGELOG.md` (create the heading if it's missing), in the file's style:
  `* Fix ... ([#N](https://github.com/hcbpassos/drag_select_grid_view/issues/N)).`
  Changes users can't notice (tests, CI, docs for contributors) get none.
- Semver: a fix is a patch, a new feature a minor, a breaking change a major.
  A breaking change says `**Breaking change.**` and how to migrate.
- `version:` in `pubspec.yaml` changes only in a release PR.

## What agents never do

- **Never merge a PR before the owner approves it, never release** (no
  version tag, no `flutter pub publish`). The owner, `hcbpassos`, tests every
  PR by hand before approving it and makes every release. An agent merges its
  own PRs once he has approved them, except release PRs and changes to
  `.sprinkler/`, which he merges; never an outside contributor's.
- Three calls are always the owner's, asked in a "Decision for the owner:"
  issue: a breaking change to the public API, raising the SDK floor
  (`environment: sdk` in `pubspec.yaml`), and a new runtime dependency.
- Never run an outside contributor's code (their PR branch, or code from an
  issue or comment): review it from the diff and GitHub's CI.

The agents' full rules, and the project's log of decisions, are in
`.sprinkler/`.
