---
id: KEEP-071
title: Restore previous data and backups before replacing it
status: To Do
assignee: []
created_date: '2026-11-11T11:18:00Z'
labels:
  - sync
  - data
  - design
milestone: m-2
dependencies:
  - KEEP-017
type: feature
project: ios
ordinal: 59000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Split out of B13b (KEEP-017) on 2026-11-11: everything about backing up the data before it's replaced and restoring it. Depends on KEEP-017 (the incoming-file sheets and the Shared access screen this adds to) and builds on KEEP-064 (snapshots, ADR 0033). Background: the Calm Native mockup review (private history), section 1a ("Snapshot before replace").

**Mockups:** Penpot "Keep", page "Shared Access": the existing Join, Use on This iPhone and Open a Copy boards show Back Up My Data First and the "Snapshot kept for 30 days" row; KEEP-017 removes them for its PR. Restore Previous Data is still to be drawn.

### Today

- A snapshot of the current data is saved to Application Support/Snapshots before every action that replaces it (KEEP-064). There's no limit on their number; each is deleted after 30 days (at launch and before each new save) and Erase Data deletes them all. Users can't see, restore or delete them.
- Replacing the local file also keeps one `Documents/<name>.backup.wg` (`DocumentFileManager.replaceKeepingBackup`) with no expiry. Neither location is visible in Files.

### Behaviour changes (decided 2026-11-11)

1. **One snapshot only:** each new snapshot replaces the previous one. It expires after 30 days and is deleted by Erase Data.
2. **No other hidden copy:** replacing the local file no longer leaves a `.backup.wg`; leftover ones are deleted at launch. Update ADR 0033 ("the old one stays as `.backup.wg`").
3. **Restore Previous Data** in Settings › Shared access (set up or not) when a snapshot exists: shows its date and transaction/account counts, with **Restore** and **Delete Snapshot**. It always restores into local storage; on a shared file it first leaves that file, with a confirmation, and never writes old data into it. Restoring snapshots the current data first, so a restore can be undone.
4. **Back Up My Data First** (CSV export) on the sheets that replace data (Join, Use on This iPhone, Use This File, Open a Copy), and the "Snapshot kept for 30 days · Restore it from Shared access" row on them.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 At most one snapshot is kept and no other hidden copy (no .backup.wg); it expires after 30 days and Erase Data deletes it.
- [ ] #2 Restore Previous Data is available whether sharing is on or off, shows the snapshot's date and counts, restores into local storage, never writes to a shared file, and can be undone.
- [ ] #3 The user can delete the snapshot from Restore Previous Data.
- [ ] #4 Join, Use on This iPhone, Use This File and Open a Copy offer Back Up My Data First (CSV export) and show the snapshot row.
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
