---
id: KEEP-186
title: 'Currencies: pinned row disappears after the Pin/Unpin swipe'
status: To Do
assignee: []
created_date: '2026-12-15T13:10:00Z'
updated_date: '2026-12-19T14:53:00Z'
labels:
  - currencies
milestone: m-4
dependencies: []
references:
  - >-
    ios/Packages/Features/Currencies/Sources/Currencies/Presentation/Views/CurrenciesScreen.swift
  - >-
    ios/Packages/Features/Accounts/Sources/Accounts/Presentation/Views/AccountsScreen.swift
priority: low
type: bug
project: ios
ordinal: 130000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Swiping Pin (or Unpin) on a currency moves its row into (or out of) the Pinned section. The row disappears and comes back only later, so for a moment it's missing from the list. The user confirmed it on a device on 2026-12-15.

Cause (found in KEEP-183 for the Accounts list's "Set as Default" swipe): the swipe button's action changes the data right away (`withAnimation { viewModel.togglePin(currency) }` in `CurrenciesScreen.pinButton`), so the list moves the row while its swipe actions are still closing, and the List drops that row. A next-runloop dispatch did not help. Waiting until the swipe has closed (about 0.4 s) before the animated change did fix it. Recorded on the simulator with animations on.

Fix: reuse the KEEP-183 approach (`AccountsScreen.setDefaultAfterSwipeCloses`), or extract a small shared helper into CoreUI if both screens use it. The context menu's Pin/Unpin doesn't swipe, so it may keep the immediate change.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 After swiping Pin or Unpin, the row moves animated between Pinned and its other section and never disappears from the list
- [ ] #2 The context menu's Pin/Unpin still works
- [ ] #3 Checked on the simulator with animations on (a screen recording of the swipe), and on a device
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
