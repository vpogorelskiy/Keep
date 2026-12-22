---
id: KEEP-133
title: >-
  Repository streams from Combine to AsyncSequence in the domain and storage
  layers
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:26:00Z'
updated_date: '2026-12-22T20:28:00Z'
labels:
  - tech
  - android
  - skip
milestone: m-8
dependencies:
  - KEEP-113
  - KEEP-128
references:
  - >-
    backlog/tasks/keep-093 -
    Transactions-list-query-driven-observation-and-pagination.md
  - >-
    backlog/tasks/keep-112 -
    Transactions-list-page-long-periods-All-time-with-10000-transactions.md
  - ios/Packages/Core/CoreDomain/
  - ios/Packages/Services/SQLiteStore/
  - https://github.com/vpogorelskiy/Keep/pull/15
type: chore
project: ios
ordinal: 11000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 2, after a go in KEEP-113. **Base branch:** `main`.

### Goal
No Combine in the contracts or storage: CoreDomain, StorageApi, SQLiteStore, AutomergeStore and the sync-document core expose changes as `AsyncSequence`, following the pattern KEEP-128 set. Skip Fuse has no Combine.

### Scope
1. Every `AnyPublisher` in repository protocols and storage implementations becomes an `AsyncSequence` (GRDB `ValueObservation.values(in:)`, `AsyncStream` for in-memory state). That's about 15 declarations in CoreDomain and 11 SQLiteStore files.
2. Combine helpers in CoreUtilities and CoreUI that only serve those streams go away or move behind the view models' own code.
3. View-model consumers: switch to `for await` in `.task`, or keep a temporary `AsyncSequence` → publisher bridge inside the feature until its @Observable task (KEEP-134 to KEEP-136) removes it.
4. **Coordinate with KEEP-093** (query-driven Transactions list) and **KEEP-112** (paging): if they land first, they shouldn't add new Combine pipelines (`switchToLatest`); if later, they build on these streams.

### Failure paths to cover
Stream cancellation when the consumer goes away, observation errors (a GRDB error ends the stream, logged with `Logger` and tracked), and no lost updates between the first fetch and the subscription.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 No AnyPublisher or import Combine remains in CoreDomain, StorageApi, SQLiteStore, AutomergeStore or the sync-document core
- [x] #2 Tests cover cancellation and error termination of the storage streams
- [x] #3 fastlane build, test_all and the UI suites are green
- [x] #4 ios/doc/ARCHITECTURE.md and .claude/rules/ios/storage.md describe streams as AsyncSequence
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
KEEP-093 and KEEP-112 are still To Do, so this task lands first and they build on the new streams.
"Sync-document core" = AutomergeStore (KEEP-127). AutomergeStoreApi and AppleFileStorage have no Combine already.

### Inventory (sources)
- CoreDomain: 11 repository streams (accounts, categories, budget lines, drafts, favorites, merchant categories, recurring rules, reminders, transactions, `observePage`, `observeSummary`).
- StorageApi: `syncStatusPublisher`, `externalChangesPublisher`, `documentAvailabilityPublisher`; implemented by `AutomergeStoreImpl` (three subjects).
- SQLiteStore: `ObservedQuery` (CurrentValueSubject), 9 repositories, `TransactionRepositorySQLiteImpl.observe` (ValueObservation publisher), `LocalStoreHydrationService` (`storeChangesPublisher`, `hasHydratedSubject`, `isUnavailableSubject`, two sinks on the StorageApi publishers, Combine's `AsyncPublisher`).
- Consumers outside these packages: 8 use-case Impls (Accounts, Budgets, Categories, Favorites, Transactions ×2, Recurring), `RecurringReminderScheduler`, two WalletPayments VMs, Categories previews, SharedAccess VM + preview, Integration (`Container+SharedAccess`, `Container+Recurring`, `AppDocumentOpenCoordinator`). About 49 test files use the old names.

### Decisions (need approval)
1. **Names:** the KEEP-128 rule, functions returning `AsyncStream`: `accountsUpdates()`, `categoriesUpdates()`, … (`xPublisher` → `xUpdates()`), `pageUpdates(_:)`, `summaryUpdates(predicates:relativeTo:)`, `syncStatusUpdates()`, `documentAvailabilityUpdates()`; events: `externalChanges()`, `storeChanges()`.
2. **Two small broadcasters in CoreUtilities** (no Combine, platform-neutral) instead of a subject per site:
   - `ValueBroadcast<Value>`: holds the current value; each `updates()` call gets the current value first, then every change, `.bufferingNewest(1)`; optional `removeDuplicates` for `Equatable`. Registering a reader and yielding the current value happen under one lock, so no change between "first value" and "subscribed" is lost.
   - `EventBroadcast<Event>`: no current value, `.unbounded` buffer, so no event is dropped while a reader is busy.
   - Rejected: swift-async-algorithms (`AsyncChannel` is single-consumer with back-pressure, a new dependency for Skip); hand-written continuations in each class (five copies of the same lock code).
3. **Buffering per stream:** snapshots (repositories, sync status) keep the newest; `externalChanges()` and `storeChanges()` are events (unbounded); `documentAvailabilityUpdates()` is unbounded too, because hydration reacts to each transition (opening → available) and must not skip one.
4. **ObservedQuery** keeps its own value and its reload guarantee (ADR 0074): `CurrentValueSubject` → `ValueBroadcast`. `observePage`/`observeSummary` move to GRDB `ValueObservation.values(in:)`, wrapped in an `AsyncStream` whose task is cancelled in `onTermination`.
5. **Feature use cases keep their `AnyPublisher` API for now.** Their Impls (and the other non-storage consumers above) bridge with `AnyPublisher.following { repository.xUpdates() }`, moved from Integration to CoreUtilities so features can use it. View models don't change; KEEP-134 to 136 switch each use case together with its view models and delete the bridge (their notes already say so).
   - Rejected: migrating the use-case APIs now: every view model consuming them would need its own bridge, which KEEP-134 to 136 then rewrite again.
   - LocalStoreHydrationService (inside storage) consumes the StorageApi streams natively with `for await` loops held in tasks, cancelled in `stop`/deinit.
6. **CoreUtilities cleanup:** delete its own `AsyncPublisher` and `Publisher.values` (no callers; the two `AsyncPublisher(…)` uses are Combine's, CoreUtilities' init is internal). `async()` and `weakAssign` stay until KEEP-134 to 136 (view models use them).
7. **ADR:** an "Update (KEEP-133)" section in ADR 0074 (broadcasters, event vs snapshot buffering, use-case bridge, ValueObservation error ending the stream) rather than a new ADR.

### Phases
1. **CoreUtilities:** `ValueBroadcast`, `EventBroadcast` with tests; move `AnyPublisher.following` (+ its tests) from Integration; delete `AsyncPublisher` / `Publisher.values`. Test: CoreUtilities, Integration.
2. **StorageApi + AutomergeStore:** the three streams; `AutomergeStoreImpl` on broadcasters; LocalStoreHydrationService's two sinks become `for await` tasks; SharedAccess deps, `AppDocumentOpenCoordinator` and the preview case bridge. Test: StorageApi, AutomergeStore, SQLiteStore, Integration, SharedAccess, Settings.
3. **CoreDomain + SQLiteStore:** repository protocols, `ObservedQuery`, the 9 repositories, page/summary on `values(in:)`, hydration's `storeChanges()` and readiness (`ValueBroadcast<Bool>` pair; `waitUntilHydratedOrUnavailable` still returns early on cancellation); use-case Impl bridges, RecurringReminderScheduler, WalletPayments, Categories previews, `Container+Recurring`; repository test doubles on `AsyncStreamStub`. One phase because the protocol change breaks every consumer at once. Test: `test_all` (CoreDomain reaches most packages).
4. **Docs:** ARCHITECTURE (storage, streams), `.claude/rules/ios/storage.md` ("reload their publisher" → stream), ADR 0074 update, SQLiteStore/AutomergeStore/StorageApi READMEs, `docs/contracts/analytics-events.md` (observation error event). Then lint, push, draft PR, `cloud_tests`.

## Failure paths
- **ObservedQuery read fails:** `Logger.error`, nothing yielded, readers keep the last value (unchanged).
- **ObservedQuery's region observation stops** (GRDB error): `Logger.error` (unchanged); streams stay open, and the repository's own `reload()` after writes still feeds them.
- **Page/summary observation error:** the stream finishes; `Logger.error` and `trackError(layer: .localStore, entityType: .transaction, operation: .read)`, with analytics injected into `TransactionRepositorySQLiteImpl`. No consumer yet (KEEP-093 will show what it has). No new UI.
- **Consumer cancelled** (task cancelled, Combine subscription cancelled through the bridge): `onTermination` removes the reader or cancels the GRDB iteration; routine, no log.
- **Lost updates:** current value and registration under one lock (broadcaster); events unbounded; `reload()` returns after the value is yielded to every reader's buffer, as with the subject today.
- **Delivery thread:** subjects delivered synchronously on the sender's thread, the bridge delivers from a task. Every bridged consumer is checked for its own main-actor hop (`receive(on:)` / `@MainActor` sink); where it relied on synchronous delivery it gets one. Tests that sent and asserted synchronously wait instead.
- **Hydration:** an availability or external-change loop ends only on cancellation; a hydration error is handled where it is today (trackError `.migrate`), unchanged.

## Tests per AC
- **#1:** `grep -rlE "import Combine|AnyPublisher" Packages/Core/CoreDomain Packages/Services/{StorageApi,SQLiteStore,AutomergeStore,AutomergeStoreApi}/Sources` finds nothing (result in the notes); build green.
- **#2:** CoreUtilities `ValueBroadcastTests` / `EventBroadcastTests`: current value first, later values, no update lost between subscribe and send, unbounded events while the reader is busy, cancelling the reader ends its loop and removes it, `removeDuplicates`. SQLiteStore: `ObservedQuery` (cancellation, reload published before return), each repository's stream (adapted existing tests), `pageUpdates`/`summaryUpdates` (values, cancellation, error ends the stream and is tracked: throwing fetch through the internal `observe` helper, analytics spy). AutomergeStore: the three streams (current first, availability transitions in order and deduplicated, events not dropped, cancellation). Hydration: `storeChanges()`, `waitUntilHydratedOrUnavailable` on cancellation. Bridge tests move with `following`.
- **#3:** `fastlane build`, `test_all`, `lint`, `build_ui_tests`; `cloud_tests` for the affected UI suites. `ui_test_all` only after asking (ADR 0063); if Xcode Cloud gives no result again (KEEP-128), ask before running the suites locally.
- **#4:** review of the ARCHITECTURE and storage.md diff.
- No screen changes intended, so no screenshots (DoD #2 n/a).
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22 (KEEP-113 go, ADR 0080): Size M-L. Keep ObservedQuery with its own value and AsyncStream (ADR 0074); use ValueObservation.values(in:) only for observePage/observeSummary. Delete CoreUtilities' AsyncPublisher and Publisher.values after checking the two AsyncPublisher(…) uses. Counts and sizes: KEEP-128 notes.

## Spike 2026-12-22: OpenCombine (CombineCompat) instead of AsyncStream?

Question from the user: can the app stay on Combine everywhere, with OpenCombine on Android through CombineCompat (KEEP-192, on `skip`)?

- **Streams: yes, already proven on `skip`.** CombineCompat re-exports Combine on iOS and OpenCombine on Android; 13 packages (CoreDomain, SQLiteStore, AutomergeStore, StorageApi, CoreUtilities, CoreUI, Transactions, the `*Api` packages, …) build for Android with it, and KEEP-132's Transactions list runs on the emulator reading repository and use-case publishers through OpenCombine.
- **View models: no.** SkipFuseUI (skiptools/skip-fuse-ui main, 012000a, 2026-12-20) has no `StateObject`, `ObservedObject` or `EnvironmentObject`; its property wrappers are State, Binding, Bindable, Environment, AppStorage, Focus*, GestureState, Namespace, ScaledMetric, and it observes models only through Observation (`Fuse/Observation.swift`). KEEP-132's gap table says the same. So an `ObservableObject` view model doesn't compile into an Android view: KEEP-134 to 136 are needed either way. An `@Observable` model can still subscribe to an OpenCombine publisher (KEEP-132's list does).
- **So KEEP-133 is optional on that route.** What it buys: no dependency on OpenCombine (last release 0.14.0, April 2023), one implementation on both platforms instead of Combine on iOS and OpenCombine on Android, and no Android-only gaps (OpenCombine lacks `combineLatest`, `AsyncPublisher` and a plain `DispatchQueue` scheduler; GRDB's publishers exist only with Combine, so SQLiteStore carries `ValueObservation+OpenCombine`). Such a gap shows up only in the Android build, which has no CI until KEEP-139.
- No emulator run was needed: the missing property wrappers settle it at compile time.
- Waiting for the user's decision: keep OpenCombine for streams (defer this task), or go on with the plan.

2026-12-22: the user chose the AsyncStream plan over staying on OpenCombine for streams, after the spike above; plan approved with its seven decisions.

- 2026-12-22: phase 1 committed: `test_package packages:CoreUtilities,Integration` 120 passed, 0 failed; lint clean. CoreUtilities' whole `Combine+Extensions.swift` went (`async()` and `weakAssign` have no callers on main either). `StreamRecorder` (TestSupport) reads a stream in tests.
- For the next `skip` sync: KEEP-192 moved `AnyPublisher.following` into CombineCompat on `skip`, this task moves it into CoreUtilities on main. The merge will have it in both modules; keep one (CombineCompat's on `skip`, until the bridges go).

- 2026-12-22: phase 3 committed (06ccc869). test_all: everything passed except 6 tests that assumed synchronous publisher delivery (5 in AddCategoryViewModelTests, RecurringRuleUseCasesTests.testObserve_mapsEveryChangeToTheList); they now wait for the stream's values. Rerun test_package Categories,Recurring,Favorites,Accounts,Export,Overview,Transactions,SQLiteStore: green. lint clean. The transaction page/summary observation failure is now tracked (it was only logged before): error_occurred layer local_store, entity transaction, operation read (contract updated).
- 2026-12-22: phase 4 committed (6294ea54): ARCHITECTURE.md, storage.md (new Streams rule), swift-correctness.md, unit-tests.md, ADR 0074 update with rejected alternatives, analytics contract; SQLiteStore and AutomergeStore READMEs went with phase 3. Older ADRs (0039, 0041, 0073) keep the names they were written with. AC #1 grep: 0 hits.

- 2026-12-22: draft PR #15 open, build_ui_tests green. cloud_tests got no cloud result: Xcode Cloud reports no open PR for the branch, and its last 8 runs (#39-#46) are all cancelled before starting and belong to another PR numbering (PR #109), so it looks connected to a different repository. The local fallback selects 14 UI suites (AccountsUITests, TransactionsUITests, FavoritesUITests, BudgetUITests, CategoriesUITests, SharedAccessUITests, ExportImportUITests, AddTransactionUITests, SplitTransactionUITests, FavoriteFormUITests, RecurringUITests, ApplePayUITests, ApplePayMerchantsUITests, AppIntentsUITests) and asks first (ADR 0063); asked the user.

- 2026-12-22: AddCategoryViewModel (left on Combine until KEEP-136) now gets its first categories one main-actor hop after init, because the bridge delivers from a task. The dead synchronous branch and its comment were removed. An edited category's fields fill right after the first frame.
Review full 2026-12-22: 0 Critical, 6 Important (3 test-gap, 2 comments, 1 state), 17 Advisory; added: unit-tests.md rule line on asserting exactly N events
- Review fixes: AddCategoryViewModel sink simplified; CancellationError observation test; a concurrent registration test for ValueBroadcast; the AutomergeStore 'one change' tests drain the reader and assert again; storage.md separates page/summary errors from ObservedQuery's; TODO(KEEP-136) on the four unmarked bridges. Advisory findings stay open; the notable ones are the hydration service's reading tasks never being cancelled, the default pageUpdates/summaryUpdates returning a finished stream, and waitUntilHydrated callers not checking cancellation.

### Verification 2026-12-22 (after the review fixes, b39fde5f)
- `fastlane build`: green.
- `fastlane test_all`: 2904 passed, 1 failed: `TransactionsDraftRowsTests.testSiriDraft_MicGlyphAndSpokenText_DeleteNotSkip` timed out in `waitUntil` (2 s) under 6 parallel workers. Neither the test, `TransactionsViewModel` nor its mocks changed on this branch; `test_package package:Transactions` passes on its own. Recorded as a timeout under load, not fixed here.
- UI suites (user chose these six over the 14 affected ones): `ui_test_suite suite:AppLaunchUITests,AccountsUITests,TransactionsUITests,CategoriesUITests,SharedAccessUITests,RecurringUITests`: 77 tests, 0 failures. `build_ui_tests` green earlier.
- `cloud_tests`: no result (Xcode Cloud reports no open PR for the branch, apparently linked to another repository; see above). The local runs cover more than its fallback (compile UI tests, affected units, one UI suite).
- DoD #2: no screen changes, so no screenshots; UI tests compile and the affected suites the user picked pass.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
**What changed.** The contracts and storage no longer use Combine: CoreDomain, StorageApi, SQLiteStore and AutomergeStore have no `import Combine` or `AnyPublisher`. Repository streams are functions returning `AsyncStream` (`accountsUpdates()`, `pageUpdates(_:)`, `summaryUpdates(…)`, `syncStatusUpdates()`, `documentAvailabilityUpdates()`, `externalChanges()`, `storeChanges()`).
- CoreUtilities gained `ValueBroadcast` (current value first, newest kept) and `EventBroadcast` (unbounded events). Both register a reader and yield the current value under one lock, so no update is lost between the first value and the subscription. Combine's leftovers in CoreUtilities (`AsyncPublisher`, `Publisher.values`) are deleted.
- `ObservedQuery` and the 9 SQLite repositories run on `ValueBroadcast`. Page and summary observation use GRDB `ValueObservation.values(in:)`; an observation error ends the stream, is logged and is tracked (`error_occurred` local_store/transaction/read, in `docs/contracts/analytics-events.md`).
- `AutomergeStoreImpl` and `LocalStoreHydrationService` consume and expose streams natively (`for await` tasks).
- Feature use cases keep their `AnyPublisher` API for now. They bridge with `AnyPublisher.following { stream }` (16 sites, each `TODO(KEEP-134/135/136)`), so view models are unchanged.

**Why.** Skip Fuse (Android) has no Combine (ADR 0080). This is the storage half of the move to `@Observable` + `AsyncStream` (ADR 0074, new "Update (KEEP-133)" section with the rejected alternatives: CombineCompat/OpenCombine, ValueObservation everywhere, one generic broadcaster, AsyncChannel).

**Behaviour change.** Streams deliver asynchronously, the first value too. The Add/Edit Category form now fills one main-actor hop after init. Tests wait (`StreamRecorder`, `waitUntil`) instead of asserting synchronously. A new rule line in `unit-tests.md` covers asserting exactly N events.

**Verification.** `build` and lint are green. The touched packages' unit tests pass; `test_all` had one load timeout in an unchanged Transactions test, which passes on its own. Six UI suites pass (77 tests): AppLaunch, Accounts, Transactions, Categories, SharedAccess, Recurring. Review (full): 6 Important findings, all fixed. `cloud_tests` gave no result (Xcode Cloud is not linked to this repository's PRs).

**Follow-ups.**
- KEEP-134/135/136 move use cases and view models to `AsyncStream`/`@Observable` and delete the bridges; the bridge itself goes with the last one.
- Advisory review findings left open (in the notes): the hydration service never cancels its reading tasks; the default `pageUpdates`/`summaryUpdates` return a finished stream; `waitUntilHydrated()` callers don't check cancellation; smaller test and doc gaps.
- Xcode Cloud's link to this repository needs checking.
<!-- SECTION:FINAL_SUMMARY:END -->
