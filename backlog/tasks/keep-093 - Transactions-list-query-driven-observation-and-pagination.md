---
id: KEEP-093
title: 'Transactions list: query-driven observation and pagination'
status: To Do
assignee: []
created_date: '2026-11-16T14:41:00Z'
updated_date: '2026-11-19T17:23:00Z'
labels:
  - transactions
  - performance
milestone: m-5
dependencies:
  - KEEP-045
references:
  - ios/doc/decisions/0039-local-store-sqlite-grdb.md
  - >-
    ios/Packages/Features/Transactions/Sources/Transactions/Presentation/ViewModels/TransactionsViewModel.swift
  - backlog/drafts/draft-001 - B03b-Search-filters.md
type: enhancement
project: ios
ordinal: 79000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
## Goal
The Transactions list follows one query (period, account, categories, search text): each change cancels the unfinished fetch and starts a new one, and the list updates itself when transactions change. No manual refresh. The list loads in pages.

## Why
- Today `TransactionsViewModel.refresh()` reloads everything when the screen appears, 300 ms after any store change (a Combine debounce), and after a draft is confirmed. Callers await it, and `reload()` waits for any newer load that replaced it (KEEP-045 review). The user wants no manual refresh: a new date, search or filter invalidates the running fetch.
- The list loads the whole selected period in one fetch. Long periods, custom ranges and a future "All dates" (DRAFT-001) need paging.
- KEEP-045 already gives the store what this needs: `observePage` / `observeSummary` (GRDB `ValueObservation`), keyset pages on `(date DESC, id DESC)` that can finish the last day (`TransactionQuery.completingDayIn`), and the period totals from `TransactionSummary`, which are right with only the first page loaded.

## Scope
1. **ViewModel:**
   - One query value (period, account, categories, search text).
   - Each new value cancels the current pipeline and subscribes to `observePage(query)` + `observeSummary(predicates, relativeTo:)`, e.g. with Combine `switchToLatest`.
   - Store changes re-emit through the observation, so the debounced `transactionsPublisher` sink and the reload after confirming a draft go away.
   - Accounts and categories come from their existing publishers instead of being re-read in `refresh()`.
   - Drafts stay on `observeDrafts`.
2. **Paging:**
   - First page with a limit, extended to the end of its last day.
   - "Load more" when the end of the list is reached continues from the page's cursor.
   - Per-day totals keep summing the displayed rows (they're whole days).
   - The summary bar shows the totals for the whole query.
3. **Screen:** `.task { await viewModel.refresh() }` becomes a one-time start; nothing awaits a reload. A loading indicator only for the first page and "load more" (check Penpot).
4. **Use cases:** `ObserveTransactionPageUseCase` and `ObserveTransactionSummaryUseCase` in TransactionsApi, plus mocks.
5. **Tests:** move TransactionsViewModel tests from `await refresh()` to waiting on published state (`waitUntil`). Add tests for query changes cancelling, observation updates, load more and summary totals.

## Out of scope
- DRAFT-001 filter UI (it builds on this query).
- Overview (already on SQL aggregates since KEEP-045).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Changing the period, account, categories or search text cancels the unfinished fetch; an older result never replaces a newer one (tested)
- [ ] #2 The list and its totals update by themselves after a transaction is created, edited, deleted, synced in or a draft is confirmed; TransactionsViewModel has no refresh()/reload() and no debounced store sink
- [ ] #3 The list loads in keyset pages that end on a day boundary; scrolling to the end loads the next page; day sections and their totals are complete
- [ ] #4 Income, expense and net come from TransactionSummary for the whole query, also while only the first page is loaded
- [ ] #5 TransactionsViewModel tests wait on published state, not on await refresh(); paging and cancellation are covered
- [ ] #6 Transactions UI tests pass; screenshots light/dark match Penpot for the list and its loading states
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
