---
id: KEEP-142
title: >-
  Android space file through the Storage Access Framework: open, create,
  merge-retry
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-28T17:55:00Z'
labels:
  - android
  - sync
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-127
  - KEEP-130
  - KEEP-140
references:
  - docs/contracts/sync-document.md
  - ios/doc/decisions/0013-single-file-automerge-sync.md
  - https://developer.android.com/training/data-storage/shared/documents-files
type: feature
project: android
ordinal: 20000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
On Android, a space lives in a file the user picks or creates through the Storage Access Framework (SAF): local storage, an SD card, or any cloud app that offers a DocumentsProvider. It syncs through the sync-document core behind the provider seam from KEEP-127.

### Scope
1. **Provider implementation** (Kotlin through Skip's bridging, or Swift calling Android APIs; decide in the plan): `ACTION_OPEN_DOCUMENT` / `ACTION_CREATE_DOCUMENT`, persistable URI permissions (the Android counterpart of the iOS security-scoped bookmarks), reading bytes with a version token (last-modified plus size, or provider metadata), and writing.
2. **No coordinated writes** on SAF: write = read the current bytes → merge with the core → write. If the file changed in between (version check), merge again and retry, with a capped number of attempts. Document that this isn't atomic against another writer and what the CRDT merge guarantees then.
3. **Remote changes:** check on app resume and on a timer while open, plus a `ContentObserver` where the provider supports it.
4. **Screens:** the open / create / switch-space flow (SharedAccess) on Android, including permission-lost and file-gone errors (what the user sees, matching the iOS recovery screens where they exist).
5. **Contract:** add to `docs/contracts/sync-document.md` anything Android writers must respect (e.g. no partial writes; keep the conflict-copy naming if any).
6. **Check with the Google Drive app's provider:** writes through it can be delayed or produce conflict copies. Record the behavior; Drive-native sync is the Google Drive task.

### Failure paths
Permission revoked, file deleted or moved, provider offline, a write lost to a concurrent writer (retry, then a visible "couldn't save to the shared file" state with the data kept locally), a corrupt file (the same recovery as iOS).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 On Android the user can create a new space file or open an existing .wg file through the system picker, and the app reopens it after a restart (persisted permission)
- [ ] #2 Changes from another device (iOS via a file both can reach, or a second emulator) merge into the open space after resume or refresh
- [ ] #3 A write that races with an external change is merged and retried; a unit test covers the retry loop and its limit
- [ ] #4 Permission lost, file gone and corrupt file each show a defined state and are logged and tracked; the notes list what the user sees
- [ ] #5 docs/contracts/sync-document.md covers what an SAF writer must do
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
