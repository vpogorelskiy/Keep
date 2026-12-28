---
id: KEEP-145
title: 'Android screens, batch 2: Home (Favorites), Budgets and Overview with charts'
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-28T17:55:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-135
  - KEEP-143
  - KEEP-140
type: feature
project: android
ordinal: 22000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
The Home, Budget and Overview tabs work on Android against real storage, sharing views and view models with iOS.

### Scope
- **Make Favorites, Budgets and Overview build under Skip.** Their view models are Combine-free after KEEP-135.
- **Charts:** Swift Charts isn't available on Android. The 2 chart files in Overview (donut, line) get an Android implementation through `ComposeView` with a Compose chart library (choose in the plan: Vico or a small hand-drawn Canvas in Compose), fed by the same view-model data. Record the choice in an ADR or in the KEEP-113 ADR's follow-up section.
- **Home:** the Favorites grid and list layout, quick add, the month summary.
- **Budgets:** the plan editor and the category lines.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 On Android the Home, Budget and Overview tabs show the same numbers as iOS for the same .wg fixture
- [ ] #2 Overview's donut and line charts render on Android from the shared view-model data; the chart library choice is recorded
- [ ] #3 Android light/dark screenshots match the KEEP-143 Penpot boards; iOS screenshots and UI suites are unchanged
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
