---
id: KEEP-136
title: >-
  View models to @Observable with init(deps:): Settings family, SharedAccess,
  AppLock, Monetization, AppUI, CoreUI
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:27:00Z'
updated_date: '2026-12-23T16:45:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-133
  - KEEP-119
type: chore
project: ios
ordinal: 14000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 2 (batch 3 of 3). **Base branch:** `skip` (label `skip-branch`, since KEEP-194). Wait for KEEP-195, which brings KEEP-133 and KEEP-137 into `skip`.

### Goal
The remaining view models and observable objects follow the KEEP-128 pattern, after which the app has no Combine outside iOS-only code: Settings, Categories, Tags, Export, About, IconPicker, SharedAccess, WalletPayments, AppLock, Monetization, AppUI and the CoreUI helpers.

### Notes
- Includes the `@Injected` in `SettingsScreen` and Monetization's `DonationSheet` (the 2 views KEEP-119 counted).
- WalletPayments (Apple Pay automation) is iOS-only. Convert it for consistency, but it doesn't need to build for Android.
- Finishing this lets a lint check forbid `import Combine`, `ObservableObject` and `@Published` in ios/Packages (allow-list only what stays iOS-only, if anything).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 No ObservableObject, @Published or import Combine remains in ios/Packages outside an explicit iOS-only allow-list, and lint fails on a new one
- [ ] #2 No feature view model uses @Injected
- [ ] #3 The unit tests of every touched package and the full UI suite pass
- [ ] #4 Light/dark screenshots of the touched screens are unchanged
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22 (KEEP-113 go, ADR 0080): Sizes from KEEP-128: AppUI L, Settings/SharedAccess/Categories/CoreUI M, the rest S. Also covers IntroGuide, Help, DevTools and Analytics. Inits that do work (e.g. SettingsViewModel) move it to .task (ADR 0074).
<!-- SECTION:NOTES:END -->
