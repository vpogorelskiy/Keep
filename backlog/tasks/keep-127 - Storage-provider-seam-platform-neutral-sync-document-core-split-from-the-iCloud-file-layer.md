---
id: KEEP-127
title: >-
  Storage-provider seam: platform-neutral sync-document core split from the
  iCloud file layer
status: Done
assignee:
  - '@claude'
created_date: '2026-12-01T12:25:00Z'
updated_date: '2026-12-20T10:49:00Z'
labels:
  - tech
  - sync
  - android
  - skip
milestone: m-8
dependencies:
  - KEEP-120
references:
  - ios/Packages/Services/AutomergeStore/
  - ios/doc/decisions/0013-single-file-automerge-sync.md
  - docs/contracts/sync-document.md
  - >-
    backlog/drafts/draft-028 -
    Share-the-Automerge-sync-layer-upstream-to-automerge-swift-write-up-the-format-extract-later.md
  - backlog/tasks/keep-154 - Google-Drive-support-for-the-shared-file.md
  - https://github.com/vpogorelskiy/Keep/pull/1
type: chore
project: ios
ordinal: 4000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 0. **Base branch:** `main`. Framework-neutral: Google Drive (KEEP-154) and the extraction idea in DRAFT-028 need the same split.

### Why
`Services/AutomergeStore` mixes two things:
- **CRDT document code and the store**, which only need Foundation and Automerge: `AutomergeDiffWriter`, `AutomergeTree`, `DocumentValue`, `DocumentValueDecoder`, `AutomergeEntityReader`, `Tombstones`, `IncrementalDocumentEncoder`, `DocumentSchema`, `DocumentChangeExtractor`, `AutomergeStoreImpl`.
- **Apple file access:** `KeepDocument` (UIDocument), `KeepDocumentLifecycleManager`, `DocumentFileAccessor`, `DocumentConflictResolver` (NSFileVersion), `BookmarkStore`, `CloudSharingCoordinator`, `SpaceFileInspector`.

Android, a Google Drive provider and the product principle "provider-agnostic sync" (ADR 0013) need the first part without UIKit and behind a provider seam.

### Scope (revised 2026-12-14: the file layer moves out, the Automerge code stays)
1. A new package `Services/AppleFileStorage` takes the Apple file and iCloud Drive code: UIDocument, NSFileVersion conflict copies, bookmarks, security-scoped access, waiting for iCloud downloads, the sandbox file, and the iCloud facts of a file. It moves opaque bytes: it imports neither Automerge nor AutomergeStore.
2. `Services/AutomergeStore` keeps the document core (schema, reader, diff writer, tombstones, incremental save, change extraction), gains byte-level merging (remote contents, conflict copies), and keeps the store. It imports no UIKit, `os` or Apple file APIs. Combine stays until KEEP-133.
3. Provider protocols in `AutomergeStoreApi`, shaped for both kinds of provider:
   - `SpaceFileProvider` (where the space file is): resolve the current file, create or link a shared file, unlink and move to local, and read a file's facts.
   - `SpaceFile` (the opened file): read the bytes with a version token; write conditionally on the expected version (Drive ETag) or with the coordinated-write and conflict-version model (iCloud); list and discard conflict copies; report remote changes.
   Location parameters stay `URL` for now; a provider-neutral location type comes with KEEP-154.
4. `AutomergeStoreImpl` works only through the protocols, and Integration injects the Apple provider. Behavior stays the same.
5. An ADR for the seam, with the rejected alternatives: one package with `#if canImport(UIKit)`; one protocol per operation; extracting the Automerge core into its own package instead (the first plan).

### Out of scope
Implementing the Google Drive provider (KEEP-154) or the Android SAF provider (KEEP-142): separate tasks. Removing Combine from the store (KEEP-133).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 AutomergeStore imports no UIKit, os or Apple file APIs (UIDocument, NSFileVersion, bookmarks, file coordination), holds the schema, reader, diff writer, tombstones, incremental save and byte-level merge with their tests, including sync-document contract tests; AppleFileStorage imports neither Automerge nor AutomergeStore; lint enforces both
- [x] #2 iCloud file access is behind a provider protocol whose doc comment explains how a conditional-write provider (ETag) maps onto it
- [x] #3 No behavior change: fastlane build and test_all are green, the sync and document UI suites pass, and a manual two-device iCloud edit-and-merge check passes
- [x] #4 ADR, ios/doc/ARCHITECTURE.md, the package READMEs and .claude/rules/ios/storage.md describe the split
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
## Decisions (approved in principle on 2026-12-14; confirm the details below)

1. **Inverted split.** The Apple/iCloud file layer moves out into a new package, `Services/AppleFileStorage`. It also serves the local sandbox file and any file picked in Files, all through UIDocument, so it isn't named "iCloud". AutomergeStore keeps the Automerge core and the store, so its name stays accurate. A Google Drive provider becomes a sibling package, injected by Integration.

2. **Dependencies:**
   - **AppleFileStorage** depends on AutomergeStoreApi, StorageApi (`DocumentOpenError`, `AutomergeDocumentFileNaming`, `AutomergeICloudConfiguration`, ubiquity paths) and CoreUtilities. It doesn't depend on automerge-swift or AutomergeStore: it moves opaque bytes, and everything that parses or merges moves to the store. Today the file layer parses in four places, and each moves:
     - `KeepDocument.load` merges remote contents;
     - `DocumentConflictResolver` merges conflict copies;
     - `CloudSharingCoordinator.resetToNewDocument` creates the empty document;
     - `LocalMigrationService` reads the shared document, and `DocumentFileAccessor`'s recheck parses the file.
   - **AutomergeStore** depends on AutomergeStoreApi, StorageApi, Analytics, CoreUtilities and automerge-swift, but not on AppleFileStorage.
   - **AutomergeStoreApi** gains a dependency on StorageApi, for `DocumentOpenError`.
   - **Integration** registers `AppleFileStorage`'s provider and passes it to `AutomergeStoreImpl`.
   - `check_module_graph.py` enforces three rules:
     - AppleFileStorage imports neither Automerge nor AutomergeStore;
     - AutomergeStore imports no AppleFileStorage, UIKit, os or SwiftUI;
     - AutomergeStore's sources use none of `UIDocument`, `NSFileVersion`, `NSFileCoordinator`, `bookmarkData`, `startAccessingSecurityScopedResource` or `ubiquit*` (a grep).

3. **Two protocols in AutomergeStoreApi** (`@MainActor`, platform-neutral). There are two because the location and the opened file are different lifetimes; it is still not one protocol per operation.
   - **`SpaceFileProvider`**: where the space file is. Sketch; final names come during implementation:
     - `currentFile(initialContents:onDownloading:) async throws -> SpaceFile`: the linked shared file, or the sandbox file (created with `initialContents` if missing). It throws `.sharedFileUnreachable` for a link that doesn't resolve.
     - `file(at:onDownloading:)`
     - `createSharedFile(folderURL:fileName:contents:)` and `createSharedFile(destinationURL:contents:)`
     - `link(_:)` and `unlink()`
     - `replaceLocalFile(with:keepingBackup:)`
     - `writeTemporaryCopy(_:)` and `writeNewDocument(name:contents:)`
     - `facts(of:)` (`SpaceFileFacts`, from today's iCloud half of `SpaceFileInspector`)
     - `isLinked` and `linkedURL`
   - **`SpaceFile`**: the opened file.
     - `open() async throws -> SpaceFileSnapshot` (bytes plus a `SpaceFileVersion` token)
     - `write(_:expecting:) async throws -> SpaceFileWriteResult` (`.written(version)` / `.versionMismatch(snapshot)`)
     - `conflictCopies() throws -> [SpaceFileConflictCopy]` (bytes) and `discardConflictCopies(_:) throws`
     - `recheck() async -> SpaceFileRecheck` (`.unchanged`, `.gone` or `.contents(Data)`; the store parses it)
     - `close(discardingChanges:) async`
     - A delegate with three callbacks:
       - `spaceFile(_:didReceiveRemoteContents:) throws -> Bool`, synchronous, so iCloud's merge still runs inside `load(fromContents:)`;
       - `spaceFileContentsForWrite(_:) -> Data`;
       - `spaceFileShouldCompact(_:)`.
   - **The doc comment maps both write models:**
     - **Conditional write (Drive ETag, SAF):** `expecting` is the ETag. A 412 response becomes `.versionMismatch` with the remote bytes, and the store merges them and writes again (at most 3 retries, then `saveFailed`). Remote changes come from polling or push.
     - **Coordinated write (iCloud):** `expecting` is ignored and the result is always `.written`. Diverging offline saves show up as conflict copies (`NSFileVersion`).

4. **Locations stay `URL`.** StorageApi's `CloudSharingConfigurable` is URL-based and SharedAccess uses it. KEEP-154 replaces that with a provider-neutral location type, and the store logic shouldn't need to change then.

5. **What moves where:**
   - **To AppleFileStorage:**
     - `KeepDocument`, slimmed to moving bytes in and out; it keeps the "file is gone, don't save" guard and the background trigger.
     - New `UIDocumentSpaceFile`, holding the UIDocument, the security-scoped access and the cancellable UIDocument open (`OpenRace`).
     - `FileVersionConflictProvider` (NSFileVersion).
     - `BookmarkStore`, `DocumentFileAccessor` (download wait, scope, error mapping) and `DocumentFileManager`.
     - New `AppleSpaceFileProvider`, which takes over `CloudSharingCoordinator`'s and `LocalMigrationService`'s file work.
     - The iCloud half of `SpaceFileInspector`.
   - **Stays in AutomergeStore:**
     - The core files, kept in their own folder `Sources/AutomergeStore/Document/` so a later DRAFT-028 extraction is cheap.
     - `AutomergeStoreImpl`.
     - A provider-neutral `DocumentLifecycle` (context switching on `SpaceFile`).
     - `DocumentContext`, which holds `file: SpaceFile` and `document: SpaceDocument`.
     - `ReflectedHeadsStore`, `DocumentSnapshotStore`, and the content half of `SpaceFileInspector` (format version, compare with the linked file).
   - **New in AutomergeStore:** `SpaceDocument`. It owns the Automerge `Document` and its `IncrementalDocumentEncoder`, and offers `init(contents:)`, `applyRemoteContents(_:) throws -> DocumentChanges?`, `mergeConflictCopies(_:) throws -> Bool` (all or nothing), `contentsForWrite()` and `requestCompaction()`.
   - **`os` goes:** `OSAllocatedUnfairLock` becomes `NSLock` (`Mutex` needs iOS 18).

6. **Tests:**
   - **AutomergeStoreTests** use a fake `SpaceFileProvider`/`SpaceFile` with bytes in memory, so they no longer touch the file system. The core suites stay as they are.
   - **AppleFileStorageTests** cover the provider alone: byte fixtures, bookmarks, conflict copies through a fake version provider, open failures, files left unchanged on failure, and backups.
   - **Store plus real files** go to **IntegrationTests** (Integration already links AutomergeStore, and `test_package` can run it): the parts of `DocumentOpenFailureTests`, `DocumentRebuildTests` and `SpaceFileInspectorTests` that need both. Alternative, if the user prefers: the app's `KeepTests`, next to `StorageIntegrationTests.swift`, which only `test_all` runs.
   - **Contract tests:** the id vectors (OccurrenceID, MerchantKey) stay in CoreDomainTests, next to their code. New `SyncDocumentContractTests` in AutomergeStore build a document from the contract's raw layout, the way another platform would (root maps, field groups, set fields, `Tombstones` keys, `formatVersion`). They check that the reader decodes it and that the writer produces that layout. KEEP-130 can port them.

## Phases

**P1: Seam inside AutomergeStore (no new package yet)**
- Move the core files into `Document/`. Add `SpaceDocument`, `SpaceFileProvider` and `SpaceFile` (in AutomergeStoreApi), with their value types and doc comments.
- Wrap today's file code in `UIDocumentSpaceFile` and `AppleSpaceFileProvider`, still inside AutomergeStore.
- Switch `AutomergeStoreImpl`, the lifecycle and the sharing operations to the protocols. Add the merge-and-retry save loop and drop `os`.
- Tests: the fake provider and the merge-and-retry tests, `SpaceDocumentTests` and `SyncDocumentContractTests`. The existing suites must pass unchanged.
- `test_package packages:AutomergeStore,Integration`, then commit.

**P2: Move the file layer to `Services/AppleFileStorage`**
- New package: manifests, `Keep.xcworkspace`, the `UnitTests` and `CI` test plans, the AGENTS.md package lists and the module-graph rules.
- Move the files and their tests, and move the store-plus-files tests to IntegrationTests.
- Register the provider in Integration (`Container+StorageRegistration.swift`).
- `fastlane build`, `test_package packages:AutomergeStore,AppleFileStorage,Integration,StorageApi`, lint, then commit.

**P3: Docs**
- ADR 0067, "Storage-provider seam". Rejected alternatives: (a) `#if canImport(UIKit)` in one package; (b) one protocol per operation; (c) extracting the core into a `SyncDocument` package, the first plan, rejected because it makes the AutomergeStore name misleading; (d) the merge staying inside the provider.
- `ios/doc/ARCHITECTURE.md` (layers, module table).
- A new `AppleFileStorage/README.md`. In `AutomergeStore/README.md`, split the "How it works" and failure sections.
- `StorageApi/README.md` if needed, and `.claude/rules/ios/storage.md` (paths, the split, "providers move bytes only").
- ADR 0013: a "see 0067" link. `docs/contracts/sync-document.md`: a pointer to `SyncDocumentContractTests` (the format is unchanged).

## Failure paths
- **Open** (I/O, download, permission, unreadable bytes, cancellation, time limit): unchanged. The Apple provider throws the same `DocumentOpenError`s through the same mapping, and the store now throws `.unreadable` itself when it parses the bytes. `documentAvailabilityPublisher` reports them as today, logged with `Logger`.
- **Remote contents unreadable:** the delegate throws, so `load(fromContents:)` throws → `handleError`, as today. `recheckOpenSharedFile` then closes without saving.
- **Conflict copy unreadable:** `mergeConflictCopies` throws before anything is discarded, so all copies are kept. Logged, as today.
- **Write fails:** `AutomergeStoreError.saveFailed` + `trackError(layer: .automerge, operation: .save)`, as today.
- **Version mismatch** (conditional providers only): merge and retry, at most 3 times, then `saveFailed`, tracked the same way. Unreachable on iCloud: no user-visible change, no new UI.
- **Move to local, reset, adopt a rebuilt document:** the same order as today. The provider writes the new local file and keeps the backup before the store clears the link, so a failure leaves the link and the files unchanged (covered by the tests that move to IntegrationTests).

## Tests per AC
- **AC1:** the AutomergeStoreTests (core suites, `SpaceDocumentTests`, `SyncDocumentContractTests`) and AppleFileStorageTests pass. `fastlane lint` with the new module-graph rules passes, and fails once when I add a forbidden import or API on purpose (then reverted).
- **AC2:** the doc comments on `SpaceFile` and `SpaceFileProvider`, plus the fake conditional-provider tests (mismatch → merge → retry, retries used up → `saveFailed`, remote contents → `externalChangesPublisher`).
- **AC3:**
  - `fastlane build` and `test_all` (StorageApi, the workspace and the test plans change).
  - `ui_test_suite` for SharedAccessUITests and AppLaunchUITests. The AC names them, so I run them without asking again.
  - `cloud_tests`.
  - The manual two-device iCloud edit-and-merge check is done by the user; the steps go into the notes.
- **AC4:** go through each doc listed in P3, and grep `doc/`, the READMEs, the rules and `///` comments for stale mentions of `KeepDocument`, `DocumentConflictResolver`, `CloudSharingCoordinator` and `LocalMigrationService`.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-14: the user approved the revised plan (the file layer moves to AppleFileStorage; the store-plus-files tests go to IntegrationTests). Working on all phases.

2026-12-14, deviations from the plan, made during implementation:
- P1 and P2 landed together: the code went straight into `Services/AppleFileStorage` instead of building the seam inside AutomergeStore first, which would have needed an intermediate public API that the move then throws away (recorded in ADR 0067's rejected alternatives).
- Protocol shape (ADR 0067): `SpaceFile.open()` passes the bytes to the delegate (`spaceFileDidOpen(with:)`) and returns a `SpaceFileVersion`. It doesn't return a snapshot, so remote contents can't arrive before the store has the document. The delegate has five synchronous callbacks: open, remote contents, conflict copies detected, contents for write, and compact-before-suspend. `write(expecting:)` pulls the bytes from the delegate. `close()` and `closeDiscardingChanges()` are two methods. `recheck(knownVersion:)` returns `.unchanged`, `.changed(contents:version:)` or `.lost(reason)`.
- `SpaceFileInspector` moved to AppleFileStorage whole. The content check (format version) stays in the store as `AutomergeStoreImpl.spaceFileContent(of:)` and is passed in by Integration. AppleFileStorage therefore needs no Automerge.
- `LocalMigrationService` is gone: moving to local and `openCopyLocally` are `migrateToLocal` in the store, using `replaceLocalFile(with:keepingBackup:)` on the provider.
- `OSAllocatedUnfairLock` became a small NSLock-based flag. AutomergeStore no longer imports `os`.
- The module-graph lint has two new checks: `FORBIDDEN_IMPORTS` (AppleFileStorage: Automerge and AutomergeStore, sources and tests; AutomergeStore: AppleFileStorage, UIKit, SwiftUI and os, sources) and `FORBIDDEN_APIS` (AutomergeStore sources: UIDocument, NSFileVersion, NSFileCoordinator, NSFilePresenter, bookmarkData, startAccessingSecurityScopedResource and ubiquit*, outside comments). I added violations on purpose and got 6 findings (exit 1), then reverted (exit 0). There are unit cases in `scripts/tests/test_check_module_graph.py`.
- A new singleton key, `spaceFileProvider` (Integration), shared by the store and the inspector so both see the same link, with an identity test in `StorageRegistrationTests`.

Manual two-device check (for the user, on real iCloud):
1. Device A shares a space; device B joins it.
2. Both offline: add a different transaction on each, then go online. Both devices show both transactions, and no conflict copy is left (Files › version history).
3. Edit on A while B is in the foreground: B updates without a relaunch.
4. On A, stop sharing / move to local: the local file keeps a `.backup.keep`, and B is unaffected.
5. Delete the shared file in Files while A is in the background, then foreground A: the recovery screen appears, and the file isn't recreated.

2026-12-14: local runs green: build, test_package (AutomergeStore, AppleFileStorage, Integration, StorageApi: 214 tests, 1 benchmark skipped), test_all, SharedAccessUITests, AppLaunchUITests (7), lint. Draft PR #92; cloud_tests running.

2026-12-14: cloud_tests: Xcode Cloud cancelled run 31 without a reason. The lane's local fallback ran the affected selection (everything, since the workspace changed): build_ui_tests, the whole UnitTests plan and the affected UI suite (4 tests). All green. AC3 waits only on the user's manual two-device iCloud check (steps above).

2026-12-18: at the user's request the branch was rebased onto `open-source`, and PR #92 now targets it. Conflicts came from KEEP-189's comment convention (ADR 0072) and the new document diagnostics:
- The seam ADR is now **0073**, because `open-source` already has 0067 (splits are their parts). Every reference the branch adds was renumbered; the older notes above still say 0067.
- The seam's `///` docs (`SpaceFile`, `SpaceFileProvider`, `SpaceFileDelegate`, the Apple provider, the store) were rewritten to the doc template: summary line, empty `///`, `- Returns:`/`- Throws:`. Task ids left the code: `TODO(KEEP-154)` marks the URL locations.
- `Container+StorageRegistration` keeps the `ALLOW_IAP_BYPASS` diagnostics registrations next to the new inspector registration. `AutomergeStoreImpl`'s `DocumentDiagnosticsProviding` works on the new `DocumentContext` unchanged. It still reads the file size with `FileManager` (developer builds only), the one place the store reads file metadata directly.

2026-12-18, after the rebase: build and test_package (AutomergeStore, AppleFileStorage, Integration, StorageApi, DevTools: 260 passed, 1 benchmark skipped) are green. Style, module-graph and raw-color lint against `open-source` are clean. `fastlane lint` itself diffs against `origin/main` and flags one task id in `IconsTests.swift` that comes from `open-source`, not from this branch. `cloud_tests local:true` (Xcode Cloud has no quota) treated everything as affected, because the workspace changed: the whole UnitTests plan passed, and so did the affected UI suite (AppIntentsUITests, 4 tests). AC3 still waits on the user's two-device iCloud check.

2026-12-18: `open-source` was merged into `main` (PR #109), so PR #92 targets `main` again. The branch needed no rebase: `main` contains its base, and it merges cleanly.

Docs after an architecture review (no code change): ownership trees in the AutomergeStore and AppleFileStorage READMEs, the open/save/remote-change flows, and ADR 0073's consequence corrected with "Known gaps for a second provider". The same five gaps are in KEEP-154.

2026-12-19: the branch moved to the public Keep repository as PR #1 (12 commits replayed onto its `main`). PR #92 and PR #109 above are in the previous, private repository. Green here: build, test_package (AutomergeStore, AppleFileStorage, Integration, StorageApi, DevTools: 260 passed, 1 benchmark skipped), lint. AC3 still waits on the user's two-device iCloud check.

2026-12-19: TestFlight beta 1.0.0 (14) uploaded from 86b12148 without UI tests. Then, in this repository, green on the same commit: test_all, SharedAccessUITests (7), AppLaunchUITests (7). AC3 now waits only on the manual two-device iCloud check on build 14.

2026-12-20: the user ran the manual two-device iCloud check and it passed. AC3 is met.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
## Summary
The space file is now reached through a storage-provider seam (ADR 0073). AutomergeStore keeps the Automerge document core and every merge. The Apple/iCloud file layer moved to a new package, `Services/AppleFileStorage`, which moves bytes only. A Google Drive or SAF provider can be added as a sibling package; the seam needs a few changes first (ADR 0073, "Known gaps").

## Changes
- **AutomergeStoreApi:** `SpaceFileProvider` (where the file lives: current, existing, create/link, unlink, replace/restore the local file, temporary copies, error mapping), `SpaceFile` (open, `write(expecting:)`, conflict copies as bytes, recheck, close) and `SpaceFileDelegate`, with value types. The doc comments map the conditional-write (ETag) and coordinated-write (iCloud) models.
- **AutomergeStore:** the core files are under `Document/`. New `SpaceDocument` (parse, merge remote bytes and conflict copies all-or-none, bytes to write, compaction), `DocumentSession` (the delegate) and `DocumentLifecycle`. `AutomergeStoreImpl(analytics:fileProvider:)` does every sharing operation through the provider. The save loop merges a `.versionMismatch` and retries at most 3 times, then fails with a tracked `saveFailed`. `LocalMigrationService` became `migrateToLocal`. The store imports no `os`, UIKit or Apple file APIs, and `spaceFileContent(of:)` is the format check.
- **AppleFileStorage (new):** `AppleSpaceFileProvider`, `UIDocumentSpaceFile`, a slimmed `KeepDocument`, `FileVersionConflictProvider`, `BookmarkStore`, `DocumentFileAccessor` (recheck returns bytes), `DocumentFileManager`, and the public `SpaceFileInspector` with an injected content check.
- **Integration:** a `spaceFileProvider` singleton shared by the store and the inspector.
- **Workspace, UnitTests and CI test plans, AGENTS.md lists.** The module-graph lint has `FORBIDDEN_IMPORTS` and `FORBIDDEN_APIS`, with checker unit tests.
- **Docs:** ADR 0073 (with rejected alternatives), an ADR 0013 update, ARCHITECTURE.md, the AutomergeStore, StorageApi and Integration READMEs, a new AppleFileStorage README, `.claude/rules/ios/storage.md`, and a contract pointer to `SyncDocumentContractTests`.

## Tests
- New: `SpaceDocumentTests`, `ConditionalWriteTests` and `SyncDocumentContractTests` (AutomergeStore); `AppleSpaceFileProviderTests` and `UIDocumentSpaceFileTests` (AppleFileStorage); a singleton test for the provider key. `SpaceFileInspectorTests` were split between the two packages.
- The store over real files moved to `IntegrationTests/Storage/` (`AppleFileStoreTests`, `DocumentOpenFailureTests`, `DocumentRebuildTests`, `ConflictCopyTests`).
- Runs before the rebase: build, test_package (4 packages), test_all, SharedAccessUITests, AppLaunchUITests and lint all green. cloud_tests: Xcode Cloud cancelled the run; the local fallback (all unit tests plus the affected UI suite) is green. After the rebase onto `open-source`: see the notes.

## Open
- AC3's manual two-device iCloud check, by the user (steps in the notes).

## Follow-ups
- KEEP-154: a provider-neutral location type (locations are still `URL`).
- KEEP-133: Combine.
- KEEP-130: port `SyncDocumentContractTests`.

2026-12-20: the manual two-device iCloud check passed (user), so nothing under Open is left. test_all, SharedAccessUITests and AppLaunchUITests are green in this repository on 86b12148 (beta 1.0.0 (14)).
<!-- SECTION:FINAL_SUMMARY:END -->
