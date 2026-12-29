---
id: KEEP-162
title: Erase data also deletes the backup file a repair leaves
status: To Do
assignee: []
created_date: '2026-12-06T12:03:00Z'
updated_date: '2026-12-29T20:34:00Z'
labels:
  - submission
  - tech
milestone: m-2
dependencies: []
references:
  - docs/legal/privacy-policy.md
  - >-
    ios/Packages/Features/Settings/Sources/Settings/Domain/UseCases/EraseDataUseCaseImpl.swift
  - >-
    ios/Packages/Services/AutomergeStore/Sources/AutomergeStore/DocumentFileManager.swift
priority: high
type: bug
project: ios
ordinal: 107000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Found while writing the privacy policy (KEEP-038, 2026-12-04).

**Problem:** when the app rebuilds or migrates the local space file, `DocumentFileManager.replaceKeepingBackup` first copies the old file to `<name>.backup.wg` in the app's Documents folder (`AutomergeStoreImpl.adoptRebuiltDocumentLocally`, `LocalMigrationService`). Settings › Erase data deletes the data, the favorites, drafts, private recurring rules and the 30-day snapshots, but not this backup. So the user's financial data stays on the device after they asked for it to be gone, until the app is deleted.

**Why:** "Erasing is a request for the data to be gone" (`EraseDataUseCaseImpl`). The privacy policy currently has to say that a backup can stay on the device; it should be able to say that Erase data removes everything the app keeps of the data on this device.

**Also check:** what else Erase data leaves on the device that comes from the user's data (for example the Apple Pay card-to-account mapping, which stores card names, or other UserDefaults values). List it in the notes and ask the user which of it should go.

When done, update `docs/legal/privacy-policy.md` (sections "Your financial data" and "Deleting your data").
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Erase data deletes the backup file left by a rebuild or migration, and a unit test covers it
- [ ] #2 A failure to delete the backup is logged and tracked, and doesn't stop the rest of the erase
- [ ] #3 The notes list everything else Erase data leaves on the device, with the user's decision for each
- [ ] #4 The privacy policy describes what Erase data deletes and what stays
- [ ] #5 Erase data also deletes the unused tags and the recent tags of this device; if deleting the unused tags fails, the erase stops before the snapshots are deleted, like the other steps; unit tests cover both
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Decided by the user (2026-12-29, found in KEEP-142): Erase data must also delete the unused tags and the recent tags. Today both stay: unused tags are in their own table of the local store (`TagRecord`), recent tags in UserDefaults (`UserDefaultsKey.recentTags`), and the forms can keep suggesting those names.

How: in `EraseDataUseCaseImpl`, before `deleteAllSnapshots()`, call `tagRepository.saveAll([])` and set `recentTags` to an empty list; pass `TagRepository` and `UserDefaultsStorageProtocol` in. No new storage code. `OpenSpaceCopyUseCaseImpl` does the same on the `skip` branch (KEEP-142).
<!-- SECTION:NOTES:END -->
