---
id: KEEP-049
title: 'Accounts refinements: default account deletion, delete impact, form state'
status: To Do
assignee: []
created_date: '2026-11-07T09:17:00Z'
updated_date: '2026-12-16T20:27:00Z'
labels:
  - design
milestone: m-5
dependencies:
  - KEEP-007
references:
  - 'PR #25 (private history)'
documentation:
  - ios/doc/decisions/0025-account-types.md
  - ios/doc/UI_STRUCTURE.md
priority: medium
type: enhancement
project: ios
ordinal: 46000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Follow-up to KEEP-007 (B06 Accounts, PR #25): items from its code review that were deferred, plus two UX gaps in deleting accounts.

### 1. Deleting the default account (UX revision)
Today the default account can be deleted from the edit form, the swipe action and edit mode. The form leaves the deleted id in UserDefaults, and the app silently repairs it later: the Accounts list makes the first account the default on its next update, and `GetDefaultAccountUseCase` falls back to the first account. The user never chose that new default.

Direction: don't delete the default account directly. Explain that it is the default and let the user choose another default first, for example an alert with "Choose another default", which opens a picker of the remaining accounts, then continues with the delete. Decide what happens when it is the only account: allow deleting it, since no default is then needed, or block it. Agree the flow, with a Penpot mockup, before building it.

### 2. Show the delete impact
The delete confirmation ("Delete account X?" / "All transactions from this account will also be deleted") doesn't say how many transactions go with it. Show the count, e.g. "This also deletes 128 transactions.", with a plural string catalog entry in all 20 locales, and a message without a number when there are none. Applies to every delete entry point: edit form, list swipe and edit mode.

### 3. Account icon as an optional override (review advisory A10)
`AddAccountViewModel` keeps a private `isIconCustom` flag, recomputed by comparing ids, to decide whether the icon follows the type. Replace it with `iconOverride: String?`, so that `selectedIcon == iconOverride ?? selectedType.iconId`. Decide whether to save `nil` for "no override", so a saved account's icon keeps following later type changes. That is a stored-data change: today every account saves an explicit icon.

### 4. Form context API (review advisory A11)
`AccountFormContext` (AccountsApi) gains one setter and one getter per picker (type, currency, icon). Evaluate replacing them with a single form-state snapshot plus one update call. Do it only if it stays simple, and record the decision either way.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The default account can't be deleted without first choosing another default (or the agreed rule for a sole account); the stored default id never points to a deleted account
- [ ] #2 Every delete confirmation (edit form, list swipe, edit mode) states how many transactions will be deleted, with plural forms in all 20 locales and a no-count message for accounts without transactions
- [ ] #3 The account form's icon-follows-type logic uses an optional icon override instead of the isIconCustom flag; the decision on saving nil icons is recorded in the task notes
- [ ] #4 AccountFormContext is either simplified to a single form state or kept, with the reason recorded in the task notes
- [ ] #5 Unit tests cover the default-account rule, the transaction count and the icon override; the Accounts UI suite covers deleting the default account and the count in the alert
- [ ] #6 Penpot mockup for the default-account deletion flow agreed before implementation
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot and the UI suite passes (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
