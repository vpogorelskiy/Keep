---
id: KEEP-098
title: 'Budgets: suggest planned amounts from past spending'
status: To Do
assignee: []
created_date: '2026-11-17T09:31:00Z'
updated_date: '2026-12-16T20:29:00Z'
labels:
  - data
milestone: m-5
dependencies:
  - KEEP-076
references:
  - KEEP-076
priority: medium
type: feature
project: ios
ordinal: 83000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Follow-up to KEEP-076 (Budgets). In 1.0 the plan editor starts with empty amounts. This task lets the user fill planned amounts from their own spending history: the average or median of past months, per category, for Everything else and for expected income.

### Behaviour (from the user, 2026-11-17)
- When creating a plan, the editor can suggest amounts based on past spending (average or median of recent months).
- **The app decides whether the existing data is enough** to suggest a value, and **tells the user** when it isn't (or when a suggestion rests on little data), instead of silently proposing a misleading number.
- **While editing an existing plan**, the user can apply the suggested (average) values: to all lines at once or to a single line.

### Notes from the KEEP-076 discussion (input, not decisions)
- Sufficiency is judged per category, not per user. Example rule to evaluate: at least 2 full months of history, and the category present in at least 2 of them.
- The median of monthly totals resists one-off large purchases; the average is easier to explain. Which one, or a choice for the user, is decided when this task starts.
- Show the source next to a suggested number ("From your last 3 months").
- Other budgeting apps on the market prefill budgets from history; see the KEEP-076 notes (2026-11-16) for the comparison.
- Later, a household questionnaire with local survey averages could cover users without history (Eurostat HBS / BLS CE bundled offline). Out of scope here unless decided otherwise.

### Data rules to keep consistent with KEEP-076
- The same transaction set as the Budget tab: split parents skipped, transfers ignored, drafts excluded.
- Conversion to the effective default currency, the most-specific-line counting, and rounding to whole units.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 When creating a plan, the editor offers suggested amounts for categories, Everything else and expected income, computed from past months (average or median, as decided at planning)
- [ ] #2 The app decides per line whether there is enough history; lines without enough data show no suggestion, and the user is told why (or that a suggestion rests on little data)
- [ ] #3 While editing an existing plan, the user can apply suggested values to all lines or to a single line
- [ ] #4 Suggestions use the same transaction set, currency conversion, counting and rounding as the Budget tab; unit tests cover sufficiency rules and the calculation
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
