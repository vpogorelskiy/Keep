---
id: KEEP-136
title: >-
  View models to @Observable with init(deps:): Settings family, SharedAccess,
  AppLock, Monetization, AppUI, CoreUI
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:27:00Z'
updated_date: '2026-12-28T11:10:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-133
  - KEEP-119
references:
  - https://github.com/vpogorelskiy/Keep/pull/25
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
- [x] #1 No ObservableObject, @Published or import Combine remains in ios/Packages outside an explicit iOS-only allow-list, and lint fails on a new one
- [x] #2 No feature view model uses @Injected
- [x] #3 Light/dark screenshots of the touched screens are unchanged
- [x] #4 The unit tests of every touched package pass; the full UI suite runs in the nightly after the merge into skip
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [x] #2 Lint reports nothing on the changes (n/a without Swift changes)
- [x] #3 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
- [x] #4 Screen changes: light/dark screenshots are unchanged from the start commit (nothing redesigned); UI tests compile and run in the nightly after the merge
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Pattern: ADR 0074. One PR into `skip`, one commit per phase. KEEP-134 and KEEP-135 are merged into `skip` (this branch is rebased onto it), so the sources they left as publishers are this task's to convert and no temporary `.updates()` bridges are written: the sources convert first, and every view model reads its final stream.

### Decisions (approved 2026-12-24; revision: part A/B collapsed after KEEP-134/135 merged)
1. **One sequence, no bridges.** The remaining publishers are this task's sources (the categories use case, the date formatter, the calendar, CoreUI's date helpers). They convert in phase 1; the view models in phases 2 to 5 read final streams, and the `TODO(KEEP-136)` bridges in the already-converted modules (Favorites, Transactions, Recurring, Overview, Budgets) are replaced in phase 1 together with their source. Rejected: a follow-up task for the tail (AC #1 would move out of the task); temporary `.updates()` bridges from part A (obsoleted by the rebase).
2. **The allow-list is empty.** iOS-only code converts too (WalletPayments, AppLock, NetworkReachability), and the CombineCompat package is deleted. A SwiftLint custom rule fails on `import Combine`/`CombineCompat`/`OpenCombine*`, `ObservableObject` and `@Published` anywhere in `ios/Packages`, tests included. Rejected: keeping Combine for iOS-only files, which needs a list to maintain.
3. **State is an observed property, events are streams.** Views react to state with `.onChange` (a pending value stays until it is consumed, e.g. the tapped notification, the settings request). One-time events come from `EventBroadcast` and are read in `.task`, only where the reader can't be covered or gone when they are sent.
4. **App lock keeps synchronous delivery.** `AppLockController` calls a state-change handler that `AppLockWindowPresenter` sets. Rejected: `AsyncStream` (the privacy cover could appear a turn late, after the app switcher snapshot); `withObservationTracking` (fires before the value is set and must be re-armed).
5. **`@Injected`:** it goes from `SettingsViewModel`, `SettingsScreen`, `SupportKeepEntry` and `DonationSheet` (supplied by their factories). AppUI's router modifiers keep `@Injected(\.appUIDeps)`: they are not view models and the key is their module's own.
6. **AppUI's `*Holder` objects** (which build a view model once per presentation) become `@Observable` classes held in `@State`, still building lazily.

### Phases
- **Phase 1, sources:** `ObserveCategoriesUseCase` returns `AsyncStream`; `AppDateFormatter`, `AppCalendar` and CoreUI's `DatePeriodFormatter`/`PeriodCalendar`/`DateSwitcherViewModel` leave Combine. Each source's bridge readers (the `TODO(KEEP-136)` markers in Favorites, Transactions, Recurring, Overview and Budgets) read the stream with `for await` in the same phase.
- **Phase 2, core and services:** `TabBarVisibility`, `SettingsNavigationHandler`, `AnalyticsConsentController`, `FeatureTipPreviews`, `AppLockController` with its screens and window presenter, `SupportCardViewModel`, `DonationViewModel`.
- **Phase 3, Settings and SharedAccess:** `SettingsViewModel` (`init(deps:)`, counts and streams read in `.task`; cheap stored values are still read in `init`, so the first frame isn't empty), `SharedAccessViewModel`, `IncomingFileCoordinator`, `IncomingFileHandling` (SharedAccessApi).
- **Phase 4, the other features:** Categories view models (the list, form, deletion and its toast feedback), Export (export and import flow), About, IconPicker, IntroGuide with `IntroGuideStatusProviding`, WalletPayments, DevTools, Help, and Analytics' observable object.
- **Phase 5, AppUI and Integration:** `AppRootViewModel`, `DocumentRecoveryViewModel`, `DraftNotificationRouter`, `DocumentOpenCoordinating` and its Integration implementation, the holders, `MainTabView`, `NetworkReachability` and the connectivity bridge; replace every remaining `AnyPublisher.following` (Integration adapters included); delete CombineCompat (package, workspace, test plans).
- **Phase 6, lint and docs:** the lint rule; ADR 0074 update (decisions 2 to 4 with rejected alternatives), ARCHITECTURE, `ios/AGENTS.md`, `swift-style.md`, `swift-correctness.md`, package READMEs.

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
- **#3, unit:** `test_all` after phase 5 (the change reaches most packages); `test_package` of the touched packages after each phase. New tests: the app lock handler is called before the state change returns; a view model whose `start()` was cancelled loads on the next call; a pending notification target or settings request is consumed once; reading `sharedAccessValue` and the currency values is invalidated by their changes (they replace `objectWillChange.send()`).
- **#3, UI:** `build_ui_tests`, then the UI suites of the features whose screens each phase touched — affected suites only (decided 2026-12-24; ADR 0063). PRs into `skip` get no cloud run, so no full local suite.
- **#4:** light and dark screenshots of Settings, Categories, Export/Import, About, Icon picker, Shared access, Apple Pay setup and merchant categories, app lock, Support Keep, intro and recovery, from the start commit and from the finished branch, compared.
- **DoD:** `fastlane build`, `lint`, and `android/scripts/build.sh`.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22 (KEEP-113 go, ADR 0080): Sizes from KEEP-128: AppUI L, Settings/SharedAccess/Categories/CoreUI M, the rest S. Also covers IntroGuide, Help, DevTools and Analytics. Inits that do work (e.g. SettingsViewModel) move it to .task (ADR 0074).

2026-12-23: started from origin/skip (9381a705); skip already had this task file, identical to main's, so nothing was taken from main. KEEP-133 and KEEP-195 are Done. KEEP-119 has no task file; ADR 0057 (KEEP-119) is accepted and the Integration module exists, so it isn't a blocker. KEEP-134 is In Progress and KEEP-135 has a workspace; both overlap with part B. Plan waits for the user's approval.

2026-12-24: rebased onto fresh origin/skip (KEEP-134 #23 and KEEP-135 merged; clean, no conflicts). Both are Done, so the plan's part A/B collapsed: the source conversions moved to phase 1 and no temporary .updates() bridges are written. Plan approved by the user with that revision; AC #3's UI scope decided as affected suites only (ADR 0063), no full local suite.

2026-12-24, phase 1 (sources): ObserveCategoriesUseCase, AppDateFormatter, AppCalendar and CoreUI's DatePeriodFormatter/PeriodCalendar/DateSwitcherViewModel left Combine; the TODO(KEEP-136) bridge readers in Favorites, Transactions, Recurring, Overview and Budgets read the streams. Deviations found while implementing: (1) the switcher's calendar rebase is driven by the owning screen's view model (Transactions' activate(), Overview's observeCalendar), not by a .task on PeriodSwitcherControl — the parent's task has the screen's lifecycle and works without a view. PeriodCalendar lost its changes stream and DatePeriodFormatter its changes publisher; the switcher's title is computed and reads tracked state through the formatter closures, so a format change redraws it with no subscription. (2) Overview's formatRevision and format loop are gone; titles re-render through observation. Month titles read nothing tracked (a month name doesn't depend on the format setting), so a format change no longer redraws them — the old redraw was the formatRevision hack's side effect. (3) AppDateFormatter re-sends the current format on a locale or time-zone change and bumps a tracked formattingRevision that cachedFormatter reads, so views that format redraw then. Categories' and WalletPayments' view models still on ObservableObject bridge with AnyPublisher.following; their TODO markers stay until phase 4. CoreUtilities and CategoriesApi no longer depend on CombineCompat. Verified: fastlane build green; test_package green for CoreUtilities, CoreUI, Categories, Favorites, Recurring, Budgets, Overview, Transactions, WalletPayments, Integration, AppUI and Settings; lint clean. No screen file changed, so no UI suite ran this phase; AC #4's screenshots compare the start commit with the finished branch at the end.

2026-12-24, phase 2 (core and services): TabBarVisibility, SettingsNavigationHandler, AnalyticsConsentController, FeatureTipPreviews, AppLockController with its screens and window presenter, SupportCardViewModel and DonationViewModel (with DonationScreen, SupportCard, SupportKeepEntry) are @Observable or stream-based; MainTabView holds them with @State/plain lets. Details: SettingsNavigationHandler relays through EventBroadcast and MainTabView reads it in a root .task (the root is never covered, decision 3's exception). AppLockController calls a synchronous onStateChange handler from state's didSet, which AppLockWindowPresenter sets (decision 4); the privacy cover timing is unchanged. AnalyticsConsentController got the same synchronous-handler shape for IntroGuideCoordinator (still ObservableObject until phase 4; its steps must leave with the answer, in the same run-loop turn). Per decision 5 the @Injected left SupportKeepEntry and DonationSheet: a \.donationService environment key (AppRootView supplies the registered service, the default is an unavailable one) replaces them; SettingsScreen's and SettingsViewModel's follow in phase 3. CoreUI and Analytics left CombineCompat; CoreUI now depends on CoreUtilities for EventBroadcast (Core→Core is allowed by the module graph and CoreUI is not in the Android build). Verified: build green; test_package green for CoreUI, Analytics, Help, AppLock, Monetization, AppUI, About and IntroGuide; lint clean.

2026-12-24, phase 3 (Settings and SharedAccess): SettingsViewModel is @MainActor @Observable with init(deps:) (Deps protocol, supplied by the views factory; @Injected gone from it and SettingsScreen per decision 5) — cheap stored values in init, the rule and tag counts in start() from the screen's .task, a tracked storageRevision replaces the three objectWillChange.send() calls, and appLock reads the controller live instead of copying it. SharedAccessViewModel is @Observable and reads sync status, connectivity and document availability as streams from start(); the ConnectivityService publisher bridge and its tests are deleted. IncomingFileHandling (SharedAccessApi) carries state instead of publishers (decision 3): pendingUpToDateSpaceName and openError are held until shown, MainTabView reacts with .onChange, and AppRootViewModel reads the coordinator's openError through observation. Integration passes streams (Container+Settings, Container+SharedAccess); SharedAccessPreviewCase serves fixed streams for UI tests. Verified: build green; test_package green for Settings, SharedAccess, Integration and AppUI; lint clean.

Phases 4-5, fixes on the uncommitted work (2026-12-25): test compile errors fixed; regressions fixed with tests (notification tap and incoming file at launch, recovery screen during an action and its stale feedback, category form host, lazy form holders, connectivity repeats, foreground observation). Unit tests: the full run compiled and passed outside 10 failures (AppUI 2, Categories 7, Overview 1); test fixes, then AppUI, Categories and Overview reran green. fastlane lint passes. UI tests are skipped by the user's decision: the nightly after merge covers them (replaces the earlier affected-suites scope for AC #3).

Phase 6 (2026-12-25): check_module_graph.py fails on Combine, CombineCompat and OpenCombine imports, ObservableObject and @Published in every package, Tests included; the two SwiftLint rules also catch attributed, access-level and symbol imports. Checked once with a temporary file holding a deliberately added import (both reported it; file removed). The planned tests are added (app lock handler timing, a cancelled start() loads next time, a pending notification target / settings request consumed once, shared access and currency values invalidate their readers); CoreUITests now depends on TestSupport. Docs: ADR 0074 update, ADR 0076 and 0081, ARCHITECTURE, ios and android AGENTS.md, rules, ios-review-pr skill; no package README mentioned Combine. test_package AppLock, AppUI, Settings, Categories, SharedAccess, CoreUI green; lint checks clean. Still open: AC #4 screenshots, android/scripts/build.sh, review and PR.

2026-12-26: android/scripts/build.sh failed on this branch: AppCalendar and AppDateFormatter (@Observable since phase 1) didn't import Observation. Fixed, and noted in android/AGENTS.md; the build passes, and android/Package.resolved no longer pins OpenCombine. Self-check: phase 1 had also dropped AppCalendar's lock although calendar is documented as readable from any thread (@unchecked Sendable; no off-main reader found today). Lock restored, with a test that a calendar read is still observed. CoreUtilities tests green (64).

2026-12-26, AC #4: 14 screenshot suites (164 images per side) at the start commit 1d0e9b7c and on the branch; the intro guide's one screen is the AnalyticsConsent suite. 141 identical. The other 23: scroll offset in the Settings and App Lock shots (a second run of those two suites gave both offsets on the branch), home and scroll indicator tint, the fixture's last-change clock time, the text cursor, and a sliver of the screen behind a sheet. No visual change from the task. Not captured against Penpot: nothing was redesigned. fastlane build green. AC #3 and DoD #2 stay unchecked: no UI suite was run (user's decision 2026-12-25, left to the nightly after merge); the UI test target compiled with the screenshot runs.

2026-12-28 (user's decision): AppCalendar is @MainActor in place of the restored lock and @unchecked Sendable; every reader was already on the main actor. Its locale and time-zone observers became reader tasks over NotificationCenter.events(named:), cancelled in deinit, since a nonisolated deinit can't read observer tokens. ADR 0044 has the update. test_package CoreUtilities, Settings, Overview, Transactions, AppUI, Integration (830 passed), fastlane build and lint, and the Android build pass.

2026-12-28, review fixes (all 15 Important findings, commits 464df7ca8 and the one after it): no Combine API is left without its import either (SettingsScreen and NoteInputOverlay read NotificationCenter.events(named:) / values(named:) in .task); IntroGuideCoordinator computes its steps from the consent, so AnalyticsConsentController.onConsentChange is gone; MainTabView shows pending values through onPending, which has a test; the missing invalidation, covered-screen, availability and language tests are added; the flaky Overview test waits for its readers; fixed sleeps in CategoriesViewModelTests are replaced; stale docs and ADRs 0016, 0044, 0074 and 0078 corrected. The new tests were checked by breaking the code on purpose in nine places: eight were caught. The ninth showed that AppDateFormatter observed its own formatter cache, so each new format redrew every view that shows a date; the cache is no longer observed, with a test. Not covered by a unit test: MainTabView's incoming-file sheet at launch (incomingFiles.isActive), left to the UI suites.

Checks on the final code: test_package CoreUtilities, Settings, Overview, Transactions, Budgets, AppUI, Integration (928 passed); the other touched packages on 464df7ca8 (1,115 passed over 11 packages); fastlane build and lint, android/scripts/build.sh. The note field was compared in light mode (same place) and looked at in dark. One screenshot run ended in a simulator crash in Apple's accessibility code (AXBinaryMonitor, no app code on the thread), with the old overlay in place.

Review full 2026-12-28: 0 Critical, 15 Important (8 test-gap, 4 comments, 3 project-rule), 12 Advisory; added: lint for Combine API that needs no import (check_module_graph.py, SwiftLint no_combine_api), unit-tests.md lines on invalidation, covered-screen and subscribe-before-send tests, swift-style.md line

2026-12-28 (user's decision): the UI suites run in the nightly after the merge into skip, not in this task. The criterion on tests (was AC #3) and the Definition of Done item on screen changes (was #2) are reworded to say so and are now AC #4 and DoD #4; the screenshots criterion is AC #3. Earlier notes use the old numbers. fastlane build_ui_tests passes on the final code; no UI suite has run.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
The last view models moved to @Observable with init(deps:) and AsyncStream (ADR 0074): Settings, SharedAccess, Categories, Export, About, IconPicker, IntroGuide, WalletPayments, DevTools, Help, AppLock, Monetization, CoreUI, AppUI and Integration. CombineCompat is deleted, and lint fails on Combine, its import-free API, ObservableObject or @Published in any package, tests included. AppCalendar is @MainActor. Verified: fastlane build and lint, android/scripts/build.sh, unit tests of the touched packages, light and dark screenshots unchanged, UI tests compile; full review done and its 15 Important findings fixed. Follow-up: no UI suite has run on this branch; the nightly after the merge runs them all.
<!-- SECTION:FINAL_SUMMARY:END -->
