---
id: KEEP-206
title: 'Nightly: after a failure the next run builds main instead of skip'
status: To Do
assignee: []
created_date: '2026-12-31T07:18:00Z'
labels:
  - skip-branch
  - tech
milestone: m-8
dependencies: []
priority: high
type: bug
project: ios
ordinal: 148000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Until KEEP-141 the nightly builds `skip`. After a run with failing tests, the following runs build `main` instead, silently: the run of 31 December 2026 built `main` (`9fa9ee4f9`).

### Cause
- `ios/fastlane/nightly_fix_task.rb` checks out `origin/main` in the nightly checkout to write the fix task there, and never goes back.
- launchd starts `nightly_beta.sh` from that same checkout, so the next night runs `main`'s copy of the script. Its default target is `origin/main`.
- `main`'s copy also creates the fix task for `main` (KEEP-205: no `skip-branch` label, PR into `main`).

### Second problem, found when the checkout was moved back by hand on 2026-12-31
The private icons are git-ignored at `ios/Packages/Core/Icons/...` on `main` and at `shared/Core/Icons/...` on `skip`. After a switch between the two branches the merged icons of the other one are untracked files, and `nightly_beta.sh` stops with "The nightly worktree has local changes". So a fix that only checks out `origin/skip` again could fail every following night. The fix has to handle this too, without deleting anything that isn't a merged copy from `~/.config/keep/icons`.

### Scope
- The fix task is still written to `main`, without leaving the nightly checkout on another branch, also when a step fails halfway.
- Look at a way that never switches the nightly checkout, for example a temporary worktree of `main` for the backlog commit.
- KEEP-141 points the nightly back at `main`: keep that change as small as it is now.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 After a run with failing tests, the nightly checkout is on the commit that was tested or on origin/skip, with a clean git status, also when creating the fix task fails halfway
- [ ] #2 The next run builds origin/skip; a test covers two runs in a row, the first with failing tests
- [ ] #3 The fix task is still created or updated on main and pushed
- [ ] #4 Merged private icons left by a switch between main and skip don't stop a run
- [ ] #5 ios/doc/NIGHTLY_BETA.md describes the behaviour
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
