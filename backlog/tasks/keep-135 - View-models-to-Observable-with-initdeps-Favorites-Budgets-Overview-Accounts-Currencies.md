---
id: KEEP-135
title: >-
  View models to @Observable with init(deps:): Favorites, Budgets, Overview,
  Accounts, Currencies
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:26:00Z'
updated_date: '2026-12-23T20:13:00Z'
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
  - https://github.com/vpogorelskiy/Keep/pull/24
type: chore
project: ios
ordinal: 13000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 2 (batch 2 of 3). **Base branch:** `skip` (label `skip-branch`, since KEEP-194). Wait for KEEP-195, which brings KEEP-133 and KEEP-137 into `skip`.

### Goal
The view models in Favorites, Budgets, Overview, Accounts and Currencies follow the KEEP-128 pattern: `@MainActor @Observable`, dependencies through `init(deps:)` instead of `@Injected`, storage streams consumed with `for await` in `.task`, and no `import Combine`.

### Notes
- Accounts (11 `@Injected` sites) and Favorites (8) carry most of the `@Injected` work. The Deps adapters live in the Integration module (KEEP-119).
- Remove any temporary publisher bridges KEEP-133 left in these packages.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Favorites, Budgets, Overview, Accounts, Currencies and their Api packages contain no ObservableObject, @Published, @Injected in view models, or import Combine
- [x] #2 Their unit tests and the UI suites that cover these screens pass
- [x] #3 Light/dark screenshots of the touched screens are unchanged
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [x] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [x] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [x] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Pattern: ADR 0074 (Tags). One PR into `skip`, one commit per phase.

### Decisions (for approval)
1. **The use cases become streams here:** `ObserveAccountsUseCase`, `ObserveFavoritesUseCase`, `ObserveCurrenciesUseCase` and `ObserveBudgetPlanUseCase` return `AsyncStream`. `CurrenciesStore` and `CurrencyPreferencesStore` move from Combine subjects to `ValueBroadcast` / `EventBroadcast` (AC #1). Unmigrated readers in Transactions and Recurring keep a bridge marked `TODO(KEEP-134)`; categories stay a publisher, read here with `.updates()` marked `TODO(KEEP-136)`, so `import CombineCompat` remains in a few files (`import Combine` doesn't).
2. **Combined streams without swift-async-algorithms** (same choice as KEEP-134): several `for await` loops as child tasks of one `observe()`; currencies + custom rates combined inside the use case; the Budgets 300 ms debounce becomes a cancellable sleeping task, keeping the per-source "drop first, drop equal" filter that stops the reload loop.
3. **KEEP-134 runs in parallel and merges first (recommended).** It touches the same consumers and `monthDataChanges()`, and adds `NotificationCenter.events(named:)` to CoreUtilities. After it merges: `git merge origin/skip`, drop both sets of bridges, use its helper. If it isn't merged when this is implemented, its helper file is copied unchanged.
4. **`@Injected` goes into each view model's Deps**, supplied by the factory's private Deps struct (Currencies' pattern). Integration only changes if a cross-module service is missing.
5. **AppUI builds the account and favorite forms once** (`@State` host view holding the factory result). Today the routers and `AppSheet` build them inside view closures; with `@State` screens, the router's context could point to a different view model than the one on screen, and picker choices would be lost.

### Phases
1. Before any change: light/dark screenshots of the touched screens from the start commit.
2. Streams: use cases, currency stores, `PinAccountCurrenciesUseCase` (stored task), test doubles to `AsyncStreamStub`.
3. Favorites: both view models `@Observable` + `init(deps:)`; `observe()` from `.task`; the form's one-time prefill load stays separate so returning from a picker doesn't overwrite edits; `objectWillChange` goes; `@State` / `@Bindable`; form host in AppUI.
4. Accounts: three view models; `AccountsViewModel` and `AddAccountViewModel` inits stop launching work (`observe()` / `load()` once, from `.task`); UserDefaults changes read through `NotificationCenter.events(named:)`; form host in AppUI.
5. Currencies: two view models; `CurrenciesScreen` moves `onAppear` to `.task`; a cancelled first load retries.
6. Budgets: four view models, `monthDataChanges()` as a stream.
7. Overview: `@Observable` + `init(deps:)`; the load leaves `init` (the screen's `.task` already refreshes); `@State`. Check that a currency or first-weekday change in Settings still updates the screen (today a parent redraw can replace the view model).
8. Docs: ADR 0074 update (KEEP-135), AGENTS/rules/README text that names the old API.

Behaviour change: screen view models read streams only while their screen is visible, and catch up with the current value on return (e.g. the default-account check after a synced deletion). `PinAccountCurrenciesUseCase` stays app-wide.

## Failure paths
- **Store read fails:** unchanged; the repository logs it, streams have no error case, the screen keeps what it shows.
- **`.task` cancelled mid-load** (currencies list, account form, budget editor/picker): `CancellationError` is caught first and logged at `.info`, no error UI; the load runs again on the next `.task`.
- **Currency cache/bundle load, save, delete, reorder failures:** existing errors, logging and `trackError`, unchanged.
- **Data changed while a screen is covered:** the current value arrives on return.
- No new error UI.

## Tests per AC
- **#1:** grep of the five packages and their Api packages for `ObservableObject`, `@Published`, `@StateObject`, `@ObservedObject`, `@Injected` in view models and `import Combine`: 0 hits.
- **#2, unit:** `test_package` of the five packages, Transactions, Recurring, CoreUtilities, Integration, AppUI. Existing behaviour tests stay. New: stores deliver current value then changes; observe loops stop on cancel and restart with the current value; equal re-emissions don't reload the budget month, a burst reloads once; form load runs once across `observe()` restarts; cancelled loads retry and show no error.
- **#2, UI:** `build_ui_tests`, then FavoritesUITests, FavoriteFormUITests, AccountsUITests, CurrenciesUITests, BudgetUITests, OverviewUITests, HomeUITests locally (PRs into `skip` get no cloud run). Needs the user's go-ahead (ADR 0063).
- **#3:** screenshots from the finished branch compared with phase 1: Favorites, Accounts, Currencies, Budget, Overview, Home.
- **DoD:** `fastlane build`, `lint`.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22 (KEEP-113 go, ADR 0080): Sizes from KEEP-128: Accounts M, Budgets M, Currencies M, Favorites M, Overview S. Parent and child VMs with forwarded objectWillChange migrate together.

2026-12-23: started from origin/skip (9381a705); skip already had this task file, identical to main's. KEEP-133 and KEEP-119's module are in. KEEP-134 and KEEP-136 are in progress in parallel workspaces. Plan waits for the user's approval.

2026-12-23: plan approved by the user, with KEEP-134 merging first and the seven UI suites run locally. The user allowed opencode subagents (GLM-5.3) for parallel work.

2026-12-23, deviations from the plan:
- Streams and view models go into one commit (phases 2-7): the use cases' new return types don't compile with the old view models.
- Overview follows its data (transactions, categories, currencies, accounts, default currency, calendar) instead of only refreshing from `.task`. Before, it was refreshed after a sheet closed only because each MainTabView redraw built a new view model that loaded in its init; `@State` ends that. ADR 0074 has the reasoning.
- New in CoreUtilities: `Debouncer` and `AsyncStream.forEachChange`, shared by the Budget month and Overview.
- `NotificationCenter.events(named:)` and its tests are copied unchanged from KEEP-134, which hasn't merged yet (plan, decision 3).

2026-12-23, verification:
- AC #1: grep of the five packages and their Api packages, tests included: no hits.
- AC #2: `test_package` of the five packages, CoreUtilities, Transactions, Recurring, Integration and AppUI: no failures, one skipped (unrelated lemmatizer test). Favorites, Budgets and Overview again after the last edits: 252 passed. UI suites Favorites, FavoriteForm, Accounts, Currencies, Budget, Overview and Home pass. Some runs were killed when several jobs shared the worktree's one simulator; those suites passed when run alone. Other UI suites weren't run.
- AC #3: 86 light/dark captures compared with the start commit: 67 identical, 17 differ only in small areas (home indicator strip, plus a small spot in two that looks like a text cursor), and Edit Budget at the largest text size (light, dark) has the same content scrolled by a few points.
- DoD #2: the task changes no design, so the screenshots were compared with the previous ones, not with Penpot.
- KEEP-121: the account form no longer loses the picked currency (the unskipped picker test passed 3 of 3 runs). KEEP-121 stays open for its other parts.
- The status was still To Do until the PR was opened; the start commit had missed it.

2026-12-23, review fixes (ios-review-pr, full): Favorites: a failed delete or reorder is logged and tracked, and a failed reorder puts the stored order back (the user chose this: no new alert); the favorite form logs and tracks failed save, delete and load; the accounts list tracks a failed delete, the account form tracks a failed first-account check. Tests added for each failure path and for each source Overview and the Budget month follow, and for cancelled loads (budget editor, category picker, Balance card); two Currencies tests wait with waitUntil. Docs: form hosts keep the first pair (the factory can run again), ADR 0074 covered-screen bullet, TODO wording, Debouncer's cancel(). Left as Advisory: Overview keeps clearing the selected donut slice on data changes (documented), stream creation order in Overview.observe(). Review full 2026-12-23: 0 Critical, 9 Important (3 test-gap, 2 comments, 2 silent-failure, 2 project-rule), 14 Advisory; added: none (lint checks only see changed lines; a rule line for the source-by-source reload tests is left to a follow-up).
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
The view models in Favorites, Budgets, Overview, Accounts and Currencies are `@MainActor @Observable` with `init(deps:)`, and read `AsyncStream`s from one `observe()` called in `.task` (ADR 0074). Their use cases and the currency stores return streams; no Combine or `@Injected` is left in these packages.

Also changed: Overview follows its data instead of relying on being rebuilt by `MainTabView`; AppUI builds the account and favorite forms once (`AccountFormHost`, `FavoriteFormHost`); CoreUtilities gained `Debouncer` and `AsyncStream.forEachChange`; the skipped account currency picker UI test runs again.

Verified locally with build, lint, unit tests of ten packages, seven UI suites and a before/after screenshot comparison (details in the notes).

Follow-ups: KEEP-134 (PR #23) merges first; then merge `skip` into this branch and drop the `TODO(KEEP-134)` bridges. The `TODO(KEEP-136)` ones go with KEEP-136. KEEP-121 stays open.
<!-- SECTION:FINAL_SUMMARY:END -->
