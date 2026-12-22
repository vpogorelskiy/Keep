---
id: KEEP-194
title: 'Revert KEEP-126, KEEP-133 and KEEP-137 on main: they belong on skip'
status: To Do
assignee: []
created_date: '2026-12-22T21:36:00Z'
labels:
  - tech
  - android
  - skip
milestone: m-8
dependencies: []
priority: high
type: chore
project: android
ordinal: 138000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
**Base branch:** `main`.

### Why
PRs #13 (KEEP-126 Phosphor glyphs), #15 (KEEP-133 Combine to AsyncStream) and #16 (KEEP-137 Apple-only API seams) were merged into `main` on 2026-12-22. The user wants this Android-driven work only on `skip` until KEEP-141 merges `skip` into `main`, so the iOS app on `main` stays as it was before them. Nothing was released from `main` after the merges.

PR #14 (KEEP-143, Penpot docs under `design/` only) stays on `main`: it doesn't touch the iOS app.

### Scope
1. Revert the three merge commits with `git revert -m 1`, newest first (232b04a9, 51c178d9, e3b5ea93), one commit each, so the reverts can be reverted on `skip`.
2. Keep their `backlog/` changes: the tasks stay Done with their notes, like the other skip tasks recorded on `main`.
3. Rule change: Android-driven refactors go to `skip` with the label `skip-branch` (root AGENTS.md → The `skip` branch, doc-001 Phases table).
4. The follow-up task brings the changes into `skip` and reverts these reverts there. Until it lands, don't run `scripts/sync_skip.py`: a sync would carry the reverts into `skip` and remove the changes there.

### Note
ADR numbers added by the reverted PRs disappear from `main`'s index but come back with KEEP-141; don't reuse them on `main`.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 main's tree outside backlog/, AGENTS.md and the plan doc matches 1df983b5 + PR #14 (fce035cb)
- [ ] #2 The three merges are reverted with one git revert -m 1 commit each; backlog/ task files of KEEP-126, 133, 137 are unchanged
- [ ] #3 Root AGENTS.md and doc-001 say Android-driven refactors go to skip with the label skip-branch
- [ ] #4 fastlane build, test_all and lint are green
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
