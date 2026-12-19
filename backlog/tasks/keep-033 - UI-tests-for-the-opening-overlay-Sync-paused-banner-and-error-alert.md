---
id: KEEP-033
title: UI tests for the opening overlay and the recovery screen
status: To Do
assignee: []
created_date: '2026-11-06T14:12:00Z'
updated_date: '2026-11-09T15:42:00Z'
labels:
  - sync
milestone: m-2
dependencies:
  - KEEP-064
project: ios
ordinal: 33000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Retargeted on 2026-11-09: the "Sync paused" banner and the launch-time error alert are replaced by the recovery screen (KEEP-064).

Needs a launch argument that forces each `DocumentAvailability` and the premium-expired state.

Cover:
- no overlay at launch, and the app responds while the document opens;
- the overlay with Cancel when the user opens a file;
- the options shown in each case of KEEP-064's table;
- a failure dismisses an open sheet before the recovery screen appears;
- the screen can't be dismissed, and it closes once a valid file is open.
<!-- SECTION:DESCRIPTION:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot and the UI suite passes (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-11-09: retargeted from the Sync paused banner and error alert to the recovery screen (KEEP-064).
<!-- SECTION:NOTES:END -->
