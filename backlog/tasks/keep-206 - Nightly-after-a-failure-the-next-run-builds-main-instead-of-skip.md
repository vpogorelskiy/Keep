---
id: KEEP-206
title: 'Nightly: after a failure the next run builds main instead of skip'
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-31T07:18:00Z'
updated_date: '2026-12-31T07:24:00Z'
labels:
  - skip-branch
  - tech
milestone: m-8
dependencies: []
references:
  - https://github.com/vpogorelskiy/Keep/pull/40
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
- [x] #1 After a run with failing tests, the nightly checkout is on the commit that was tested or on origin/skip, with a clean git status, also when creating the fix task fails halfway
- [x] #2 The next run builds origin/skip; a test covers two runs in a row, the first with failing tests
- [x] #3 The fix task is still created or updated on main and pushed
- [x] #4 Merged private icons left by a switch between main and skip don't stop a run
- [x] #5 ios/doc/NIGHTLY_BETA.md describes the behaviour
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

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Decisions (ADR 0055 update, 2026-12-31):
- The fix task is committed from a temporary worktree of origin/main. Rejected: checking skip out again afterwards (a killed step still leaves the checkout on main).
- The wrapper deletes an untracked icon file only when byte-identical to the one in ~/.config/keep/icons. Rejected: git clean of the icon folders; ignoring both layouts on both branches. A copy that differs (icon replaced in the private folder since the merge) stays and stops the run.
- install_nightly.sh is unchanged: it is run by hand and still refuses a checkout with local changes.
- KEEP-141: the change adds nothing to repoint; the worktree was already from origin/main.

Definition of Done: scripts, Ruby and docs only, so on the coordinator's instruction there was no app build, simulator, emulator, Android build or UI test (#2 and #3 n/a: no screens, no Swift; UI suites are left to the nightly, on the user's instruction). Checks run: every ios/fastlane/test/*_test.rb, zsh -n on both nightly scripts, fastlane lint. The real nightly, install_nightly.sh, launchd and the real nightly checkout were not touched.

Review full 2026-12-31: 0 Critical, 0 Important, 4 Advisory; added: none
(The skill table says a scripts-and-docs diff gets no agents: reviewed by hand against the repo rules; no path-scoped rule matches these files.)
<!-- SECTION:NOTES:END -->

## Comments

<!-- COMMENTS:BEGIN -->
author: @claude
created: 2026-12-31T07:24:00Z

---

Advisory (review 2026-12-31): the comment at ios/fastlane/Fastfile:1092 still says the nightly worktree is detached on origin/main (stale since KEEP-197, not from this change). KEEP-141 makes it true again.

---

author: @claude
created: 2026-12-31T07:24:00Z

---

Advisory (review 2026-12-31): an icon replaced in ~/.config/keep/icons after it was merged no longer matches the left-over copy, so after a main/skip switch the run stops with "local changes" until it is removed by hand. Deliberate (nothing but identical copies is deleted); described in NIGHTLY_BETA.md.

---

author: @claude
created: 2026-12-31T07:24:00Z

---

Advisory (review 2026-12-31): a run killed during the fix-task step leaves the temporary worktree of main in TMPDIR and registered until git prunes it. The nightly checkout is not affected.

---

author: @claude
created: 2026-12-31T07:24:00Z

---

Advisory (review 2026-12-31): install_nightly.sh, run by hand, does not remove left-over merged icons and refuses such a checkout; running nightly_beta.sh clears them.

---
<!-- COMMENTS:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
A failed nightly no longer leaves its checkout on main.

- nightly_fix_task.rb writes, commits and pushes the task from a temporary worktree of origin/main and removes it, also on failure. The reset/clean of the nightly checkout is gone.
- nightly_beta.sh removes merged private icons left by a switch between main and skip, before the clean-tree check and after the checkout.
- NIGHTLY_BETA.md and ADR 0055 updated.

Verified: new nightly_checkout_test.rb (real git, bare origin with main and skip, stubbed bundle/backlog/orca; 5 of its 6 tests fail on the old scripts), updated module tests, all Ruby tests, zsh -n, fastlane lint, and the real backlog CLI creating and updating a task through the temporary worktree in a throwaway repo. Not run: a real nightly.
<!-- SECTION:FINAL_SUMMARY:END -->
