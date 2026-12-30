---
id: KEEP-142
title: >-
  Android space file through the Storage Access Framework: open, create,
  merge-retry
status: Done
assignee:
  - '@claude'
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-30T11:21:00Z'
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
  - https://github.com/vpogorelskiy/Keep/pull/32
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
- [x] #1 On Android the user can create a new space file or open an existing .wg file through the system picker, and the app reopens it after a restart (persisted permission)
- [x] #2 Changes from another device (iOS via a file both can reach, or a second emulator) merge into the open space after resume or refresh
- [x] #3 A write that races with an external change is merged and retried; a unit test covers the retry loop and its limit
- [x] #4 Permission lost, file gone and corrupt file each show a defined state and are logged and tracked; the notes list what the user sees
- [x] #5 docs/contracts/sync-document.md covers what an SAF writer must do
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [x] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [x] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [x] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Branch = origin/skip, PR into `skip`. Status: waiting for the user's approval of D1-D9. The file extension is `.keep` (the ACs still say `.wg`).

## What exists already
- The merge-and-retry loop (`AutomergeStoreImpl.saveDocument`, 3 retries) and `ConditionalWriteTests`: AC3's core. No SAF provider, picker, sharing screen or recovery screen on Android.
- Found while planning: when a write fails, the edit is only in memory and SQLite. If the app is then killed, the next open finds reflected heads the file doesn't have, rebuilds SQLite from the file and the edit is lost. On iOS iCloud's local copy hides this; SAF has none.

## Decisions
- **D1 Package `Services/DocumentFileStorage`** (new, Foundation only, never imports Automerge): `DocumentSpaceFileProvider` and `DocumentSpaceFile`, written against a small protocol `DocumentAccess` (metadata, read, write, take/release/has permission, observe). It delegates the local file to `LocalSpaceFileProvider`. All logic is tested on iOS and Android with a fake; `skip android test` starts no JVM, so JNI code can't be unit-tested.
- **D2 Android calls in one small Kotlin class** in the app module (`#if SKIP`, bridged, as skip-android-bridge's `UserDefaultsAccess`), over `ContentResolver` and `DocumentsContract`; Swift `AndroidDocumentAccess` maps its results. Fallback if bridging bytes fails: `AnyDynamicObject`, as `DeviceLocale`. Rejected: everything through `AnyDynamicObject` (untyped, checked only at run time).
- **D3 Pickers** are Android's `PlatformPresenters` (ADR 0082), set at the root. Export = `ACTION_CREATE_DOCUMENT`, then copy the temporary file into the new document; open = `ACTION_OPEN_DOCUMENT`. CoreUI gets open-picker variants without `UTType`. MIME type: create with `application/octet-stream`, open with `*/*`, then check the content (providers don't know `.keep`). Share sheet: KEEP-146.
- **D4 Version = SHA-256 of the bytes** (`SHA256Hasher`). Last-modified and size may be missing or too coarse; they are only the cheap check while polling. Reads are repeated when the metadata changed during the read, so another app's half-written file isn't taken as corrupt.
- **D5 A working copy per linked file in app storage**, written atomically *before* every write to the shared file and kept until unlink. It covers a failed write, an exhausted retry, a crash in the middle of a write (SAF writes truncate first, they aren't atomic) and another writer overwriting ours.
  - On open it is offered through the existing `conflictCopies()`, so the store merges it and saves; no new merge code. It is merged only when it shares history with the file.
  - A shared file that is unreadable *and* a strict prefix of the working copy is our own torn write: it is written again. Any other unreadable file is never touched (ADR 0033).
  - Not the journal ADR 0033 rejected: it is the same document's history, for the same file, merged by the CRDT.
- **D6 A write that can't reach the shared file is not a failed save.** `SpaceFile` gets `keepsUnwrittenChanges` (false on iOS). When true, the store tracks the error, sends `SyncStatus.error` and returns normally; today's `saveFailed` would make the form say it didn't save, and saving again would duplicate the transaction. Retried on resume, on the timer, on the next save and on close.
- **D7 Remote changes:** check on resume, every 30 s while in the foreground, and on `ContentObserver` events. `recheck` delivers the new bytes for merging (iOS gets that from UIDocument). After a merge the file is written back only if it lacks something of ours, otherwise two devices echo each other's writes. This is a change in shared code: iOS also skips that redundant write.
- **D8 Screens are the shared ones.** Build `SharedAccess` for Android and move `DocumentRecoveryScreen`, its view model and `DocumentOpenCoordinating` from AppUI to SharedAccess/SharedAccessApi (AppUI doesn't build for Android). iOS looks and behaves the same. Entry on Android: a Shared access row in the placeholder Settings sheet until KEEP-146.
  - Android hides Invite People, Show in Files and the owner rows. A picked file maps to the existing Join / Switch / View only sheets. `isFileURL` guards accept `content://`.
  - iCloud and iPhone wording gets Android variants (about 15 strings, 21 locales), as `design/android.md` does with "Save to New File".
  - Rejected: separate Android screens (two flows to keep in step; KEEP-146 would delete them).
- **D9 Same rules as iOS when the shared file can't be opened:** the blocking recovery screen (ADR 0033), also when the provider is offline at launch. Phase 5 checks how often the Drive app causes that; if it is common, opening from the working copy becomes a follow-up.

Out of scope: opening a `.keep` file from another app (intent filter), sharing the file from Keep (KEEP-146), Drive's API (KEEP-154).

## Phases
1. **Provider:** `DocumentFileStorage` with tests, seam additions (D6, D7), Android block, umbrella, CI test list, module-graph lint.
2. **Android side:** `DocumentAccess` in Kotlin/Swift, link stored with the persisted permission, provider registered, timer and observer, `DocumentOpener` exposes the recovery situation.
3. **Pickers and SharedAccess on Android:** presenters, package builds under Skip, create / open / switch / leave, strings.
4. **Recovery screen** moved and shown on Android; "not saved" line.
5. **Checks and docs:** emulator runs, Google Drive app, contract, ADR 0085, READMEs, AGENTS.md; then PR, iOS and Android test runs.

## Failure paths
All are logged; those marked (t) are tracked `layer: automerge`.

| Failure | User sees |
|---|---|
| Permission revoked, file deleted or moved (t) | Recovery screen: Try Again, Save to New File, Open Another File, Use Local Storage |
| Provider offline at launch (t) | Recovery screen; retried on resume |
| Provider offline while open, read fails | Nothing; the document stays open, next check retries |
| Write fails or 3 retries used up (t) | The edit is kept; Shared access status card says it isn't in the shared file yet |
| Working copy can't be written either (t) | `saveFailed`, the form's own error, as today |
| Corrupt file (t) | Recovery screen; the file isn't touched |
| File without write access | Existing View only sheet (open a copy) |
| File from a newer Keep, or not a Keep file | Existing incoming-file sheets |
| Picker cancelled | Nothing |
| New document created but copying into it fails | Existing "failed" alert; the empty document is deleted, best effort |

New UI is one state only: the "not saved" line on the status card (text to be approved with the strings).

## Tests per AC
- **AC1:** provider tests (link survives a new provider instance, permission taken and released); emulator: create, open, force-stop, reopen.
- **AC2:** provider tests (poll, resume, unchanged file isn't read, no echo write); emulator: change the file with a document written by the iOS app, then resume.
- **AC3:** existing `ConditionalWriteTests`, plus the SAF file over the real store: race, limit reached keeps the edit, edit survives a restart, torn write repaired, foreign corrupt file untouched.
- **AC4:** a test per table row with the fake; coordinator tests; emulator: delete, corrupt and revoke; light and dark screenshots against the Space Recovery Android board.
- **AC5:** the contract gets a "Writers without atomic or conditional writes" section: read-merge-write, whole-file writes, keep a working copy, re-merge on open, what is and isn't guaranteed, MIME type.
- iOS regression: `SharedAccess`, AppUI, AutomergeStore, AppleFileStorage and Integration tests; the recovery and sharing UI suites and screenshots unchanged.

## Risks
- `SharedAccess` may hit SkipUI gaps (sheets with fitted height, text fields). Gaps go in the notes; a large one is raised before working around it.
- How providers report a deleted file or being offline differs; the mapping is settled on the emulator in phase 2.
- Scope 6 needs an emulator or phone signed in to Google Drive, which the user has to do.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-28: the user approved the plan, D1-D9 as written (shared screens, a write that can't reach the shared file isn't a failed save, recovery screen when offline at launch, no redundant write-back on iOS either).

Phase 1, deviations from the plan:
- D4: the version is a counter that goes up when the document's bytes differ from the last ones seen, not a SHA-256. The provider keeps those bytes anyway to recognise its own interrupted write, so comparing them is simpler and exact.
- D4: metadata counts as proof of an unchanged document only when the modification date is more than 3 s old; providers round dates.
- D5: moving to local storage merges the kept copy before unlinking removes it (AutomergeStore, migrateToLocal). Without it, changes that never reached the shared file were lost when the user chose local storage right after a restart.
- D6: the seam's property is called hasUnwrittenChanges.
- Accepted: opening a copy of another file locally removes the old link and with it the changes the old shared file never got; closing it tries to write them once.

Correction to the last phase 1 point: it is the agent's choice, not yet confirmed by the user. Open question: should opening a copy of another file locally keep the changes the old shared file never got?

Phase 1 checks: iOS tests of SharedFileStorage, AutomergeStore, LocalFileStorage, AppleFileStorage and Integration, Android tests of SharedFileStorage, AutomergeStore and LocalFileStorage (emulator), fastlane lint, the iOS app build and the Android build of the shared packages all pass.

Phase 2 (Android side) written: DocumentResolver (Kotlin through Skip) and AndroidDocumentAccess, DocumentSpaceFileProvider registered over the local one, SharedDocumentMonitor (every 30 s and on change reports, only in the foreground), DocumentOpener.needsRecovery.
- DocumentOpener no longer rebuilds the local file when a shared file is linked: the rebuild would have removed the link.
- A read waits at most 30 s for the other app; a write always runs to its end, so two writes can't mix.
- Checked: the Android app builds, fastlane lint passes, and on an emulator the app starts and opens its local space. Not checked yet: anything on a real SAF document, which needs phase 3's picker.
- For phase 3: creating a shared file sends no availability change, so start the monitor after it.
- For the emulator runs: a recheck holds the write gate while it reads, so measure how long saves wait with a slow provider.

Package renamed from SharedFileStorage to DocumentFileStorage before phase 3 (approved by the user in the milestone's planning session): KEEP-203 will sort the packages into shared/, ios/ and android/ folders, where "Shared" would mislead. The types keep their names. The package stays in ios/Packages until KEEP-203 moves it. The phase 1 checks above were run under the old name.

Checks after the rename: fastlane lint, iOS tests of DocumentFileStorage (33) and Integration (96, one skipped), Android tests of DocumentFileStorage (33, emulator), the Android build of the shared packages and the Android app build all pass.

2026-12-29, the user decided the open question of phase 1: opening another space file to use it as the local one replaces the local one and never merges; the previous local file's data is completely removed. So Keep's copy of changes the old shared file never got goes too (closing the old file still tries to write them there once).
- openCopyLocally no longer shares migrateToLocal: it merges no kept changes into the copy, leaves no .backup file of the old local file (iOS too) and puts the old local file back when the copy can't be opened.
- An open local document is closed without writing, before the copy is first saved, so it can't bring old data back.
- Moving a shared space to local storage is unchanged: it still takes the kept changes along and leaves a backup of the old local file (KEEP-071 removes that one).

Checks of the replace change: iOS tests of AutomergeStore, DocumentFileStorage, StorageApi and Integration (268, 3 skipped), Android tests of AutomergeStore and DocumentFileStorage (emulator), fastlane lint, the Android builds of the shared packages and the app all pass.
Asked, not answered yet: does the 30-day snapshot taken before a replace (ADR 0033, KEEP-071) stay, and should opening a copy also delete the old space's favorites and unused tags? Both stay for now.

2026-12-29, the user answered: the 30-day snapshot stays; opening a copy also deletes the old space's favorites and unused tags; phase 3 may start.

Phase 3: The pickers are AndroidPlatformPresenters over the activity result API; CoreUI's picker modifiers take a DocumentType instead of UTTypes. SharedAccess builds under Skip, and SharedSpaceStorage (.iCloudDrive / .pickedFile) decides which rows and texts its screens show. OpenSharedFileUseCaseImpl and ConfigureCloudSharingUseCaseImpl moved from Settings to SharedAccess. A failed switch to a newly linked file now restores the link from before (both platforms): otherwise the next launch opened the broken file. Android text variants (keys *.picked_file.*) are English drafts until the user approves them; then they get all 21 locales.
Found, not changed: Erase all data keeps unused tags and recent tags (EraseDataUseCaseImpl).

Phase 3 verified on an emulator with the system picker and Downloads: share a space, relaunch (link kept), leave, join, refuse a damaged file. Not tried: Google Drive, a view-only file, switching between two shared files; the "up to date" toast can't be reached yet (Join is hidden while linked and the app isn't registered for files from other apps). android/scripts/build.sh exits 0 even when the iOS host pass fails to compile: read the log for errors. The Android texts (PickedFile enums) are English only until approved; then add them to the xcstrings in every locale.

Phase 4 (recovery screen, "not saved" line):
- The recovery screen, its view model and texts moved from AppUI to SharedAccess (`Presentation/DocumentRecovery/`). AppUI and the Android shell use them through `DocumentRecoveryHandling` and `SharedAccessViewsFactory.buildDocumentRecoveryScreen()` (SharedAccessApi).
- Android: `DocumentOpener` implements `DocumentOpenCoordinating`; `MainTabView` lays the recovery screen over the whole app and closes open sheets. After "Save to New File" the only action is Done (no share sheet for a picked file).
- Shared access says when the latest changes aren't in the space's file yet (order: offline, syncing, not written, up to date).
- `DocumentSpaceFile`: unchanged metadata counts as "unchanged" for at most 5 minutes, then the document is read anyway. Some apps write past the provider, so its size and date stay old.
- New text `sharedaccess.recovery.picked_file.save_new` ("Save to New File", from design/android.md) in 21 languages.

Checked: iOS tests of SharedAccess, AppUI, Integration (263 run, 262 passed, 1 skipped) and DocumentFileStorage (45 passed); iOS recovery screenshots taken, 4 of 8 looked at; lint and catalogs; Android build of the shared packages and the app; Android tests of AutomergeStore and DocumentFileStorage. On the emulator with a file in Downloads: deleted file, damaged file (left untouched), recovery on resume once the file is good again, sheet open while the file disappears, Try Again, Save to New File, Open Another File, Use Local Storage, dark, German.

Not checked yet (phase 5): Google Drive, a slow provider, a view-only file, switching between two shared files, the "not saved" line in the running app (unit test only).

Known limits: a picker result is lost if the system ends the app meanwhile; a check holds back writes while it reads; Android shows nothing while a slow document opens after Join; Save to New File suggests the name `keep.keep`.

Phase 5, slow storage (checked with a throwaway test provider on the emulator, 6 to 25 s per read):
- Found: the Add form stayed open for the whole read (8 s), and joining showed nothing for 6 s.
- Fixed: a save waits only for the working copy, and the file is written in the background (`SpaceFile.keepChanges()`, `BackgroundWrites`); a changed file is read before the check that holds back saves (`readOpenFileAhead()`); the "Opening your data…" overlay moved from AppUI to SharedAccess and shows on Android too.
- A test found that leaving a space could delete the copy a write was just saving, so the last change didn't reach the file. Fixed (`WorkingCopyStore` locks, an open document's copy goes when it closes).
- Checked: refused writes ("Not saved to the file yet. Trying again."), app killed before the write and reopened (the change reached the file), "Syncing…", view-only file (Open a Copy offered), slow file while joining ("Downloading…"), leaving and joining another file.
- Shared access offers no switch while a space is shared: leave first, or Open Another File on the recovery screen.
- With the keyboard open, the name sheet hides Choose Location until the keyboard is closed (SkipUI sheet height).
- Docs: ADR 0085, contract section "Writers without atomic or conditional writes", READMEs.
Still open: Google Drive (needs a signed-in account).

Google Drive's app as the provider (emulator, 2026-12-30; this task's ADR is now 0086, KEEP-145 took 0085): create about 2 s, save about 0.5 s, reopen, leave and join ("Can edit"), edit and restart in airplane mode all work: Drive keeps its own copy on the device. A new version uploaded on drive.google.com was merged into the open space when Keep came back to the foreground.
Not finished: the same file changed offline in Keep and on the web at once (the emulator closed before the second upload), and how soon a change arrives while Keep stays open.
The full iOS test run after merging skip was stopped before it finished; it still has to run.

Google Drive 2.23.251 (from 2023, the emulator image's version), the same file changed offline in Keep and on the web (2026-12-30): six seconds after going online Drive uploaded Keep's version over the web's one, by its log: no second copy, no warning. After that every upload of the file failed inside Drive ("is not a pending upload") and stayed at "Waiting to upload", also after a restart of Drive's process and a new save; Cancel upload did nothing. Keep showed "Synced just now" meanwhile, as the provider had accepted the save. Repeating it with a current Drive on an emulator with the Play Store.

Google Drive 2.26.502 (current, emulator with the Play Store, 2026-12-30): online saves reach Google. The same file changed offline in Keep and on the web: Drive again uploaded Keep's version over the web's one, no second copy, no warning; uploads kept working afterwards (about 18 s), so the stuck uploads were seen only with 2.23.251. A web version that had the lost change was merged with Keep in the foreground within 2 minutes and the combined version written back to Drive: nothing lost. Known limit: "Synced just now" means the provider took the change, not that Drive uploaded it; SAF doesn't tell. The Drive check is finished; ADR 0086 has the results.

Acceptance criteria, how they were verified (the file extension is .keep, not .wg):
- #1 and #2: on the emulator with the system picker, a file in Downloads, a test provider and Google Drive. The other device's changes came from versions of the file made by another Keep session and uploaded on drive.google.com; no iOS device was used.
- #3: testSave_RemoteChangedSinceOpen_MergesRetriesAndPublishesTheChange and testSave_RemoteKeepsChanging_GivesUpWithSaveFailedAndTracksIt (AutomergeStore), DocumentSpaceFile's write tests.
- #4, what the user sees: permission lost, file gone, damaged file: the blocking recovery screen (Try Again, Save to New File, Open Another File, Use Local Storage), and a damaged file is left as it is; no connection: "Offline, changes will sync later"; a refused write: "Not saved to the file yet. Trying again.", with the change kept on the device; a view-only file: Open a Copy. Failed opens and saves are logged and tracked by the store.

After merging skip (KEEP-144, KEEP-145, KEEP-204): Android build of the shared packages and the app, Android tests of AutomergeStore and DocumentFileStorage, lint and the catalogs pass. The iOS unit tests run after the review of the PR. The user decided on 2026-12-30 not to run the UI tests.

Definition of Done: #1 the iOS unit tests of the touched packages passed after each phase; after the last merge of skip the iOS app and all test targets build, and the unit tests run once more after the review. #2 the recovery screen's screenshots (4 of 8 looked at) are from before the opening overlay moved and before the merge of skip; the UI tests compile and, as the user decided, weren't run.

Review full 2026-12-30: 2 Critical, 15 Important (7 test-gap, 3 persistence, 2 comments, 1 concurrency, 1 state, 1 silent-failure), 8 Advisory; added: rule lines in storage.md (empty file is unreadable, kept copies per space and never silently replaced, background work holds its own document)

Review fixes:
- Critical: a file left empty by an interrupted write opened as an empty space, because Automerge reads no bytes as a new document, and was then written over. Empty files are now unreadable on both platforms, and an interrupted write is brought back from the working copy.
- Critical: leaving a shared space deleted the unsent changes kept for every other space. It now removes only its own copy; erasing all data removes all of them (removeKeptChanges()).
- A kept copy that can't be read or merged is tracked and set aside instead of written over. A copy with unsent changes is no longer deleted after a later save couldn't keep its changes. An interrupted write is recognized also after a compacting save replaced the copy.
- The last write of a space is finished, with a merge, after the user switches to another one.
- Save to New File and the Share Space sheet stay disabled while Android writes the new file.
- Android: a picker that doesn't open or returns an unusable address is tracked (openPicker); no new message on screen.
- Tests for each, both critical ones seen failing first; missing error-tracking, cancellation and sync-status assertions added.
Lint or a rule: the two critical findings and the copy and background-write ones got rule lines; the others need judgment.
Left as they are: PlatformPresenters' default shareSheet, a test that would hang instead of fail when it breaks, PendingResult's place (style only). Copies of spaces never opened again stay on the device until all data is erased.

After the review fixes (e8b7fd69a): all iOS unit tests passed (3216 passed, 3 skipped), and so did the Android build and tests on GitHub. UI tests not run, as decided.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
The Android app keeps a space in a file the user creates or picks through the system picker (Storage Access Framework), also in another app's storage such as Google Drive. It reopens the file after a restart, merges other devices' changes and shows the same recovery as iOS when the file can't be opened.

What changed:
- New package DocumentFileStorage: reads, merges, writes and retries on a document without atomic or conditional writes, and keeps a working copy, so no change is lost when a write fails or is overwritten. The Android calls (resolver, picker, monitor) are in android/Sources/Keep.
- AutomergeStore: a save returns once the change is kept on the device; the shared file is written in the background. Files that keep no copy (iOS) are written as before.
- SharedAccess builds for Android and now holds the recovery screen, the opening overlay and the use cases for shared files, moved from AppUI and Settings.
- CoreUI's document pickers take a DocumentType instead of UTType.
- Opening another space's copy as the local one replaces the local space completely, on iOS too.
- ADR 0086, the contract section on writers without atomic writes, READMEs.

Verified: unit tests per phase on iOS and Android, both Android builds, lint; on the emulator with a slow, refusing and read-only test provider and with Google Drive 2.23.251 and 2.26.502.

Known limits: "Synced" on Android means that the storage app has the change, not that it uploaded it; Drive uploads the device's version over a newer one after an offline conflict, which the next check of the other device repairs; a picker result is lost if the system ends the app meanwhile; another shared space can be opened only after leaving the current one.
<!-- SECTION:FINAL_SUMMARY:END -->
