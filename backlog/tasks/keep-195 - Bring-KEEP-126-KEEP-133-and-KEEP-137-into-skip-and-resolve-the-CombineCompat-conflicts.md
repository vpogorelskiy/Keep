---
id: KEEP-195
title: >-
  Bring KEEP-126, KEEP-133 and KEEP-137 into skip and resolve the CombineCompat
  conflicts
status: To Do
assignee: []
created_date: '2026-12-22T21:36:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-194
priority: high
type: chore
project: android
ordinal: 139000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
**Base branch:** `skip` (label `skip-branch`).

### Why
KEEP-194 reverts PRs #13, #15 and #16 on `main`, because that work belongs on `skip` only. `skip` must get it, and must not lose it when the reverts reach `skip` through a sync.

### Scope
1. Merge `origin/main` into the task branch. It carries both the original merges and KEEP-194's reverts, so the net change is only the other commits on `main` (PR #14 and backlog).
2. Revert KEEP-194's three revert commits (`git revert` on each), so the changes of KEEP-126, 133 and 137 land on `skip`. Later syncs then pass through cleanly and KEEP-141 brings them back to `main`.
3. Resolve the conflicts. A dry run (`git merge-tree origin/skip 232b04a9`, 2026-12-22) gave 67 files, mostly SQLiteStore (26), CoreDomain (11), CoreUI, CoreUtilities, StorageApi, Integration, AutomergeStore, CombineCompat, the test plans and the ADR index. The main clash: KEEP-192 added a CombineCompat layer on `skip` while KEEP-133 moved repository streams to AsyncStream on `main`. Decide with the user, in the plan, what CombineCompat keeps after KEEP-133 (AnyPublisher+Following lives in three places on the two branches).
4. Check the iOS app, then the Android packages and shell, which build on `skip` today.

### Coordination
KEEP-138 (in progress) and KEEP-134 to 136 now target `skip` too; start them after this lands, or rebase KEEP-138 onto it.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 skip contains the changes of KEEP-126, KEEP-133 and KEEP-137, and KEEP-194's reverts are themselves reverted on skip
- [ ] #2 The plan records the CombineCompat vs AsyncStream decision made with the user; the notes list how each conflicted area was resolved
- [ ] #3 fastlane build, test_all and lint are green on skip
- [ ] #4 skip android build for the shared packages, skip android test for CoreDomain, AutomergeStore and SQLiteStore, and the shell's assembleDebug pass
- [ ] #5 A sync of main into skip after this (scripts/sync_skip.py) merges without conflicts and builds
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
