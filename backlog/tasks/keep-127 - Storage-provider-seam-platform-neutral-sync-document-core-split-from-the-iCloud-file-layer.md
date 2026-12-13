---
id: KEEP-127
title: >-
  Storage-provider seam: platform-neutral sync-document core split from the
  iCloud file layer
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:25:00Z'
updated_date: '2026-12-13T21:04:00Z'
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
type: chore
project: ios
ordinal: 4000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 0. **Base branch:** `main`. Framework-neutral: Google Drive (KEEP-154) and the extraction idea in DRAFT-028 need the same split.

### Why
`Services/AutomergeStore` mixes two things:
- **CRDT document code** that only needs Foundation and Automerge: `AutomergeDiffWriter`, `AutomergeTree`, `DocumentValue`, `DocumentValueDecoder`, `AutomergeEntityReader`, `Tombstones`, `IncrementalDocumentEncoder`, `DocumentSchema`, `DocumentChangeExtractor`.
- **Apple file access:** `KeepDocument` (UIDocument), `KeepDocumentLifecycleManager`, `DocumentFileAccessor`, `DocumentConflictResolver` (NSFileVersion), `BookmarkStore`, `CloudSharingCoordinator`, `SpaceFileInspector`.

Android, a Google Drive provider and the product principle "provider-agnostic sync" (ADR 0013) need the first part without UIKit and behind a provider seam.

### Scope
1. A new package for the document core (name decided in the plan, e.g. `Services/SyncDocument`): schema, reader, diff writer, tombstones, incremental save, and merging two document byte blobs. It imports Foundation, Automerge and Core only: no UIKit, Combine or `os` (log through CoreUtilities).
2. A provider protocol for the space file, shaped for both kinds of providers: read the bytes with a version token; write conditionally on the expected version (Drive ETag), or with the coordinated-write and conflict-version model (iCloud); list and resolve conflict copies; report remote changes. The iCloud implementation wraps today's UIDocument/NSFileVersion code.
3. `AutomergeStoreImpl` works through the protocol. Behavior stays the same.
4. The core's tests, including the sync-document contract vectors, move with it.
5. An ADR for the seam, with the rejected alternatives (keep one package with `#if canImport(UIKit)`; one protocol per operation).

### Out of scope
Implementing the Google Drive provider (KEEP-154) or the Android SAF provider (KEEP-142): separate tasks.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The document core package builds without UIKit, Combine or os imports and holds the schema, reader, diff writer, tombstones, incremental save and byte-level merge with their tests, including the sync-document contract vectors
- [ ] #2 iCloud file access is behind a provider protocol whose doc comment explains how a conditional-write provider (ETag) maps onto it
- [ ] #3 No behavior change: fastlane build and test_all are green, the sync and document UI suites pass, and a manual two-device iCloud edit-and-merge check passes
- [ ] #4 ADR, ios/doc/ARCHITECTURE.md, the package READMEs and .claude/rules/ios/storage.md describe the split
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
## Decisions (need approval)

1. **New package `Services/SyncDocument`** (module `SyncDocument`). Depends on Foundation, `automerge-swift` and `CoreUtilities` (for `Logger`) only. The test target also links CoreDomain and TestSupport for fixtures. AutomergeStore stays as the package name of the iCloud side (renaming it is churn with no gain).
2. **`DocumentCollection` and `DocumentChanges` move from StorageApi to SyncDocument.** Their raw values are file-format keys, and the core needs them (schema, change extractor). If the core depended on StorageApi, it would pull in Factory and the Combine-based contracts. StorageApi depends on SyncDocument and keeps `public typealias DocumentCollection = SyncDocument.DocumentCollection` (same for `DocumentChanges`). Features, SQLiteStore and Integration keep importing only StorageApi. `check_module_graph.py` allows SyncDocument only for StorageApi and AutomergeStore, and fails on any `UIKit` / `Combine` / `os` / `SwiftUI` import in its sources.
3. **One provider protocol, `SpaceFile`** (in SyncDocument, `@MainActor`, platform-neutral): an opened space file.
   - `open() async throws -> SpaceFileSnapshot`: the bytes plus a `SpaceFileVersion` token (an opaque string).
   - `write(_ contents: Data, expecting: SpaceFileVersion?) async throws -> SpaceFileWriteResult`, which is `.written(SpaceFileVersion)` or `.versionMismatch(SpaceFileSnapshot)`.
   - `conflictCopies() throws -> [SpaceFileConflictCopy]` (each carries its bytes) and `discardConflictCopies(_:) throws`.
   - Remote changes arrive through a synchronous delegate callback, `spaceFile(_:didReceiveRemoteContents:) throws -> Bool`. It stays synchronous so iCloud's merge still runs inside `load(fromContents:)`, as it does today.
   - `close(discardingChanges:) async`.

   The doc comment maps both models:
   - **Conditional write (Drive ETag, SAF):** `expecting` is the ETag. A 412 response becomes `.versionMismatch` with the remote bytes; the store merges them and writes again. Remote changes come from polling or push.
   - **Coordinated write (iCloud):** `expecting` is ignored and the result is always `.written`. Diverging offline saves show up as conflict copies (`NSFileVersion`) instead.

   The store's save loop handles `.versionMismatch` with a merge and at most 3 retries, then fails with `saveFailed`. iCloud never reaches that path. A fake conditional provider tests it.
4. **Scope boundary:** the seam covers the I/O of an opened file. Choosing and remembering the location stays iCloud/file-specific in AutomergeStore: `BookmarkStore`, `DocumentFileAccessor` (security scope, waiting for the download), `CloudSharingCoordinator`, `SpaceFileInspector`, and the URL-based `CloudSharingConfigurable`. A provider-neutral location type is KEEP-154's job.
5. **Contract vectors:** the id vectors in `docs/contracts/sync-document.md` (OccurrenceID, MerchantKey) test CoreDomain code and stay in `CoreDomainTests`. SyncDocument gets a new `SyncDocumentContractTests`. It builds a document the way another platform would, from the contract's raw layout (root maps, field groups, set fields, `Tombstones` keys, `formatVersion`), checks that the reader decodes it, and checks that the writer produces that layout. This is the vector suite KEEP-130 (Android) can port.

## Phases

**P1: SyncDocument package (core moved, no behavior change)**
- Move `AutomergeTree`, `AutomergeDiffWriter`, `AutomergeEntityReader`, `DocumentValue`, `DocumentValueDecoder`, `Tombstones`, `IncrementalDocumentEncoder`, `DocumentSchema`, `DocumentChangeExtractor`, `DocumentCollection` and `DocumentChanges`. Make public only what AutomergeStore uses.
- New `SpaceDocument` (core): it owns the Automerge `Document` and its encoder.
  - `init(contents:)`
  - `applyRemoteContents(_:) throws -> DocumentChanges?`: today's `KeepDocument.load` merge branch.
  - `mergeConflictCopies(_:) throws -> Bool`: the merge half of today's `DocumentConflictResolver`, all copies or nothing.
  - `contentsForWrite() -> Data`, `requestCompaction()`.
- Add StorageApi's typealiases, the package manifests, `Keep.xcworkspace`, the `UnitTests` and `CI` test plans, the AGENTS.md package list, and the module-graph rule.
- Move the core-only test suites: DiffWriter, EntityReaderParity (+ legacy helper), DocumentValueDecoder, IncrementalDocumentEncoder, DocumentChangeExtractor, AccountTypeRead, LegacyProjectData, CostBenchmark.
- Split the mixed suites (Tombstones, BudgetLine/MerchantCategory/RecurringRule document tests, EntityReader, ConflictResolver): their parts without the store move, and their parts through `AutomergeStoreImpl` stay.
- Add `SpaceDocumentTests` and `SyncDocumentContractTests`.

**P2: Provider seam in AutomergeStore**
- Add `SpaceFile` and its value types in SyncDocument.
- iCloud implementation `UIDocumentSpaceFile`, wrapping a slimmed `KeepDocument` that moves bytes in and out only. NSFileVersion listing and removal move behind `conflictCopies` / `discardConflictCopies`. The background compaction and the "file is gone, don't save" guard stay in it.
- `KeepDocumentLifecycleManager` works on `SpaceFile` + `SpaceDocument`. `DocumentContext` holds `file: SpaceFile`, `document: SpaceDocument`, `fileURL` and `scopedAccess`.
- `AutomergeStoreImpl.saveDocument` uses `write(_:expecting:)` with the merge-and-retry loop. The external-change publisher is fed from the delegate, as today.
- Tests: a fake conditional `SpaceFile` in AutomergeStoreTests (mismatch → merge → retry, retries exhausted → `saveFailed`, remote contents → `externalChangesPublisher`). `DocumentConflictResolverTests` and `DocumentOpenFailureTests` are adapted to the new types, and their assertions stay unchanged.

**P3: Docs**
- ADR 0067, "Storage-provider seam", with the rejected alternatives:
  - (a) one package with `#if canImport(UIKit)`;
  - (b) one protocol per operation;
  - (c) the core depending on StorageApi;
  - (d) the merge stays inside the provider.
- `ios/doc/ARCHITECTURE.md` (layers and module table), a new `SyncDocument/README.md`, the `AutomergeStore/README.md` (the "How it works" table split), `StorageApi/README.md` (typealiases), and `.claude/rules/ios/storage.md` (paths + the split).
- ADR 0013: a "see 0067" link. `docs/contracts/sync-document.md` changes only by a pointer to `SyncDocumentContractTests` (the format is unchanged).

## Failure paths
- **Open (I/O, download, permission, unreadable bytes, cancellation, time limit):** unchanged. The iCloud `SpaceFile` throws the same `DocumentOpenError`s through the same mapping, and `documentAvailabilityPublisher` reports them as today. Logged with `Logger`, as now.
- **Remote contents unreadable:** the delegate throws, and `load(fromContents:)` throws `KeepDocumentError.unreadable` → `handleError`, as today. `recheckOpenSharedFile` then closes without saving.
- **Conflict copy unreadable:** `mergeConflictCopies` throws before anything is discarded, so all copies are kept. Logged as an error, as today.
- **Write fails:** `AutomergeStoreError.saveFailed` and `trackError(layer: .automerge, operation: .save)`, as today.
- **Version mismatch (conditional providers only):** merge the returned bytes and retry up to 3 times. After that, `saveFailed`, tracked the same way. If the merged bytes are unreadable, `saveFailed` with the decode error logged. Unreachable on iCloud, so no user-visible change and no new UI.

## Tests per AC
- **AC1:**
  - `test_package packages:SyncDocument` runs the moved suites, `SpaceDocumentTests` (byte-level merge: two forks converge, nothing new → nil, unreadable bytes throw, an unreadable conflict copy merges nothing) and `SyncDocumentContractTests`.
  - `fastlane lint`: the module-graph rule rejects UIKit, Combine and os in SyncDocument. Checked once by adding such an import temporarily.
- **AC2:** the `SpaceFile` doc comment covers the ETag mapping. The fake-conditional-provider tests in AutomergeStoreTests cover it in code.
- **AC3:**
  - `fastlane build` and `test_all` (justified: StorageApi, the workspace and the test plans change).
  - `ui_test_suite` for `SharedAccessUITests` and `AppLaunchUITests` (document open and recovery). Both are named by this AC, so I'll run them without asking again.
  - Then `cloud_tests`.
  - The manual two-device iCloud edit-and-merge check is yours. I'll write the steps into the notes.
- **AC4:** I'll go through each doc listed in P3, and grep `doc/`, the READMEs and `///` comments for `KeepDocument`, `DocumentConflictResolver` and "StorageApi.DocumentCollection" to catch stale text.
<!-- SECTION:PLAN:END -->
