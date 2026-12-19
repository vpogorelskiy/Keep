---
id: KEEP-121
title: >-
  Add Transaction: the picked date resets to today when the calendar closes
  (form view model is re-created)
status: To Do
assignee: []
created_date: '2026-12-01T11:49:00Z'
updated_date: '2026-12-03T20:25:00Z'
labels:
  - tech
milestone: m-4
dependencies: []
references:
  - >-
    ios/Packages/Features/Transactions/Sources/Transactions/Presentation/Views/AddTransactionSheet.swift
  - >-
    ios/Packages/Features/Transactions/Sources/Transactions/Presentation/TransactionsViewsFactoryImpl.swift
  - ios/Packages/App/AppUI/Sources/AppUI/Presentation/Views/AppSheet.swift
  - >-
    ios/Packages/Core/CoreUI/Sources/CoreUI/Components/BaseNavigationScreen.swift
  - >-
    ios/Packages/Features/Transactions/Sources/Transactions/Presentation/ViewModels/AddTransactionSheetViewModel.swift
  - .claude/rules/ios/navigation.md
  - .claude/rules/ios/swift-correctness.md
  - ios/doc/VIEWS_FACTORY_PATTERN.md
priority: high
type: bug
project: ios
ordinal: 95000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
### Observed
iPhone 11, iOS 18.5 (reported by the owner, 2026-12-01): on the Add Transaction sheet, choosing a date other than today in the calendar has no effect. When the calendar sheet closes, the header shows today again, so a transaction can't be backdated on that device. Not reproduced yet on the simulators or on newer iOS.

### Likely cause (from reading the code, not yet confirmed on a device)
The form's view model is re-created while the sheet is open.
- **Nobody owns it.** `AddTransactionSheet` holds it as `@ObservedObject` (`AddTransactionSheet.swift:354`); there is no `@StateObject` for `AddTransactionSheetViewModel` anywhere.
- **It is built inside a view-builder closure.** `AppSheet` calls `transactionsViewsFactory.buildAddTransactionView(...)` inside `BaseNavigationScreen { path in ... }` (`AppSheet.swift:95`, `transactionFormContent`), and `TransactionsViewsFactoryImpl.buildTransactionForm` creates a new `AddTransactionSheetViewModel` on every call (`TransactionsViewsFactoryImpl.swift:117`).
- **A new view model starts at today.** `var date = Date()`; only `setDate`, the prefill and loading an existing transaction write it, so nothing inside the view model resets the date.

Whenever SwiftUI re-runs that closure, the form gets a fresh view model, and the router's `context` with it. Suspected trigger: `@Environment(\.dismiss)` in `BaseNavigationScreen`, which re-evaluates the body when a sheet it hosts is presented or dismissed, with behaviour that differs by iOS version. That would explain "when the calendar closes" and point to iOS 18.5, not the hardware. The trigger is an inference; the missing owner is a fact.

This is the case `swift-correctness.md` forbids ("A view owns its ViewModel through `@StateObject`, created once. Don't build it inside `body` or a sheet's content closure"), while `.claude/rules/ios/navigation.md` shows exactly this shape as the pattern for form sheets (`let result = factory.buildAddView()` in the sheet's content).

### First step: confirm
On an iOS 18.5 device or simulator: type an amount, pick a category, then change the date. If the amount and category clear too, the view model is being replaced. A log line in `AddTransactionSheetViewModel.init` shows how often it runs per presentation. If the date resets while the rest stays, the cause is something else and the plan changes; record what was found in the notes.

### Fix direction
Build the form once per presentation. A host view in `AppSheet` keeps the factory result (view + context) in a `@StateObject` holder, whose initializer runs once per view identity, and `transactionFormRouter(path:context:)` takes the context from that holder. `@State` is not a substitute: its initial value expression runs on every init of the host, and this view model subscribes and starts loading in its init.

### Same shape elsewhere
- `AddFavoriteScreen` (`@ObservedObject`, `AddFavoriteScreen.swift:233`) built by `favoriteFormContent` in `AppSheet`.
- `AddAccountScreen` (`@ObservedObject`, `AddAccountScreen.swift:232`) built by `accountFormContent` in `AppSheet`, and where the account form is pushed (`AccountsRouterModifier`, `.accountFormRouter`).
- Any other `*FormViewResult` built inside a `navigationDestination` or sheet closure (category form, recurring rule form): check each and fix the ones without an owner.

### Not the fix
Migrating to `@Observable` (KEEP-113) would not fix this: a view model built in the same closure is re-created just the same. Fewer redraws would only make it rarer.

### Why tests missed it
No UI test opens the date picker (`UITestIdentifiers.Transactions.dateButton` is not used in `ExpenseTrackerUITests`), and the default simulators run a newer iOS.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The cause is confirmed on iOS 18.5 (device or simulator) and recorded in the notes: how often AddTransactionSheetViewModel is created per presentation before the fix, and what triggers the re-creation
- [ ] #2 On iOS 18.5 and on the current iOS, a date picked in the Add Transaction calendar stays after the calendar closes, in Add, Edit, Copy and draft modes, and the transaction is saved with that date
- [ ] #3 One AddTransactionSheetViewModel is created per presentation of the transaction form: opening and closing the date picker, the tags picker, the Repeat sheet, the favorites sheet or a pushed account or category picker creates no new one, and values entered before stay
- [ ] #4 The favorite form, the account form (as a sheet and pushed) and the other FormViewResult-based forms keep one view model per presentation; each one checked is listed in the notes with the result
- [ ] #5 A UI test picks another date on the Add Transaction sheet, checks the header after the calendar closes and checks the saved transaction's date; a unit or UI test fails if the form's view model is created twice in one presentation
- [ ] #6 .claude/rules/ios/navigation.md and VIEWS_FACTORY_PATTERN.md show the owned form (the holder) as the pattern for form sheets, and swift-correctness.md names the factory-result-in-a-view-builder case
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Comments

<!-- COMMENTS:BEGIN -->
author: @claude
created: 2026-12-03T20:25:00Z

---

**A UI test is disabled until this is fixed** (from KEEP-156, PR #72): `CurrenciesUITests.testAccountCurrencyPickerChecksTheAccountCurrency` (`ios/ExpenseTrackerUITests/CurrenciesUITests.swift`). Remove its `XCTSkipIf` as part of this task and check that it passes.

It failed in Xcode Cloud run #14 (2026-12-03, iPhone 17, iOS 27 simulator), the first run with UI suites in parallel. The same test passed in run #13, so the bug is intermittent and more likely on a busy machine.

What the recording and app log show:
- In Add Account, the test opens the currency picker and taps Euro. The tap lands on the Euro row.
- The picker closes, and the form still shows USD 3 seconds later.
- The 'Default account' switch animates from off to on as the form comes back. That is what a new `AddAccountViewModel` does (`resetForm()`, then `checkIfFirstAccount()`), so the view model was re-created and the choice was lost. A typed name would be lost too.

So the account form has the same problem as the Add Transaction date, and it isn't limited to iOS 18.5. What makes SwiftUI run the closure again is still not confirmed.

---
<!-- COMMENTS:END -->
