---
id: KEEP-034
title: Manual device checks for budget file recovery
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
ordinal: 34000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Updated on 2026-11-09 for the recovery screen (KEEP-064). Run on real devices.

1. Evict the shared file with `brctl evict` and launch offline. The app shows its data and responds at once. With a form open, the recovery screen replaces it when the time limit is reached. A save made during the wait isn't stored.
2. Go online and tap Try Again. The screen closes, the data is intact, and the iCloud file was never emptied.
3. Replace the shared file with garbage bytes. The recovery screen appears and the file is unchanged. Save to New iCloud File creates a file with all the data, and the share sheet is offered.
4. Same broken file on a second device: Open Another File with the new file shows the overwrite prompt, and both devices then sync.
5. Delete the shared file while the app is running. The recovery screen appears on the next foreground.
6. Let Premium lapse with a healthy file. Nothing moves until a choice is made; Restore stays on the shared file; Continue with Local Storage moves the data and keeps a backup of the old local file.
7. Let Premium lapse with an evicted file while offline. The screen offers Try Again, Renew or Restore, and Use Local Storage; the link is unchanged until a choice is made.
8. Use Local Storage from a broken file, then open a budget file. The overwrite prompt appears, and a snapshot exists afterwards.
9. Close the app on one device, add a transaction on the other, wait for iCloud, then launch the first device. The new transaction appears shortly after launch.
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
2026-11-09: checks rewritten for the recovery screen (KEEP-064).
<!-- SECTION:NOTES:END -->
