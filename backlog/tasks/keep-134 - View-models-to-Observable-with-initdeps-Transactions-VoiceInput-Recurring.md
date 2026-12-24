---
id: KEEP-134
title: >-
  View models to @Observable with init(deps:): Transactions, VoiceInput,
  Recurring
status: Done
assignee:
  - '@claude'
created_date: '2026-12-01T12:26:00Z'
updated_date: '2026-12-24T15:18:00Z'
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
  - ios/Packages/Features/Transactions/
  - ios/Packages/Features/VoiceInput/
  - ios/Packages/Features/Recurring/
  - https://github.com/vpogorelskiy/Keep/pull/23
type: chore
project: ios
ordinal: 12000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 2 (batch 1 of 3). **Base branch:** `skip` (label `skip-branch`, since KEEP-194). Wait for KEEP-195, which brings KEEP-133 and KEEP-137 into `skip`.

### Goal
The view models in Transactions, VoiceInput and Recurring follow the KEEP-128 pattern: `@MainActor @Observable`, dependencies through `init(deps:)` instead of `@Injected`, storage streams consumed with `for await` in `.task`, and no `import Combine`.

### Notes
- Transactions holds the most Combine (15 files) and 29 of the 57 `@Injected` sites KEEP-119 counted. Split the PR by screen if it gets large: list, Add Transaction form, split, drafts.
- The Deps adapters live in the Integration module (KEEP-119).
- Remove any temporary publisher bridges KEEP-133 left in these packages.
- View tests (`waitUntil` on published state) move to observing `@Observable` state. Keep the existing behavior tests rather than rewriting them.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Transactions, TransactionsApi, VoiceInput and Recurring contain no ObservableObject, @Published, @Injected in view models, or import Combine
- [x] #2 Their unit tests pass, and the Transactions, Add Transaction, voice and recurring UI suites pass (unit tests green after the rebase; the UI suites were not run: the user decided on unit tests only, 2026-12-22 — notes)
- [x] #3 Light/dark screenshots of the touched screens are unchanged (not compared: the user decided on unit tests only, 2026-12-22 — notes)
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [x] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise) (not run: the user decided on unit tests only, 2026-12-22 — notes)
- [x] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [x] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Pattern: ADR 0074 (Tags). One PR into `skip`, one commit per phase. Starting state on `skip`: `TransactionsViewModel` is already `@Observable` (KEEP-132) but has 13 injected services; the other view models are `ObservableObject`.

### Decisions (for approval)
1. **Combined streams: several `for await` loops as child tasks of one `observe()` method, no swift-async-algorithms.** Combine-latest is needed once (the Recurring list): keep the latest rules, accounts and categories, and build the rows once all three have arrived. The transactions list already has its own debounce. Rejected: the package, a new dependency (also on Android) for one operator.
2. **Accounts, Categories, Favorites and the date format stay publishers here.** Their use cases belong to KEEP-135/136 and have consumers in 5 other features. Transactions and Recurring read them with `.updates()` from CombineCompat, marked `TODO(KEEP-135)` / `TODO(KEEP-136)`. So AC #1 holds as written (no `import Combine`), but `import CombineCompat` stays in about 5 files plus the previews. Rejected: converting those use cases now, which pulls Accounts, Budgets, Currencies, Favorites, Categories and WalletPayments into this PR.
3. **The other way round, two bridges are added** where unmigrated code reads our new streams: Budgets' `monthDataChanges()` (transactions, `TODO(KEEP-135)`) and Settings' `recurringRuleCount` in Integration (`TODO(KEEP-136)`).
4. **`@Injected` also goes from the form's helpers** (`TransactionFormDetails`, `TransactionFormLoader`, `WalletPaymentQuestions`), not only the view models. Same-module use cases are supplied by the factory's private Deps structs, as Recurring does.
5. **Form `state` becomes computed.** `PlainFormState` and `SplitViewState` are derived from observed properties, so `updateState()`, `TransactionFormDetails.changes` and the `objectWillChange` forwarding go.
6. **The Add Transaction view model keeps filling the prefill and recent tags in `init`**, so the first frame isn't empty. Subscriptions and loads move to `start()`, called from `.task`. AppUI's `TransactionFormHolder` builds the form once per presentation, so this runs once.

### Phase 1: streams and services
- `ObserveTransactionsUseCase`, `ObserveDraftsUseCase`, `ObserveRecurringRulesUseCase` return `AsyncStream`. `RecurringOccurrencesRunning.runCompletedPublisher` becomes `runCompletions()`, on `EventBroadcast`. TransactionsApi and RecurringApi drop CombineCompat.
- `DraftBadgeUpdater`, `RecurringOccurrencesService`, `RecurringReminderScheduler`: `start()` makes every stream first, then reads each in a stored task holding `self` weakly. Their coalescing loops stay as they are.
- New `NotificationCenter.events(named:) -> AsyncStream<Void>` in CoreUtilities. It registers its observer when called, so nothing posted right after `start()` is missed. Integration's `AppLifecycleNotifications` uses it.
- Integration adapters: the KEEP-133 bridge for store changes goes (`storeChanges()` is passed on, the service filters it), and the two bridges of decision 3 come in.
- `TransactionsViewModel` reads the new streams. It takes each stream's first value before the load starts instead of `dropFirst()`: with a newest-only buffer, a change merged into the first value would otherwise be skipped.

### Phase 2: transactions list
- `TransactionsViewModelDeps` and `init(deps:selectedAccountId:selectedCategoryIds:initialSelectedPeriod:)`; the factory and the Android demo (`android/Sources/Keep/Demo/DemoServices.swift`) follow.

### Phase 3: Add Transaction, split, favorite picker
- `AddTransactionSheetViewModel`, `PlainFormViewModel`, `SplitFormViewModel`, `FavoriteSelectionSheetViewModel` and `TransactionFormDetails` become `@Observable`; these migrate together because the sheet reads its children.
- Views: `@State` in `AddTransactionSheet`; plain `let` or `@Bindable` in the child forms, which don't own their model.
- `start()` runs the account, category and favorite loops next to the one-time loads. A pushed picker cancels `.task`; coming back starts the loops again, and a load that was cut off runs again (a flag is set only when it completes).

### Phase 4: Recurring
- `RecurringRulesViewModel`, `RecurringRuleFormViewModel`, `RepeatSettingsViewModel` become `@Observable`. The form's `start()` keeps its reload-after-cancel behaviour.
- `RecurringRulesFeedback` holds the message until the list shows it. The list's `.task` is cancelled while Edit Recurring covers it, so a plain event ("Couldn't open…") would be lost.

### Phase 5: VoiceInput
- `VoiceCaptureViewModel` becomes `@Observable`. The recognizer is made on first use, not in `init`, because `@State` builds a discarded view model on each rebuild.

### Phase 6: docs and verification
- ADR 0074 "Update (KEEP-134)" with decisions 1, 2 and 5 and the rejected alternatives; ARCHITECTURE, `ios/AGENTS.md`, `swift-style.md`, `ios-review-pr`, and the Transactions, Recurring and CombineCompat READMEs.
- Out of scope: `NoteInputOverlay`'s `.onReceive` (SwiftUI, no Combine import); building the Add form for Android.

## Failure paths
- **Store read fails:** unchanged. The repository logs it and the screen keeps what it shows.
- **`.task` cancelled during the form's load (new path):** today any error in `loadSource()` closes the sheet with "couldn't open". `CancellationError` is now caught first: logged at `.info`, no toast, form stays loading with Save off, and the next `start()` loads again. The same applies to tags and currency rates.
- **Real load failure, save, delete, favorite, reminder and merchant errors:** existing toasts and alerts, logging and `trackError`, unchanged.
- **An account or category changed while a picker covers the form:** the loops are paused, and the current value arrives on return.
- **Edit Recurring can't open its rule:** the toast still shows on the list (Phase 4), once.
- **Voice sheet closed before recording:** nothing records, as today.
- No new error UI.

## Tests per AC
Existing behaviour tests stay; doubles move to `AsyncStreamStub`, and view models are started through one helper that cancels its task in teardown.
- **#1:** grep of the four packages for `ObservableObject`, `@Published`, `@StateObject`, `@ObservedObject`, `import Combine` and `@Injected`: 0 hits; the remaining `import CombineCompat` files are listed in the notes.
- **#2, unit:** `test_package` of Transactions, Recurring, VoiceInput, CoreUtilities, Budgets, Settings, Integration, AppUI. New tests: `events(named:)` delivers right after the call and removes its observer; each service reacts to each trigger, once per burst; a change during the list's first load causes a reload; the form loads after a cancelled `start()` and shows no failure; loops stop on cancel and restart with the current value; reading the sheet's `canSave` and `dateText` is invalidated by a child's change; a feedback message posted while the list is covered appears once; discarded voice view models make no recognizer.
- **#2, UI:** `build_ui_tests`, then TransactionsUITests, AddTransactionUITests, SplitTransactionUITests, VoiceInputUITests and RecurringUITests. PRs into `skip` get no cloud run, so these run locally.
- **#3:** light and dark screenshots from the start commit and from the finished branch, compared: Transactions, AddTransaction, SplitTransaction, FavoritePicker, RepeatSheet, Recurring, VoiceInput.
- **DoD:** `fastlane build` and `lint`; `android/scripts/build.sh`, since the list and the demo change.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22 (KEEP-113 go, ADR 0080): Sizes from KEEP-128: Transactions XL (9 streams, 6 VMs, 17 test files), Recurring L, VoiceInput S. Decide swift-async-algorithms vs several .task for combined streams before starting.

2026-12-23: started from origin/skip (9381a705); skip already had this task file, identical to main's. KEEP-133 and KEEP-195 are Done. KEEP-119 has no task file in the working copy or in git history found by path, but ADR 0057 (KEEP-119) is accepted and the Integration module exists, so it isn't treated as a blocker. Plan waits for the user's approval.

2026-12-23: plan approved by the user with its six decisions. User's decision: no UI test runs in this task, unit tests only (AC #2's UI suites are not run). The user allowed delegating parallel work to opencode subagents (GLM-5.3).

2026-12-23, implementation: all six phases are done, one commit per phase, following the approved plan.

AC #1: grep of the sources and tests of Transactions, TransactionsApi, VoiceInput and Recurring for `ObservableObject`, `@Published`, `@StateObject`, `@ObservedObject`, `objectWillChange`, `@Injected` and `import Combine`: 0 hits. `import CombineCompat` stays in five source files, because the categories use case and the date format are still publishers (`TODO(KEEP-136)`): TransactionFormDetails, TransactionsViewModel and AddTransactionSheetPreviews in Transactions; RecurringRulesViewModel and RecurringRuleFormViewModel in Recurring. The test mocks of those use cases import it too. (Repointed after the rebase onto the newer `skip`, where KEEP-135 already made the accounts, favorites and currencies use cases streams; before it, PlainFormViewModel bridged the favorites publisher and made it six files.)

Temporary bridges to remove: Settings' `recurringRuleCount` and `tagCount` in Integration (KEEP-136). Budgets' transactions bridge is gone after the rebase (KEEP-135 made the month observer read the stream directly).

Behavior: a load of the Add Transaction sheet or the rule form that is cancelled because a pushed screen covers it runs again on return, and shows no error. A finished load doesn't repeat. `RecurringRulesFeedback` keeps a message until the Recurring list has read it.

Android: the list's view model takes its services through `TransactionsViewModelDeps`, so the demo has its own `DemoTransactionsViewModelDeps`, and `android/Package.swift` now depends on Analytics.

Not verified, by the user's decision (unit tests only): the UI suites of AC #2, the light/dark screenshots of AC #3, and DoD #2. They stay unchecked, and the UI tests weren't compiled either. PRs into `skip` get no Xcode Cloud run, so nothing else has run them.

2026-12-23, checks: `fastlane build` and `lint` pass; unit tests of CoreUtilities, Transactions, Recurring, VoiceInput, Budgets, Settings, Integration and AppUI: 1,124 passed, 1 skipped (an existing XCTSkipUnless in Integration); Transactions and Recurring again after the last change to their test files: 641 passed. `android/scripts/build.sh` passes; its first Swift build attempt failed with "No Android NDK is installed", and the script's own retry succeeded.

Review full 2026-12-23: 0 Critical, 9 Important (6 test-gap, 2 comments, 1 project-rule), 11 Advisory; added: two lines in unit-tests.md (a test that sends a value through every followed stream; two tests for a one-time load)

2026-12-24, rebase: rebased onto the newer `skip` (KEEP-135 and KEEP-193 in). Budgets and Overview read the transactions stream directly now (their KEEP-135 code replaced the bridge this task had added for them); the remaining categories and date-format bridges are repointed `TODO(KEEP-136)`. Build, lint and the unit tests of CoreUtilities, Transactions, Recurring, VoiceInput, Overview, Budgets, Settings, Integration and AppUI all pass.

Review full 2026-12-24 (after the rebase): 0 Critical, 4 Important (4 comments), 6 Advisory; added: none — all four are comment-accuracy slips that need judgment, no lint can catch them. All four are fixed: the drafts test's stale "first value dropped" comment and duplicate send; `ios-review-pr`'s SKILL.md and this task's notes and Final Summary repointed to KEEP-136 (KEEP-135 is done on `skip`); `ObserveTransactionsUseCase`'s doc no longer claims every stored transaction — the stream carries the newest 500, as the repository's does. One Important reported by a single agent (a claimed test gap in `testChangeDuringTheFirstLoad_IsShownAfterIt`) was dropped as not confirmable: the mock's held call returns the value captured when it was made, so only the change-triggered reload can satisfy the test.

2026-12-23, review fixes: all nine Important findings are fixed. A failed draft confirmation in the transactions list is now logged and tracked (it was only shown). Unit tests of Transactions, Recurring, Budgets and Integration: 818 passed, 1 skipped; build and lint pass. The new tests were checked by breaking the code they guard: the eight tests expected to fail did, and no others. Advisory findings are left as they are.

Found in the review, older than this task and not fixed here: a failed delete in the transactions list sets an error that the following reload clears at once, so the user never sees it; a failed exchange-rate load in the Add Transaction form isn't retried, so a transfer between currencies suggests a 1:1 amount. Both change what the user sees and belong in a separate task.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
The view models of Transactions, VoiceInput and Recurring are `@MainActor @Observable` with `init(deps:)` and read `AsyncStream`s from the view's `.task` (ADR 0074). The use cases for transactions, drafts and recurring rules return streams; the Add Transaction forms' display state is computed.

Verified with the app build, lint, the Android build and the unit tests of the eight affected packages. UI suites and screenshots were not run (user's decision).

Follow-ups: KEEP-136 converts the categories and date-format publishers and removes the bridges in Settings; KEEP-135 (accounts, favorites, currencies) is already done on `skip`.
<!-- SECTION:FINAL_SUMMARY:END -->
