---
id: KEEP-132
title: Transactions list under SkipFuseUI on Android with fake repositories
status: To Do
assignee: []
created_date: '2026-12-01T12:26:00Z'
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
