---
id: KEEP-206
title: 'Nightly: after a failure the next run builds main instead of skip'
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-31T07:18:00Z'
updated_date: '2026-12-31T07:20:00Z'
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

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
1. `nightly_fix_task.rb`: never switch the nightly checkout. After `git fetch`, add a temporary detached worktree of `origin/main` in a temp folder, run every backlog command and the add/commit/push/rebase there, and remove it in `ensure`. This drops the `reset --hard`/`clean` of the nightly checkout.
2. `nightly_beta.sh`: before the clean-tree check and again after the checkout, delete untracked files under the two private-icon folders (`ios/Packages/Core/Icons/...` and `shared/Core/Icons/...` `ColorfulIcons.xcassets/Colorful`) only when byte-identical to the same file in `~/.config/keep/icons`.
3. Tests, NIGHTLY_BETA.md, ADR 0055 update line.

Failure paths (logged in the nightly log; the wrapper's existing notification and last-run.json; no new UI):
- `git worktree add` fails: fix task reports the step, nothing to clean, checkout untouched.
- backlog/commit/push/rebase fails: the temp worktree is removed with its unpushed changes; checkout untouched.
- removing the temp worktree fails: a warning; the checkout is still clean, git prunes the registration later.
- an untracked icon file that differs from the private folder (or no private folder): kept, the run stops with "local changes".

Tests per AC:
- AC1: scripts test with real git, a backlog stub failing halfway and a rejected push: checkout on the tested commit, clean, no extra worktree.
- AC2: scripts test with a bare origin (main, skip): two wrapper runs, the first with failing tests; the second targets origin/skip.
- AC3: the same test reads the task commit on origin/main; unit tests of the module; manual check with the real backlog CLI in a throwaway repo.
- AC4: scripts tests: merged icons of the other branch, left before the run and by this run's checkout, are removed; a differing file stays and stops the run.
- AC5: read NIGHTLY_BETA.md.
<!-- SECTION:PLAN:END -->
