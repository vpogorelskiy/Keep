---
id: KEEP-087
title: 'Shared access: end sharing from Keep (share sheet check, Delete Shared Budget)'
status: To Do
assignee: []
created_date: '2026-11-12T19:03:00Z'
labels:
  - sync
  - design
milestone: m-4
dependencies:
  - KEEP-017
type: feature
project: ios
ordinal: 73000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Follow-up to KEEP-017. iCloud Drive has no API to stop sharing a file without CloudKit, so in 1.0 the owner's destructive action is **Leave Shared Budget**: this iPhone switches to its own copy, the file stays in the owner's iCloud Drive and the people invited keep editing it. The confirmation points to Files (Show in Files) to remove their access, and the Shared access screen shows **Not shared** once sharing is stopped there (ADR 0038).

This task decides whether the owner needs a way to end sharing for everyone from inside Keep.

### 1. Device check (first)

On a real device with a shared budget (the simulator can't share), open the system share sheet from **Invite People** for a file that is already shared, and check:
- whether it shows the collaboration header with **Manage Shared File** (or similar), and whether **Stop Sharing** is reachable from there;
- what participants see afterwards (Keep: recovery screen with "missing" or "access denied"; Files: the item disappears);
- that the owner's Shared access screen switches to **Not shared** when they come back.

If Stop Sharing is reachable from the share sheet: rename Invite People to "Manage People…" (or add a row) and point the Leave confirmation to it instead of Files. Delete Shared Budget then adds little and can stay an idea.

### 2. Delete Shared Budget (only if the check fails or users ask)

A separate red row **Delete Shared Budget…** under Leave, never a switch inside it, with its own confirmation:
- everyone loses access; their phones keep the data they already have;
- the owner's other devices (iPad, Mac) need to reopen the budget (they land on the recovery screen);
- this iPhone switches to its own copy first (snapshot, then move to local, then move the file to the trash with file coordination).

Open questions: whether restoring the file from iCloud's Recently Deleted also restores the share (decides whether an undo can be offered); how participants' recovery screen should word a file the owner removed on purpose (iCloud reports it as missing, the same as a moved or deleted file).

Consider also offering "save as a new private file in the same place": a new file isn't shared in Keep's own folder, but a file in a shared folder (Choose Another Location) inherits the folder's sharing, so the app must check `ubiquitousItemIsShared` after saving.

Changing the "never change the shared file" rule needs ADR 0038 revised (with the rejected alternatives).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Device check done and recorded: whether Stop Sharing is reachable from Keep's share sheet, what participants and the owner see afterwards
- [ ] #2 Decision recorded: in-app path to end sharing (Manage People / Delete Shared Budget / none), with ADR 0038 updated if the rule changes
- [ ] #3 If Delete Shared Budget is built: separate destructive row and confirmation, snapshot and switch to local before deleting, unit and UI tests, Penpot board, 20 locales
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
