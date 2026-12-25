---
id: KEEP-199
title: >-
  Category reads stop re-publishing the list, and the reload-loop workaround
  goes
status: To Do
assignee: []
created_date: '2026-12-23T20:55:00Z'
updated_date: '2026-12-25T16:13:00Z'
labels:
  - tech
  - ios
  - skip-branch
milestone: m-4
dependencies:
  - KEEP-135
priority: low
ordinal: 143000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Follow-up to KEEP-135 (review discussion). `CategoryRepositorySQLiteImpl.getCategories()` reads the categories and then calls `categories.reload()`, so every read sends the list to every observer (the doc says "Also publishes the result"). `getTopLevelCategories()` and `getSubcategories(parentId:)` go through it too. The Budget month and Overview load categories, which makes the categories stream emit again, which they treat as a data change and reload: a loop, every 300 ms. KEEP-135 stops it in the readers: `AsyncStream.forEachChange` drops equal repeats and `Debouncer` batches triggers (`BudgetViewModelDeps+MonthDataChanges.swift`, `OverviewViewModel.observeDataChanges`). That keeps the symptom away but every other reader of the categories stream still redraws on each read, and any new reader has to know the trick.

### Goal
A read doesn't publish. Likely cause to confirm first: `ObservedQuery` starts with `initial: []` and the read is what fills it, so the first observer would otherwise see an empty list. Proposed fix: `ObservedQuery` loads its first value itself when the first stream is made (or at init), so `getCategories()` becomes a plain read; writes keep reloading. Then check whether the equality filter in the readers can go, keeping the debounce for bursts of real changes (a sync).

### Notes
- Check the other repositories for the same "read also publishes" shape (`grep -rn 'reload()' ios/Packages/Services/SQLiteStore`) and list them in the plan.
- Observers that relied on the read to get their first value (the categories use cases, `.updates()` bridges, Favorites, Overview, Budgets, Transactions) need tests for the first value.
- Storage rules: `.claude/rules/ios/storage.md`; stream design: ADR 0074 (KEEP-133 update, `ObservedQuery`).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 `getCategories()`, `getTopLevelCategories()` and `getSubcategories(parentId:)` send nothing to the categories stream; a test reads and asserts that no value arrives
- [ ] #2 A new observer of the categories stream still gets the current list first, also before any read or write (test)
- [ ] #3 Budget month and Overview don't reload after their own load, with or without the equal-repeat filter; the filter is removed where it only served this loop, and its comment and ADR 0074 text are updated
- [ ] #4 Other repositories with the same read-also-publishes shape are listed in the notes, and fixed or given their own task
- [ ] #5 Unit tests of SQLiteStore, Categories, Budgets, Overview, Transactions and Favorites pass
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
