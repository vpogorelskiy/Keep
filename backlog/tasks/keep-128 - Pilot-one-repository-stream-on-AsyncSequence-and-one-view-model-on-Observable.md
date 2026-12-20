---
id: KEEP-128
title: >-
  Pilot: one repository stream on AsyncSequence and one view model on
  @Observable
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:25:00Z'
updated_date: '2026-12-20T16:57:00Z'
labels:
  - tech
  - android
  - skip
milestone: m-8
dependencies:
  - KEEP-120
references:
  - ios/AGENTS.md
  - ios/doc/decisions/0039-local-store-sqlite-grdb.md
  - >-
    backlog/tasks/keep-119 -
    Integration-module-as-the-composition-root-AppUI-and-features-see-only-Api-packages-storage-wiring-out-of-features.md
  - https://skip.dev/docs/modules/skip-model/
  - https://github.com/vpogorelskiy/Keep/pull/4
type: spike
project: ios
ordinal: 5000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 1 (replaces KEEP-113's AC #3). **Base branch:** `main`: it is ordinary iOS code, and it's safe on iOS 17.

### Why
Skip Fuse has no Combine. The app has about 155 `AnyPublisher`, 58 `.sink` and 48 `ObservableObject` view models with 266 `@Published`. This pilot sets the pattern and measures the cost before the go/no-go decision.

### Scope
1. Pick one small feature in the plan (e.g. Tags or Currencies).
2. **Stream:** its repository observation goes from `AnyPublisher` to an `AsyncSequence` (GRDB `ValueObservation.values(in:)` or `AsyncStream`), cancelled with the consumer's task. Other callers keep a Combine bridge until the full migration task.
3. **View model:** `@MainActor @Observable final class`, dependencies through `init(deps:)` instead of `@Injected` (KEEP-119 leaves that change to the @Observable migration), subscriptions started in `.task`, no `import Combine`.
4. **Tests:** adapt the view-model tests (no more waiting on `$published`); test cancellation.
5. **Rules:** change "No `@Observable` yet" in `ios/AGENTS.md` (line 69) and the matching rule in `.claude/rules/ios/`. Add an ADR with the rejected alternatives: OpenCombine, and SkipModel's `ObservableObject` (publishers limited to `Failure == Never`).
6. **Estimate:** in the notes, count streams, sinks and view models per package, with an effort estimate for the rest.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 One repository observation is exposed as an AsyncSequence, and a test shows it stops when the consumer's task is cancelled
- [x] #2 One view model is @Observable, gets its dependencies through init(deps:) and does not import Combine; its tests pass
- [x] #3 ios/AGENTS.md and the relevant rule describe the new view-model and stream pattern; an ADR records it with the rejected alternatives
- [x] #4 The notes estimate the remaining migration per package (streams, sinks, view models)
- [x] #5 fastlane build, test_all and lint are green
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
Pilot feature: **Tags** (one repository observation, two small view models, deps already through init(deps:)). Rejected: Currencies (two stores with three publishers and larger view models; more work for the same pattern).

### Phase 1: stream
- `TagRepository.tagUsagePublisher` -> `func tagUsageUpdates() -> AsyncStream<[TagUsage]>`; `ObserveTagsUseCase.execute()` returns the same type. Each call makes a new stream: current value first, then changes, `.bufferingNewest(1)`.
- `ObservedQuery` gets `updates()`, fed by its existing subject and released in `onTermination`. This keeps "reload() returns after the value is published". The Combine inside SQLiteStore stays until KEEP-133.
  - Rejected: GRDB `ValueObservation.values(in:)` (loses that reload guarantee, changes what the repository observes); `subject.values` (still a Combine type at the API).
- Settings' tag count is the only other caller: Integration bridges the stream to `AnyPublisher` with a small internal helper (task cancelled with the subscription), removed by KEEP-133.

### Phase 2: view models
- `TagsListViewModel` and `TagsPickerViewModel`: `@MainActor @Observable final class`, no `import Combine`. `start()` + `AnyCancellable` becomes `func observeTags() async` (a `for await` loop), run from `.task`; a reappearing view subscribes again and gets the current value.
- Views: `@StateObject` -> `@State`. Measured with Xcode 27.2 (macOS test program, view rendered 5 times): a model that is the property's default value is created once (`@State` is a lazy macro now), a model passed through the view's `init`, as our factories do, is created 5 times and SwiftUI keeps the first. So "view model inits only store and bind" is a requirement of the pattern (goes into the ADR and the rule); an init that must do real work means creating the model in `.task`.
- Private bookkeeping that no view reads (e.g. `confirmedDeletion`) is `@ObservationIgnored`.
- Both view models are migrated (AC #2 asks for one): they share the use case, so migrating only one leaves the other consuming the stream from an ObservableObject.

### Phase 3: rules, ADR, estimate
- ADR 0074: AsyncStream + @Observable. Rejected: OpenCombine; SkipModel's ObservableObject (publishers limited to Failure == Never); `some AsyncSequence<Element, Never>` (needs iOS 18); the two alternatives in phase 1.
- `ios/AGENTS.md` (Swift rules), `swift-style.md` (State, example) and `swift-correctness.md` (state ownership): new and migrated view models use @Observable; the rest stay ObservableObject until KEEP-134 to 136.
- Notes: streams, sinks, view models and @Injected view models per package, with an effort estimate. Tags needs no @Injected -> init(deps:) conversion, so that cost is estimated separately from the other packages.

## Failure paths
- Database read fails: ObservedQuery logs it (`Logger.error`) and publishes nothing; the list keeps what it shows (unchanged behavior). The stream has no error case.
- Consumer cancelled (screen closed): the loop ends and the subscription is released; routine, no log, no UI.
- Create / rename / delete errors: existing alerts, logging and trackError, untouched.
- No new UI.

## Tests per AC
- #1: SQLiteStore `TagRepositorySQLiteImplTests`: current value and later writes arrive; cancelling the consuming task ends the loop and nothing arrives after it. Integration test for the bridge: values arrive, cancelling the subscription cancels the stream.
- #2: both Tags view-model test files adapted (`waitUntil` on properties); new tests: cancelling `observeTags()` terminates the stub stream and later values don't change the view model; observing again picks up the current list. `grep "import Combine"` in the two view models finds nothing.
- #3: review of the rule and ADR diff.
- #4: table in the notes.
- #5: `fastlane build`, `test_all`, `lint`; also `build_ui_tests`, the Tags UI tests and `cloud_tests` (two screens change their state ownership). No visual change, so no new screenshots.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-20: plan approved by the user, including both Tags view models, the measured @State result and @ObservationIgnored for private bookkeeping.

## Estimate of the remaining migration (AC #4, 2026-12-20, after Tags)

Counted in `Sources` per package, by line matches: **streams** = lines with `AnyPublisher<`; **sinks** = `.sink`, `.assign`, `weakAssign`; **VMs** = `ObservableObject` classes (some are services or stores, not view models); **@Injected** = in the files of those classes; **tests** = test files that import Combine. Size is relative to the pilot: S = about one Tags (2 VMs, 1 stream, 2 test files), M = 2 to 3 times, L = 4 to 6, XL = more.

| Package (Api included) | Streams | Sinks | VMs | @Published | @Injected | Tests | Size | Task |
|---|---|---|---|---|---|---|---|---|
| CoreDomain | 13 | 0 | 0 | 0 | 0 | 0 | M | 133 |
| SQLiteStore | 14 | 4 | 0 | 0 | 0 | 14 | L | 133 |
| StorageApi | 3 | 0 | 0 | 0 | 0 | 0 | S | 133 |
| AutomergeStore | 3 | 0 | 0 | 0 | 0 | 2 | M | 133 |
| CoreUtilities | 2 | 3 | 2 | 2 | 0 | 2 | S | 133 / 136 |
| Integration | 18 | 3 | 1 | 2 | 0 | 5 | M | 133 |
| Transactions | 9 | 15 | 6 | 23 | 23 | 17 | XL | 134 |
| Recurring | 11 | 7 | 3 | 31 | 0 | 8 | L | 134 |
| VoiceInput | 0 | 0 | 1 | 5 | 0 | 0 | S | 134 |
| Accounts | 2 | 6 | 3 | 18 | 11 | 5 | M | 135 |
| Budgets | 3 | 5 | 4 | 15 | 1 | 3 | M | 135 |
| Currencies | 8 | 3 | 2 | 11 | 0 | 4 | M | 135 |
| Favorites | 2 | 5 | 2 | 13 | 8 | 4 | M | 135 |
| Overview | 0 | 1 | 1 | 12 | 3 | 1 | S | 135 |
| AppUI | 6 | 5 | 8 | 12 | 3 | 3 | L | 136 |
| Categories | 4 | 2 | 4 | 19 | 0 | 5 | M | 136 |
| SharedAccess | 10 | 3 | 2 | 12 | 0 | 3 | M | 136 |
| Settings | 4 | 2 | 1 | 12 | 3 | 5 | M | 136 |
| CoreUI | 4 | 2 | 5 | 8 | 0 | 1 | M | 136 |
| WalletPayments | 2 | 4 | 2 | 4 | 0 | 2 | S | 136 |
| Export | 0 | 0 | 2 | 27 | 0 | 2 | S | 136 |
| IntroGuide | 2 | 2 | 2 | 2 | 0 | 1 | S | 136 |
| DevTools | 2 | 0 | 3 | 22 | 0 | 1 | S | 136 |
| Monetization | 0 | 0 | 2 | 6 | 0 | 0 | S | 136 |
| AppLock | 0 | 1 | 1 | 5 | 0 | 0 | S | 136 |
| IconPicker, Help, Analytics | 0 | 0 | 3 | 8 | 0 | 0 | S | 136 |
| **Total** | **122** | **73** | **60** | **269** | **52** | **88** | | |

What the pilot cost: 19 existing files plus 3 new ones for one stream and two VMs. The view models and views were mechanical. Most of the work was in test doubles and tests (reading a stream needs a task and a teardown), so test count predicts effort better than VM count.

What Tags did not exercise, so the sizes above are less certain there:
- **`@Injected` → `init(deps:)`**: 52 sites, 34 of them in Transactions and Accounts. Tags already had Deps.
- **Combined streams** (`CombineLatest`, `merge`, `debounce`, `switchToLatest`): Transactions, Budgets, Recurring, Currencies, WalletPayments and SQLiteStore's hydration service. AsyncSequence has no built-in equivalent; decide early between swift-async-algorithms and several `.task`s.
- **Forwarded `objectWillChange`**: AddTransactionSheetViewModel, TransactionsViewModel, RecurringRuleFormViewModel, AddFavoriteViewModel, SettingsViewModel. Goes away with `@Observable`, but a parent and its children must migrate together.
- **VM inits that do work**: each must move it to `.task` (ADR 0074), e.g. SettingsViewModel subscribes in its init.

For the follow-up tasks:
- KEEP-133 proposes GRDB `ValueObservation.values(in:)` for everything. That loses "a write is published when the repository method returns", so `ObservedQuery` should keep its own value and `AsyncStream` (ADR 0074). `observePage` / `observeSummary` already use ValueObservation and can move to `values(in:)`.
- KEEP-136 doesn't name IntroGuide, Help, DevTools or Analytics, but its AC #1 covers them.
- CoreUtilities declares its own `AsyncPublisher` and `Publisher.values`, the same names as Combine's. Its `values` has no caller, so KEEP-133 can delete both; first check that the two `AsyncPublisher(…)` uses (ApplePaySetupViewModel, LocalStoreHydrationService) mean Combine's.
- `AsyncStreamStub` (TestSupport) is the stream double for all later test migrations. `AnyPublisher.following` (Integration) is the temporary bridge.

## Progress

- 2026-12-20: phases 1 and 2 were built and committed together: the use case's new return type doesn't compile with the old view models. `fastlane build`, `test_package packages:Tags,SQLiteStore,Integration,Settings` (532 passed, 0 failed) and `lint` are green.
- Deviation: `AnyPublisher.following` carries a `swiftlint:disable:next trailing_closure`; `handleEvents` takes several optional closures, so the label says which one is meant.
- AC #2, "does not import Combine": true for both Tags view models and for the whole Tags and TagsApi packages.

- 2026-12-20: `test_all` 2,880 passed, 0 failed; `build_ui_tests` green; 6 Tags UI tests passed (list and rename, new and undo, delete used, search and add, empty state, picker).

- 2026-12-20: the 2 remaining Tags UI tests ran too (rename onto an existing tag, picker close). `cloud_tests` got no Xcode Cloud run: the lane finds no open PR for the branch although PR #4 is open (PR numbers restarted at #1, the last cloud run was for PR #109, so Xcode Cloud may still point at the old repository; not confirmed). Waiting for the user's decision on running AppIntentsUITests and AppLaunchUITests locally.

- 2026-12-20: merged `main` (KEEP-125: tools 6.0, Factory 3) into the branch and tested the result locally: `build`, `lint` and `build_ui_tests` green, all 8 Tags UI tests passed. `test_all`: 2,880 passed, 3 skipped, 1 failed (`ContinuousUptimeClockTests.testIncludesTimeAsleep`, AppLock). Before the merge `test_all` had no failures (AC #5).
- That failure comes from the dev Mac's clocks, not from this change: measured outside the app, `CLOCK_MONOTONIC` sits a constant 6.1 s behind the raw uptime, and the test's tolerance (500 ppm of uptime) was 4.2 s after 2 h 20 min. The user decided against a follow-up task.
- AppIntentsUITests and AppLaunchUITests: 11 passed, before the merge of `main`; not rerun after it.
- `cloud_tests` gave no result (see above), so the user approved local runs in its place.
- DoD #2: no visual change intended, so no screenshots were taken.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Pilot for leaving Combine: one repository stream on `AsyncStream` and both Tags view models on `@Observable`.

**Changed**
- `TagRepository.tagUsageUpdates()` and `ObserveTagsUseCase` return an `AsyncStream` (current list first, then each change; ends when the reading task is cancelled), fed by `ObservedQuery.updates()`.
- `TagsListViewModel` and `TagsPickerViewModel` are `@Observable`, don't import Combine and read the stream from `.task`; their views own them with `@State`.
- `AnyPublisher.following` (Integration) is a temporary bridge for Settings' tag count, until KEEP-133. `AsyncStreamStub` (TestSupport) is the stream double for tests.
- ADR 0074 records the pattern and the rejected alternatives; `ios/AGENTS.md`, the Swift rules, ARCHITECTURE and two skills follow it.

**Verified locally, with `main` (KEEP-125) merged in**
- `build`, `lint`, `build_ui_tests` green; 8 Tags UI tests passed.
- `test_all`: 2,880 passed, 1 failed: an AppLock clock test that depends on the Mac's clock drift (details in the notes).
- AppIntentsUITests and AppLaunchUITests (11) passed before that merge. No Xcode Cloud run.

**Next:** KEEP-133 to KEEP-136 do the remaining migration; the per-package estimate and the open questions are in the notes.
<!-- SECTION:FINAL_SUMMARY:END -->
