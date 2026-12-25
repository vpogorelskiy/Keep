---
id: KEEP-200
title: Overview's debounced reload runs inside the observing task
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
ordinal: 144000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Follow-up to KEEP-135 (type-design review, Advisory). `OverviewViewModel.observe()` creates a `Debouncer` whose action starts an unstructured `Task { await self.refresh() }`. Cancelling `.task` (leaving the screen) cancels the debouncer's pending delay, but a reload that already started keeps running and writes `breakdown`, `trends` and `isLoading` after the screen is gone. `Debouncer` also depends on its owner calling `cancel()`: its pending task doesn't hold `self`, so releasing it drops nothing (documented in KEEP-135).

### Goal
Make the debounced action `async` and run it inside the debouncer's pending task, so `cancel()` and cancelling the observing task also stop a running reload. Check the same shape in `BudgetViewModel` and `BudgetMonthCardViewModel`, whose action calls `reload()` (it stores its own `loadTask`, so probably fine; confirm). Alternative if `Debouncer` should stay synchronous: store the reload task in the view model and cancel it when `observe()` ends.

### Notes
- `Debouncer` is in CoreUtilities (`Streams/Debouncer.swift`) with tests; `OverviewViewModel.loadData()` already cancels the previous load, so only the leaving-the-screen case is open.
- A related, smaller point: `Overview.observe()` creates the four data streams inside a child task, so their creation order relative to the first load depends on scheduling; create them in `observe()` before `await refresh()`.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Leaving Overview (cancelling `.task`) stops a debounced reload that is already running, and nothing is written to the view model afterwards (test with a gated load)
- [ ] #2 `Debouncer`'s contract for cancelling a running action is stated in its doc and covered by its tests
- [ ] #3 Budget and Budget month cards are checked for the same case; the result is in the notes
- [ ] #4 Overview's data streams are created before its first load, not inside a child task
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
