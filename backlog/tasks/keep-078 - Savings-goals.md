---
id: KEEP-078
title: Savings goals
status: To Do
assignee: []
created_date: '2026-11-11T20:30:00Z'
updated_date: '2026-12-16T20:34:00Z'
labels:
  - design
  - data
  - sync
milestone: m-4
dependencies: []
references:
  - docs/contracts/sync-document.md
priority: low
type: feature
project: ios
ordinal: 66000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Other budgeting apps on the market let users save toward a goal ("Vacation €2,000 by June"). A shared goal fits Keep's family use case well.

### Proposed behaviour

1. A **goal** has a name, icon, target amount and currency, and an optional target date.
2. **Progress source**, chosen per goal:
   - **Linked account:** progress is that account's balance (simplest; a dedicated savings account).
   - **Contributions:** transfers or transactions tagged to the goal add up.
3. Goals appear on the Accounts tab (a Goals section or card) with a progress ring, the amount left and, with a date, "€X per month to reach it".
4. Completed goals can be archived.
5. Goals sync with the shared file.

### Data

- New synced records → update `docs/contracts/sync-document.md` and write an ADR.

### Open questions

- Linked account only in v1 (recommended, smaller) or contributions too?
- Mockups in Penpot.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Users can create, edit, archive and delete a goal with a name, icon, target amount, currency and optional date
- [ ] #2 Goal progress follows the chosen source and is converted to the goal's currency
- [ ] #3 The Accounts tab shows goals with progress, the amount left and the monthly amount needed when a date is set
- [ ] #4 Goals sync through the shared document; docs/contracts/sync-document.md and an ADR are updated
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
