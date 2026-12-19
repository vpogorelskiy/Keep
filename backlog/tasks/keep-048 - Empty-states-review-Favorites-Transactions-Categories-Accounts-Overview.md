---
id: KEEP-048
title: 'Empty states review: Favorites, Transactions, Categories, Accounts, Overview'
status: To Do
assignee: []
created_date: '2026-11-07T08:34:00Z'
updated_date: '2026-12-02T10:20:00Z'
labels:
  - design
milestone: m-5
dependencies:
  - KEEP-007
  - KEEP-008
  - KEEP-009
  - KEEP-010
project: ios
ordinal: 46000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Review and redesign the empty states of the five main screens, then bring the code in line with the result.
Related: the Calm Native redesign plan (private history) and the screen tasks KEEP-004 (Transactions),
KEEP-007 (Accounts), KEEP-008 (Favorites), KEEP-009 (Overview), KEEP-010 (Categories).

**Mockups:** Penpot "Keep", each screen's page ("Favorites", "Transactions",
"Categories", "Accounts", "Overview"). The empty-state boards don't exist yet; this task adds them as
"<Screen> / Empty / {Light|Dark}" (plus variants, see below).

### Goal

A new user, or a user looking at an empty period, always understands why the screen is empty and has one
obvious next step. All five screens look and read like one app.

### Today

- **Favorites, Accounts, Categories** use the shared `EmptyStateView` (CoreUI): a 60 pt SF Symbol, title,
  message and a button. It predates the Calm Native redesign.
- **Transactions** uses the system `ContentUnavailableView` (title and icon, no action) and
  `ContentUnavailableView.search` for a search with no results.
- **Overview** has its own inline view with different texts for Expense and Income.
- The redesign tasks already decided part of it: in Accounts the "Add Account" row is the only item when
  there are no accounts (KEEP-007), and in Favorites the "New Favorite" tile or row doubles as the empty
  state (KEEP-008). The CTA button in `EmptyStateView` may then be redundant.

### Cases to cover

| Screen | Cases |
|---|---|
| Favorites | No favorites, in Grid and List |
| Transactions | No transactions at all; none in the selected period; no search results |
| Categories | No categories of the selected type (Expense / Income); no search results |
| Accounts | No accounts |
| Overview | No expenses / no income in the selected period; no transactions at all |

### To decide in the review

1. One shared pattern for all screens (redesigned `EmptyStateView`, or `ContentUnavailableView`
   everywhere) and its anatomy: icon or illustration, title, message, action.
2. When the action is a button in the empty state and when it is the screen's own add row or tile.
3. What an empty *period* offers (switch to a period with data, add a transaction) compared with an empty
   *app*.
4. Copy: short, plain, consistent tone across screens.

Record the decisions in this task's notes before implementing; a new shared component gets an entry in the
CoreUI docs.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Penpot has Light and Dark empty-state boards for each of the five screens, covering every case in the table, on the screen's page.
- [ ] #2 The decisions (shared pattern, action placement, empty period vs empty app, copy) are recorded in the task notes.
- [ ] #3 All five screens use the shared pattern; Transactions and Overview no longer have their own empty views.
- [ ] #4 Every empty state names its reason and offers a next step (add the first item, change the period, type or search).
- [ ] #5 Empty-state copy is localized in all app languages.
- [ ] #6 Screenshot suites capture each empty state in light and dark, and each screen's UI suite checks its empty state and its action.
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot and the UI suite passes (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
