---
id: KEEP-127
title: >-
  Storage-provider seam: platform-neutral sync-document core split from the
  iCloud file layer
status: To Do
assignee: []
created_date: '2026-12-01T12:25:00Z'
updated_date: '2026-12-01T12:30:00Z'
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
