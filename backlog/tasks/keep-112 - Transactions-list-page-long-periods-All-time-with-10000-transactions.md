---
id: KEEP-112
title: 'Transactions list: page long periods (All time with 10,000 transactions)'
status: To Do
assignee: []
created_date: '2026-11-19T21:40:00Z'
updated_date: '2026-11-29T16:25:00Z'
labels:
  - performance
milestone: m-5
dependencies:
  - KEEP-029
type: enhancement
project: ios
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Load the Transactions list in pages as the user scrolls, so long periods (All time, Year) with thousands of transactions open fast.

**Why:** KEEP-029 measured All time with 10,000 transactions on the simulator: the store answers in 1.37 s for 10,043 rows, and the tap-to-list time was 5–11 s (SwiftUI building ~10k rows). A Day holding the same rows was equally slow, so it's the row count, not the period. Overview is fine (0.03–0.07 s, SQL aggregates). Measurement details in KEEP-029's notes.

**Starting point:** `TransactionRepository.getTransactionPage(_:)` (keyset paging) already exists; the period totals already come from `getTransactionSummary`, independent of paging. Search results, drafts and day-section totals need a decision (day totals are summed from shown rows today).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Opening All time with 10,000 transactions shows the first rows in under 1 s on a current iPhone; more rows load as the user scrolls
- [ ] #2 The summary card shows the totals of the whole period, not of the loaded pages
- [ ] #3 Search, drafts and day headers keep working with paged loading; the measured result is recorded in the task notes
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
