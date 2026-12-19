---
id: DRAFT-028
title: >-
  Share the Automerge sync layer: upstream to automerge-swift, write up the
  format, extract later
status: Draft
assignee: []
created_date: '2026-11-20T18:00:00Z'
labels:
  - open-source
  - sync
  - automerge
dependencies: []
references:
  - ios/Packages/Services/AutomergeStore/
  - ios/Packages/Services/AutomergeStore/README.md
  - docs/contracts/sync-document.md
  - ios/doc/decisions/0013-single-file-automerge-sync.md
  - KEEP-105
documentation:
  - https://github.com/automerge/automerge-swift
priority: low
type: task
project: ios
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Context: the user is considering open-sourcing the Keep monorepo. On 2026-11-20 we reviewed whether `AutomergeStore` is worth publishing as a separate project. **Conclusion: not as a standalone library yet.** The code becomes public with the monorepo. Share the generic parts through upstream contributions and a write-up, and extract a package only once the boundary exists and a second user appears.

### What is generic and what isn't (survey of `ios/Packages/Services/AutomergeStore`)

| Layer | Files | ~Lines | Keep-specific? |
|---|---|---|---|
| Codable ↔ CRDT core | `AutomergeDiffWriter`, `AutomergeTree`, `DocumentValue`, `DocumentValueDecoder`, `AutomergeEntityReader`, `Tombstones`, `IncrementalDocumentEncoder` | ~1,100 | No: no `StorageApi`, UIKit or domain imports |
| Core with a hard-coded schema | `DocumentSchema`, `DocumentChangeExtractor` | ~300 | Partly: switch on `DocumentCollection`, Transaction/Account field names |
| Single file in iCloud Drive | `KeepDocument` (UIDocument), `KeepDocumentLifecycleManager`, `DocumentFileAccessor`, `DocumentConflictResolver`, `BookmarkStore`, `CloudSharingCoordinator`, `SpaceFileInspector`, snapshots, reflected heads | ~1,400 | Generic idea, Keep-named, UIKit-only, iCloud-only |
| App glue | `AutomergeStoreImpl`, `PremiumMigrationService` | ~900 | Yes: Premium/IAP, Analytics, `ALLOW_IAP_BYPASS` |

Reusable ideas: field-level diff writes (`AutomergeEncoder` rewrites every field, so concurrent edits to different fields lose one side); collection layouts (atomic field groups, string arrays stored as `{value: true}` sets, derived fields left unstored); tombstones that keep deletes winning, including conflicting root maps read through `getAll`; a decoder ~20× faster than `AutomergeDecoder` (11 s → 0.5 s at 10k entities, KEEP-095); incremental saves (`encodeChangesSince` + compaction, ~3 ms vs 80–150 ms); merging iCloud `NSFileVersion` conflict copies as CRDTs. The niche (Codable models in an Automerge document synced through a file in the user's cloud drive, no server) isn't covered by `automerge-repo-swift`, which does network sync.

### Why not a separate package now

- The first App Store release comes first.
- Google Drive support (provider-agnostic principle) will separate document and merge logic from file storage anyway. Extracting before that means drawing the boundary twice.
- A library brings semver, issues and support. The goal is showcasing the code, which the open monorepo and a write-up already do.
- Only one consumer so far.
- KEEP-105 (free app, no Premium) removes `PremiumMigrationService` and the IAP coupling, which makes extraction easier later.

### Plan (in this order; each step can become its own task)

1. **Upstream to `automerge-swift`.** First check whether 0.7.x or newer already offers diff writes or faster decoding. If not, open an issue proposing (a) an encoder mode that writes only changed values and (b) the faster `DocumentValue` decoding path, with the benchmark numbers (`DocumentCostBenchmarkTests`) and the parity tests as evidence. Open PRs only if the maintainers are interested.
2. **Write-up / article**: the merge design and format conventions (field groups, set maps, tombstones, the lost-root-map problem, incremental saves, conflict-copy merging), linking into the open monorepo. Doubles as the explanation of `docs/contracts/sync-document.md` for the Android/Flutter port.
3. **Extract later**, after the storage-provider refactor and only if a second consumer appears: a core module (the ~1,100 + ~300 lines, with collection layouts supplied by the client instead of the `DocumentCollection` switch, and string collection keys), plus an optional file-sync module (provider protocol, conflict-copy merging, bookmarks; not UIKit-only). Leave out store orchestration, analytics and snapshots.

Housekeeping: `AutomergeStore/build/` holds a locally built `libuniffi_automerge.a`. `.gitignore` covers it, but it must not end up in any package or release archive.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Checked whether current automerge-swift already covers diff writes and fast decoding; the result is recorded in the task notes
- [ ] #2 Upstream issue opened (or the reason not to recorded), with benchmark and parity evidence
- [ ] #3 Write-up of the merge design and format conventions published or drafted, linking into the open repo and consistent with docs/contracts/sync-document.md
- [ ] #4 Decision on extracting a separate package recorded (an ADR if extracting), including the module split and the rejected alternatives
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
