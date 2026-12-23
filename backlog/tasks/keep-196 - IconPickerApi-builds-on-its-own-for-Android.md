---
id: KEEP-196
title: IconPickerApi builds on its own for Android
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-23T09:53:00Z'
updated_date: '2026-12-23T11:00:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-195
references:
  - https://github.com/vpogorelskiy/Keep/pull/18
  - ios/doc/decisions/0076
priority: low
type: bug
project: android
ordinal: 140000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
**Base branch:** `skip` (label `skip-branch`).

### Problem
`skip android build` of `ios/Packages/Features/IconPickerApi` fails every time:
`Core/Icons/Sources/Icons/Presentation/CatalogOrSystemIcon.swift:2:8: error: no such module 'SwiftUI'`.
The failure is older than KEEP-195 (origin/skip at 8f09aa17 fails the same way). Icons builds on its own, and the shell's assembleDebug compiles both packages, so the app isn't affected.

### What is known
- Skip builds a package through a generated mirror (`.build/swiftui-imports-package/<Package>/Package.swift`). It maps `import SwiftUI` to `SkipCompatibilitySwiftUI` (module alias on the SkipFuseUI product) only for that package's own targets. Icons is a dependency there. This is the likely cause, not proven.
- Tried in KEEP-195 without success: declaring the same moduleAliases on SkipFuseUI in Icons' Package.swift.
- CategoriesApi also depends on Icons, through IconPickerApi. It and RecurringApi failed at first and passed on a retry, so build order may matter; compare their graphs with IconPickerApi's.

### How to reproduce
From bash: `source android/scripts/env.sh`, then in `ios/Packages`: `skip android build --plain --package-path Features/IconPickerApi`.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 skip android build of Features/IconPickerApi passes from a clean checkout and on a repeated build
- [ ] #2 The cause is written down in the notes; if it's a Skip bug, it's reported upstream or worked around with a comment that says why
- [ ] #3 The other shared packages and the shell's assembleDebug still build; fastlane build passes
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
### Findings (2026-12-23, from a worktree with no .build)
- Reproduced on the first build: `no such module 'SwiftUI'` compiling Icons.
- Skip's generated mirror (`.build/swiftui-imports-package`) adds `moduleAliases: SwiftUI -> SkipCompatibilitySwiftUI` to the root package's `SkipFuseUI` dependency only. In IconPickerApi's build the alias takes effect: the products hold `SkipCompatibilitySwiftUI.swiftmodule` and no `SwiftUI.swiftmodule`, so Icons, a dependency without the alias, can't `import SwiftUI`.
- CoreUI, CategoriesApi and RecurringApi have the same manifest shape, pass from clean and do build `SwiftUI.swiftmodule`: there the alias has no effect. Why SwiftPM applies it in one graph and not the others is not known.
- Tried (temporary, undone): the same alias in Icons' manifest under `TARGET_OS_ANDROID`: still fails, the Icons compile gets no `-module-alias`.
- Tried (temporary, undone): IconPickerApi without its own `SkipFuseUI` dependency (SwiftUI arrives through Icons): builds from an empty .build and again on a repeat.

### Approach
In `Features/IconPickerApi/Package.swift`, inside the `KEEP_ANDROID` block, drop the direct `SkipFuseUI` product and the `skip-fuse-ui` package; keep `SkipFuse` and `skipstone`. A comment there says why (Skip aliases SwiftUI for the root's `SkipFuseUI` dependency, which hides the module from Icons). No Swift source changes; iOS resolves nothing from that block.

Rejected: alias in Icons' manifest (doesn't work, also tried in KEEP-195); `#if canImport(SkipCompatibilitySwiftUI)` in Icons (ties shared code to Skip's internal module name); building the package only through the shell (leaves AC1 unmet).

### Phases
1. Change the manifest and add the comment. Add one line to `android/AGENTS.md` (the symptom and this cure), so the next package that hits it is quick to fix.
2. Verify (tests per AC), record results in the notes, push, draft PR with `--base skip`.

If the shell's assembleDebug or a dependent package fails without the dependency, stop and come back with options rather than switching approach on my own.

No upstream report is filed: AC2 is met by the commented workaround. An issue on skiptools/skip would be published under the user's GitHub account, so it needs a separate go-ahead.

### Failure paths
Build configuration only, no runtime behaviour: nothing new for the user to see, log or track. What can go wrong: (a) Skip stops bridging or transpiling IconPickerApi's `AnyView` API without the direct dependency: caught by assembleDebug; (b) a Skip update changes how the alias is added: shows as the same build error, and the comment plus AGENTS.md line point at it; (c) an Android build leaves changes in Package.resolved: build through `android/scripts/env.sh`, which restores them, and check `git status`.

### Tests per AC
- AC1: remove IconPickerApi's `.build`, `skip android build` passes twice in a row.
- AC2: notes with the cause (and what is unexplained); manifest comment.
- AC3: `skip android build` of every other package with a `KEEP_ANDROID` block, each from an empty `.build` (stale builds hid or caused failures in KEEP-195); `android/scripts/build.sh` (assembleDebug); `fastlane build`; `fastlane lint`. A package that fails from clean is checked against origin/skip and reported, not fixed here.
<!-- SECTION:PLAN:END -->
