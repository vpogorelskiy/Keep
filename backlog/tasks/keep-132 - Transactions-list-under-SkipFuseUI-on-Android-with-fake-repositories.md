---
id: KEEP-132
title: Transactions list under SkipFuseUI on Android with fake repositories
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:26:00Z'
updated_date: '2026-12-21T15:46:00Z'
labels:
  - android
  - skip
  - skip-branch
  - transactions
milestone: m-8
dependencies:
  - KEEP-129
  - KEEP-128
  - KEEP-120
references:
  - https://github.com/skiptools/skip-ui/blob/main/README.md
  - https://skip.dev/docs/modules/skip-fuse-ui/
  - ios/Packages/Features/Transactions/
type: spike
project: android
ordinal: 9000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 1 (replaces KEEP-113's AC #4). **Base branch:** `skip` (label `skip-branch`).

### Why
The biggest unknown is how much of the SwiftUI layer survives SkipUI (Jetpack Compose, Material 3). Once KEEP-120 is done, features see only repository contracts. That lets this screen run on fake repositories, so it doesn't wait for the Automerge and GRDB builds (KEEP-130, KEEP-131).

### Scope
1. Make the Transactions feature (with CoreUI, Palette, Assets, Icons) build for Android under SkipFuseUI.
2. Run the list on fake repositories with a fixture of realistic data: period header, day sections, rows with catalogue icons, the summary bar, search.
3. The view model follows the KEEP-128 pattern (no Combine) on this branch. OpenCombine is allowed as a stopgap if the port blows up; record which one was used.
4. Note each unsupported API you hit (`.swipeActions`, `.safeAreaInset`, `.presentationDetents`, `.searchable`, `matchedGeometryEffect`, the keyboard safe area) with the workaround used or proposed (`#if os(Android)`, `ComposeView`, a Material component).
5. Check colors (colorsets need the floating-point input method and Universal values) and the PNG catalogue icons.
6. Measure APK size, cold start, scrolling 10k rows on a mid-range emulator profile, and incremental build time.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The transactions list (period header, day sections, rows with catalogue icons, summary bar, search) runs on an Android emulator with fake data
- [ ] #2 The notes list every SkipUI gap hit, with the workaround used or proposed
- [ ] #3 Light/dark Android screenshots next to the iOS ones are in the notes, with a short description of the Material look
- [ ] #4 Palette colors and catalogue icons render correctly, or the fix needed is recorded
- [ ] #5 The notes record APK size, cold start, 10k-row scrolling and incremental build time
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
Status: awaiting the user's approval. No code before it.

## Findings (2026-12-21)
- SkipFuseUI (1.21.0 sources) has no ObservableObject, @StateObject, @ObservedObject or @Published. OpenCombine can stand in for streams, not for view observation: every model the list renders must be @Observable.
- Those models: TransactionsViewModel, CollapseTracker (Transactions), DateSwitcherViewModel and the custom period picker state (CoreUI). Budgets and Overview on iOS use DateSwitcherViewModel too.
- KEEP-133/134 (streams, view models) are To Do, so the repository and use-case streams are still Combine.
- Present in SkipFuseUI: swipeActions, searchable, safeAreaInset, presentationDetents (without selection), onGeometryChange, onScrollGeometryChange, ScrollViewReader, FocusState. Runtime behaviour unverified.
- SF Symbols don't exist on Android, and Apple's licence limits them to Apple platforms.
- 483 catalogue PNGs are git-ignored, merged from ~/.config/keep/icons by scripts/merge_icons.py; the android scripts don't run it.
- There is no Palette package: colors are ColorToken/AppColors in CoreUI (UIKit-based) over Assets colorsets.

## Decisions for the user
- D1 View models go to @Observable on this branch, as the task says. TransactionsViewModel stops importing Combine and reads changes through a small publisher -> AsyncStream adapter in the package; repository contracts stay (KEEP-133). OpenCombine remains only for stream types on Android. iOS code changes: the four models, their views, Budgets and Overview period subscriptions. KEEP-134 shrinks on a go; a no-go drops it with `skip`.
  Rejected: the migration as a separate PR to main first (the AGENTS.md rule for Combine removal), because it changes release-bound iOS screens before the go/no-go; OpenCombine ObservableObject (views would not update).
- D2 Build the real Transactions package with the list only: under KEEP_ANDROID its manifest excludes the Add form, views factory and whatever only they need, with their dependencies. Rejected: copying the list into android/ (measures nothing); porting the whole feature (KEEP-144).
- D3 Icons: the SF Symbols the list uses (about 15, including the split symbol) are replaced on Android by Material Symbols (Apache 2.0). Catalogue PNGs come from the existing merge script, run by the android build scripts, never committed. Rejected: exporting SF Symbols (licence).

## Phases (commit after each)
1. iOS-side migration (D1). Build, tests of CoreUI, Transactions, Budgets, Overview; lint.
2. Android builds of Assets, Icons, CoreUI, Analytics, TransactionsApi and the other *Api packages the list imports: gated manifest block, skip.yml, guards for UIKit (colors, images) that leave the Apple branch unchanged. Skip `main` sync conflicts by keeping edits at the guarded spots.
3. Transactions list builds (D2); android/ app shows it on in-memory fake repositories with a realistic fixture (several currencies, transfers, a split, drafts) and a 10k-row switch.
4. Make it work on the emulator: fix or work around each SkipUI gap, colors, icons.
5. Screenshots, measurements, gap list, android/README.md and AGENTS.md, package READMEs; ADR only if a lasting decision comes out (icon mapping).

Stop rule: if a package or SkipUI blocker would need the list rewritten rather than guarded, stop and report before doing it.

## Failure paths
- No new I/O or user-facing states. Load, search and delete errors keep their current handling and logging.
- Change streams: cancelled with the screen's task (info log, no UI); a reappearing screen reloads and resubscribes.
- Unknown icon id: the existing catalogue placeholder. Missing private icon folder: the merge script warns and only card icons appear; recorded in the README.
- A color asset that fails to load shows magenta, as on iOS.
- An Android build rewriting Package.resolved: the scripts already restore it.

## Tests per AC
- #1: APK on emulator-34-medium_phone; walk period switching, day sections, icons, summary bar collapse, search, swipes; screenshots. Existing TransactionsViewModel tests adapted, plus new ones for the change stream (delivers, debounces, stops on cancel).
- #2: gap table in the notes, each with workaround used or proposed.
- #3: light/dark Android screenshots (adb screencap) next to iOS ones from fastlane screen_screenshots, with the Material description.
- #4: compare colors and icons on those screenshots, light and dark.
- #5: release APK size (and arm64 stripped), cold start (adb am start -W, median of 5), 10k-row scrolling (dumpsys gfxinfo), no-change and one-line incremental build times.
- DoD (iOS unchanged): fastlane build, affected_tests, build_ui_tests, Transactions/Budgets/Overview UI tests covering the period switcher and list, lint. Local only: no CI on skip.

PR: draft with --base skip.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-21: plan approved by the user (D1, D2, D3).
<!-- SECTION:NOTES:END -->
