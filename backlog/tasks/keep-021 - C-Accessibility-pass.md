---
id: KEEP-021
title: C Accessibility pass
status: To Do
assignee: []
created_date: '2026-11-06T14:12:00Z'
labels:
  - design
milestone: m-0
dependencies:
  - KEEP-007
  - KEEP-008
  - KEEP-009
  - KEEP-010
  - KEEP-013
  - KEEP-014
  - KEEP-015
  - KEEP-017
  - KEEP-018
  - KEEP-019
project: ios
ordinal: 21000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Phase C of the Calm Native redesign (the Calm Native redesign plan (private history)).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Contrast passes in both themes on every screen.
- [ ] #2 Dynamic Type works at XXL.
- [ ] #3 VoiceOver labels exist for icon-only buttons and icons.
- [ ] #4 Tap targets are at least 44pt.
- [ ] #5 Reduce Transparency has a fallback for glass.
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot and the UI suite passes (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
