---
id: KEEP-051
title: Rework add Transactions and Favorites validation
status: To Do
assignee: []
created_date: '2026-11-08T11:36:00Z'
updated_date: '2026-11-12T05:58:00Z'
labels:
  - design
milestone: m-5
dependencies:
  - KEEP-008
references:
  - >-
    ios/Packages/Core/CoreUI/Sources/CoreUI/Components/DesignSystem/FormControls.swift
priority: medium
type: enhancement
project: ios
ordinal: 48000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Today the Save button on Add Transaction and Add / Edit Favorite is simply disabled while something is missing, and nothing says what. Rework validation so the sheet tells the user what to fix, and only after they try to save.

### Behaviour
1. **Before any save attempt:** the calm placeholders stay ("Category", "To account"). No red on a sheet that has just opened: a new favorite always starts without a category, and red is reserved for real problems (see the money rules).
2. **Save stays tappable.** A disabled button gives no moment to respond to, so this comes first.
3. **Tapping Save with something missing:** each missing field gets an outline in `Money.negative` and a short text under it ("Choose a category"), plus a light error haptic and a VoiceOver announcement. Never color alone.
4. **Each highlight clears as soon as that field is filled,** without waiting for another Save.

### What is required today
| Field | Add Favorite | Add Transaction |
|---|---|---|
| Account | Prefilled; empty only with no accounts | Same |
| Category | Required for expense and income | Optional, never highlighted |
| To account (transfer) | Required, can't equal From | Prefilled, can equal From |
| Amount | Optional ("Any amount"), never highlighted | Required, the most common miss |
| Name | Optional | Optional |

- **Add Transaction amount:** don't outline the large card. Tint the "0" in `Money.negative` and show "Enter an amount" under it.
- **Same account on a transfer:** the message says the accounts must differ, instead of "missing".
- **No accounts at all:** an outline doesn't help because there's nothing to pick. The account button leads straight to creating one.

### Decide first
Does a favorite need a category? A favorite with a name and an account is already usable, and Add Transaction doesn't require a category. "Name or category" would remove most of the need for highlights on this sheet and still give every tile a title. Record the decision in the task notes.

### Where
`AddTransactionSheet` and `TransactionValidation` / `AddTransactionSheetViewModel`; `AddFavoriteScreen` and `AddFavoriteViewModel`; the shared `AccountPill`, `SelectionButton` and amount views in CoreUI (`FormControls.swift`). Split mode keeps its own over-total handling and is out of scope unless the review says otherwise. New strings need all 20 locales.

Penpot: add "— Validation" states to the pages "Add Transaction" and "Favorites".
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Decision recorded in the task notes on whether a favorite needs a category or a name or category
- [ ] #2 Penpot Validation states for Add Transaction and Add Favorite agreed before implementation (Light and Dark)
- [ ] #3 No validation highlight appears on either sheet before the first save attempt
- [ ] #4 Save stays tappable while the form is incomplete, and a tap with missing fields doesn't save
- [ ] #5 After a failed save, every missing required field shows a Money.negative outline and a text message; optional fields (Add Transaction category, favorite amount, name) are never highlighted
- [ ] #6 Add Transaction with no amount tints the amount and shows a message, without outlining the card
- [ ] #7 A transfer with the same From and To account says the accounts must differ, on both sheets
- [ ] #8 Each highlight clears as soon as its field is filled, without another save attempt
- [ ] #9 A failed save plays an error haptic and VoiceOver announces what is missing
- [ ] #10 With no accounts, the account button leads to creating an account
- [ ] #11 New strings have all 20 locales; unit tests cover the validation rules and UI suites cover failed save and clearing on both sheets
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot and the UI suite passes (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
