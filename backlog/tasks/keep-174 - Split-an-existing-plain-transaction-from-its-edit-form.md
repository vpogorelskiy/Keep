---
id: KEEP-174
title: Split an existing plain transaction from its edit form
status: To Do
assignee: []
created_date: '2026-12-13T10:01:00Z'
updated_date: '2026-12-16T12:49:00Z'
labels:
  - transactions
milestone: m-4
dependencies:
  - KEEP-173
priority: medium
type: feature
project: ios
ordinal: 118000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
## Goal

When the user edits a saved plain (one-category) expense or income, the Add Transaction sheet shows the split button, as it does for a new transaction, so the transaction can be turned into a split and saved as one.

## Why

Today the split button is only offered while creating: `PlainFormViewModel.updateState()` sets `isSplitAvailable: type != .transfer && !mode.isEditing`. A receipt entered as one amount can't be broken down later; the user has to delete it and enter it again.

## Depends on KEEP-173

KEEP-173 stores a split as parts sharing a `groupId`, with no parent record. With that model, converting a plain transaction needs no parent row: the plain transaction becomes one of the parts.

## Behaviour

- Edit of a plain expense or income shows the split button; transfers don't (as for new ones). Edit of a split already opens in split mode (ADR 0021) and is unchanged.
- Tapping it turns the form into the split form, prefilled from the transaction (amount as total, its category as the first part / remainder), exactly like `beginSplit()` on a new entry. Cancel in the split's first sheet goes back to the plain form with the stored values (`SplitOrigin`).
- Saving writes the parts in one batch (`SaveGroupTransactionUseCase`): proposal: the first part keeps the edited transaction's id (keeps `createdAt` and, for a recurring occurrence, its occurrence id, so the rule doesn't regenerate that day), the other parts get new ids, all share a new random `groupId`. Nothing is deleted then; if the plan picks delete + create instead, the occurrence-id case needs its own answer.
- Tags, notes and description of the edited transaction go onto every part (KEEP-173 rule).
- Counts as an edit for analytics and tips (no "transaction saved" tip event), but reports `splitSaved` like any saved split.

## Repeat (decided by the user, 2026-12-13)

- The split button stays visible when the edited transaction has Repeat on; Repeat doesn't hide it.
- Saving as a split neither creates nor edits a recurring rule: the save goes through the split path only (`SaveGroupTransactionUseCase`), never `SaveTransactionWithRepeatUseCase`. An existing rule stays as it is, and a Repeat change made in the plain form before tapping split isn't saved.

## Design

No new Penpot design: the button and split form are the existing ones (Add Transaction / Split Transaction boards).

## Links

- `ios/Packages/Features/Transactions/Sources/Transactions/UI/Add/Plain/PlainFormViewModel.swift` (`isSplitAvailable`), `AddTransactionSheetViewModel.beginSplit()`, `Split/SplitFormViewModel.makeTransactions`
- ADR `ios/doc/decisions/0021-split-mode-of-add-transaction-sheet.md`
- KEEP-062 (plain and split forms), KEEP-173 (groupId model)
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Editing a saved plain expense or income shows the split button; editing a transfer doesn't (unit test on `PlainFormViewModel` state)
- [ ] #2 Tapping it opens the split form prefilled from the transaction (total = its amount, its category on the first part), and cancelling the split restores the plain form with the stored values
- [ ] #3 Saving writes the parts in one batch with a shared new `groupId`; the edited transaction doesn't remain as a separate plain row and nothing is counted twice in the list, totals or balances (unit test on the save path)
- [ ] #4 The parts carry the edited transaction's tags, notes and description; a recurring occurrence keeps its occurrence id on one part so the rule doesn't regenerate that day (unit test)
- [ ] #5 With Repeat on, the split button is still shown; saving as a split neither creates nor edits a recurring rule (an existing rule is unchanged, a Repeat change made before splitting isn't saved) (unit test)
- [ ] #6 UI test: edit a plain transaction, split it into two categories, save; the list shows one split row and its editor opens in split mode with both parts
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
