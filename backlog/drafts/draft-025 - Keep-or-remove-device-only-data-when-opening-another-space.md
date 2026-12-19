---
id: DRAFT-025
title: Keep or remove device-only data when opening another space
status: Draft
assignee: []
created_date: '2026-11-17T09:46:00Z'
updated_date: '2026-11-18T10:03:00Z'
labels:
  - data
  - ux
dependencies:
  - KEEP-077
references:
  - ios/doc/decisions/0041-recurring-rules.md
  - ios/doc/decisions/0037-drafts-local-only.md
type: enhancement
project: ios
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Follow-up from KEEP-077. Opening another space file or a space copy (`OpenSharedFileUseCaseImpl`, `OpenSpaceCopyUseCaseImpl`) deletes all device-only data tied to the previous file: drafts, private recurring rules and per-device reminder settings; reminders are then rescheduled from the new file's shared rules. That loses data the user may want when the new file is really the same space (a copy, a restored backup, the same file moved).

### Goal
Detect whether the newly opened space is compatible with the current device-only data and let the user choose:
- Compatible when it is the same space (same document id or lineage) or matches closely enough (the same set of accounts and categories referenced by the drafts and private rules, and matching shared recurring rules).
- If compatible: ask whether to keep or delete the drafts and private rules (and reminder settings); keep by default.
- If not compatible: delete as today.

### Open questions
- What identifies "the same space" (document id, file lineage, account/category id overlap threshold)?
- UI for the choice (alert vs sheet) — needs a Penpot mockup.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Opening a space that matches the current device-only data asks the user whether to keep or delete drafts, private recurring rules and reminder settings
- [ ] #2 Opening an unrelated space deletes them as today
- [ ] #3 The compatibility rule is documented in an ADR and covered by unit tests
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
