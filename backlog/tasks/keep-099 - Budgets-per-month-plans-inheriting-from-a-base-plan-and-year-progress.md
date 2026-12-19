---
id: KEEP-099
title: 'Budgets: per-month plans inheriting from a base plan, and year progress'
status: To Do
assignee: []
created_date: '2026-11-17T09:32:00Z'
labels:
  - idea
  - data
  - sync
milestone: m-4
dependencies:
  - KEEP-076
references:
  - KEEP-076
priority: low
type: feature
project: ios
ordinal: 84000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Idea from the user (2026-11-17), a follow-up to KEEP-076 (Budgets), where one plan applies to every month. This task lets the user plan each month of a year and see the year's progress.

### The idea
- The user creates (or duplicates) monthly budgets across a year and sees **year budget progress**.
- Each month's budget can be **inherited ("childed") from a base budget**:
  - It inherits all the base budget's values and changes.
  - It adds or overrides only its own values.
- **Example:** the user creates a standard monthly budget for January. They then create child budgets for every month, or only some, adjusting just certain values, such as energy bills that vary from month to month.
- **Updating the base** later applies to all children, except the values a child has set itself.

### Options to consider (not decided; to be discussed and reviewed when this task is taken into progress)
- **Base as a month:** the base budget is a real month's budget (e.g. January), and other months are its children.
- **Base as a template:** the base monthly plan is a template not tied to a specific month, and every actual month is a child budget of that template.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Options (base month vs template, inheritance and override rules, sync model) are discussed and decided with the user before implementation, and the decision is recorded in the task
- [ ] #2 The user can create or duplicate budgets for individual months that inherit from a base budget and override only chosen values
- [ ] #3 Changing the base budget updates every inheriting month except the values that month overrides
- [ ] #4 A year view shows the year's budget progress across months
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
