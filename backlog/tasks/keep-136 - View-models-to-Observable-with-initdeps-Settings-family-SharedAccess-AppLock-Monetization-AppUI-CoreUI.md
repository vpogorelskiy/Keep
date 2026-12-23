---
id: KEEP-136
title: >-
  View models to @Observable with init(deps:): Settings family, SharedAccess,
  AppLock, Monetization, AppUI, CoreUI
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:27:00Z'
updated_date: '2026-12-23T16:46:00Z'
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

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Pattern: ADR 0074. One PR into `skip`, one commit per phase. Part A doesn't depend on KEEP-134/135; part B starts after both are merged into `skip`.

### Decisions (for approval)
1. **Two parts, one PR.** AC #1 covers all of `ios/Packages`, so the lint check and the last bridges need KEEP-134 and KEEP-135 merged. Part A converts what is only this task's. Where a source is still a publisher, part A reads it with `.updates()` from CombineCompat. Part B merges `origin/skip` and finishes. Rejected: a follow-up task for part B (this PR could merge sooner, but AC #1 would move out of the task).
2. **The allow-list is empty.** iOS-only code converts too (WalletPayments, AppLock, NetworkReachability), and the CombineCompat package is deleted. A SwiftLint custom rule fails on `import Combine`/`CombineCompat`/`OpenCombine*`, `ObservableObject` and `@Published` anywhere in `ios/Packages`, tests included. Rejected: keeping Combine for iOS-only files, which needs a list to maintain.
3. **State is an observed property, events are streams.** Views react to state with `.onChange` (a pending value stays until it is consumed, e.g. the tapped notification, the settings request). One-time events come from `EventBroadcast` and are read in `.task`, only where the reader can't be covered or gone when they are sent.
4. **App lock keeps synchronous delivery.** `AppLockController` calls a state-change handler that `AppLockWindowPresenter` sets. Rejected: `AsyncStream` (the privacy cover could appear a turn late, after the app switcher snapshot); `withObservationTracking` (fires before the value is set and must be re-armed).
5. **`@Injected`:** it goes from `SettingsViewModel`, `SettingsScreen`, `SupportKeepEntry` and `DonationSheet` (supplied by their factories). AppUI's router modifiers keep `@Injected(\.appUIDeps)`: they are not view models and the key is their module's own.
6. **AppUI's `*Holder` objects** (which build a view model once per presentation) become `@Observable` classes held in `@State`, still building lazily.

### Part A
- **Phase 1, core and services:** `TabBarVisibility`, `SettingsNavigationHandler`, `AnalyticsConsentController`, `FeatureTipPreviews`, `AppLockController` with its screens and window presenter, `SupportCardViewModel`, `DonationViewModel`.
- **Phase 2, Settings and SharedAccess:** `SettingsViewModel` (`init(deps:)`, counts and streams read in `.task`; cheap stored values are still read in `init`, so the first frame isn't empty), `SharedAccessViewModel`, `IncomingFileCoordinator`, `IncomingFileHandling` (SharedAccessApi).
- **Phase 3, the other features:** Categories view models (the list, form, deletion and its toast feedback), Export (export and import flow), About, IconPicker, IntroGuide with `IntroGuideStatusProviding`, WalletPayments, DevTools.
- **Phase 4, AppUI and Integration:** `AppRootViewModel`, `DocumentRecoveryViewModel`, `DraftNotificationRouter`, `DocumentOpenCoordinating` and its Integration implementation, the holders, `MainTabView`, `NetworkReachability` and the connectivity bridge.

### Part B (after KEEP-134 and KEEP-135 are in `skip`)
- **Phase 5:** merge `origin/skip`; `ObserveCategoriesUseCase` returns `AsyncStream`; `AppDateFormatter`, `AppCalendar` and CoreUI's `DatePeriodFormatter`/`PeriodCalendar`/`DateSwitcherViewModel` leave Combine; replace every remaining `.updates()` and `AnyPublisher.following` (Integration adapters included); delete CombineCompat (package, workspace, test plans).
- **Phase 6:** the lint rule; ADR 0074 update (decisions 2 to 4 with rejected alternatives), ARCHITECTURE, `ios/AGENTS.md`, `swift-style.md`, `swift-correctness.md`, package READMEs.

## Failure paths
No new error UI; existing alerts, toasts, `Logger` and `trackError` calls stay where they are.
- **A store stream fails:** unchanged, the repository logs it and the screen keeps what it shows.
- **`.task` cancelled mid-load** (new, since loads move from `init` to `.task`): `CancellationError` is caught first, logged at `.info`, no error shown; the next appearance loads again.
- **Long actions** (erase data, seed data, import, export, purchase, share): they stay in their own tasks, not in `.task`, so leaving a screen doesn't cancel them.
- **Events sent while nobody reads** (up-to-date toast, deletion toast, open error): held as state until shown (decision 3).
- **Lock state and privacy cover:** same timing as today (decision 4).

## Tests per AC
Existing behaviour tests stay; publisher doubles become stream stubs.
- **#1:** grep of `ios/Packages` for the forbidden symbols: 0 hits; the lint rule reports a deliberately added `import Combine` (checked once, then removed).
- **#2:** grep for `@Injected` in view models: 0 hits.
- **#3, unit:** `test_all` after part B (the change reaches most packages); `test_package` of the touched packages after each phase. New tests: the app lock handler is called before the state change returns; a view model whose `start()` was cancelled loads on the next call; a pending notification target or settings request is consumed once; reading `sharedAccessValue` and the currency values is invalidated by their changes (they replace `objectWillChange.send()`).
- **#3, UI:** `build_ui_tests`, then the UI suites (open question: PRs into `skip` get no cloud run, so the full suite would run locally).
- **#4:** light and dark screenshots of Settings, Categories, Export/Import, About, Icon picker, Shared access, Apple Pay setup and merchant categories, app lock, Support Keep, intro and recovery, from the start commit and from the finished branch, compared.
- **DoD:** `fastlane build`, `lint`, and `android/scripts/build.sh`.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22 (KEEP-113 go, ADR 0080): Sizes from KEEP-128: AppUI L, Settings/SharedAccess/Categories/CoreUI M, the rest S. Also covers IntroGuide, Help, DevTools and Analytics. Inits that do work (e.g. SettingsViewModel) move it to .task (ADR 0074).

2026-12-23: started from origin/skip (9381a705); skip already had this task file, identical to main's, so nothing was taken from main. KEEP-133 and KEEP-195 are Done. KEEP-119 has no task file; ADR 0057 (KEEP-119) is accepted and the Integration module exists, so it isn't a blocker. KEEP-134 is In Progress and KEEP-135 has a workspace; both overlap with part B. Plan waits for the user's approval.
<!-- SECTION:NOTES:END -->
