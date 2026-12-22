---
id: KEEP-133
title: >-
  Repository streams from Combine to AsyncSequence in the domain and storage
  layers
status: To Do
assignee: []
created_date: '2026-12-01T12:26:00Z'
updated_date: '2026-12-22T07:35:00Z'
labels:
  - tech
  - android
  - skip
milestone: m-8
dependencies:
  - KEEP-113
  - KEEP-128
references:
  - >-
    backlog/tasks/keep-093 -
    Transactions-list-query-driven-observation-and-pagination.md
  - >-
    backlog/tasks/keep-112 -
    Transactions-list-page-long-periods-All-time-with-10000-transactions.md
  - ios/Packages/Core/CoreDomain/
  - ios/Packages/Services/SQLiteStore/
type: chore
project: ios
ordinal: 11000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 2, after a go in KEEP-113. **Base branch:** `main`.

### Goal
No Combine in the contracts or storage: CoreDomain, StorageApi, SQLiteStore, AutomergeStore and the sync-document core expose changes as `AsyncSequence`, following the pattern KEEP-128 set. Skip Fuse has no Combine.

### Scope
1. Every `AnyPublisher` in repository protocols and storage implementations becomes an `AsyncSequence` (GRDB `ValueObservation.values(in:)`, `AsyncStream` for in-memory state). That's about 15 declarations in CoreDomain and 11 SQLiteStore files.
2. Combine helpers in CoreUtilities and CoreUI that only serve those streams go away or move behind the view models' own code.
3. View-model consumers: switch to `for await` in `.task`, or keep a temporary `AsyncSequence` → publisher bridge inside the feature until its @Observable task (KEEP-134 to KEEP-136) removes it.
4. **Coordinate with KEEP-093** (query-driven Transactions list) and **KEEP-112** (paging): if they land first, they shouldn't add new Combine pipelines (`switchToLatest`); if later, they build on these streams.

### Failure paths to cover
Stream cancellation when the consumer goes away, observation errors (a GRDB error ends the stream, logged with `Logger` and tracked), and no lost updates between the first fetch and the subscription.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 No AnyPublisher or import Combine remains in CoreDomain, StorageApi, SQLiteStore, AutomergeStore or the sync-document core
- [ ] #2 Tests cover cancellation and error termination of the storage streams
- [ ] #3 fastlane build, test_all and the UI suites are green
- [ ] #4 ios/doc/ARCHITECTURE.md and .claude/rules/ios/storage.md describe streams as AsyncSequence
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
2026-12-22 (KEEP-113 go, ADR 0080): Size M-L. Keep ObservedQuery with its own value and AsyncStream (ADR 0074); use ValueObservation.values(in:) only for observePage/observeSummary. Delete CoreUtilities' AsyncPublisher and Publisher.values after checking the two AsyncPublisher(…) uses. Counts and sizes: KEEP-128 notes.
<!-- SECTION:NOTES:END -->
