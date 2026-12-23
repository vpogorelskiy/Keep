---
id: KEEP-197
title: Nightly builds from skip; stop the regular merge of main into skip
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-23T10:32:00Z'
updated_date: '2026-12-23T10:57:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-195
references:
  - https://github.com/vpogorelskiy/Keep/pull/19
priority: high
type: chore
project: shared
ordinal: 141000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
**Base branch:** `skip` (label `skip-branch`).

### Why
User's decisions, 2026-12-23: until KEEP-141 the nightly TestFlight build comes from `skip`, and `main` is no longer merged into `skip` regularly. Tasks of milestone m-8 branch off `skip` and merge into it; all other tasks branch off `main` and merge into it.

**Known consequence:** work merged into `main` isn't in the nightly build until someone merges `main` into `skip`.

### Scope
1. Remove the rule to sync weekly or before a task, with its build: root AGENTS.md, the backlog-task skill, the docstring of `scripts/sync_skip.py`, ADR 0075. Keep the script for a sync on request and for KEEP-141.
2. `ios/scripts/nightly/`: `nightly_beta.sh` and `install_nightly.sh` use `origin/skip`.
3. A failed nightly: the fix task (still committed to `main`'s backlog) gets the `skip-branch` label and milestone m-8, and its workspace starts from `origin/skip`. Update `nightly_fix_task.rb`, its tests, `ios/doc/NIGHTLY_BETA.md` and ADR 0055/0063.
4. Reinstall the nightly job (ask first). Its worktree `~/Developer/keep-nightly` is missing, so the job has failed with exit 127 since the last upload (build 16, 2026-12-21).

KEEP-141 has to point the nightly back at `main`.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 No document or skill asks for a regular merge of main into skip
- [x] #2 A nightly dry run from the installed job builds its notes from origin/skip
- [x] #3 A nightly test failure creates a task labelled skip-branch whose workspace starts from origin/skip (covered by the lane tests)
- [x] #4 The nightly job is installed and its worktree exists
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
The fix task stays on `main`'s backlog (the module still checks out `origin/main`, commits and pushes there). Only what is built and where the fix is done move to `skip`.

### Phase 1: nightly from skip (code and tests)
- `nightly_beta.sh`: default target `origin/skip` (`KEEP_NIGHTLY_REF` still overrides).
- `install_nightly.sh`: create or move the nightly worktree on `origin/skip`.
- `nightly_fix_task.rb`: labels `skip-branch,nightly-fix,tech`; milestone `m-8`; workspace `--base-branch origin/skip`; the agent prompt says to take the task file from main first (`git checkout origin/main -- 'backlog/tasks/keep-<n> - *.md'`), commit it with the start and open the PR with `--base skip`; the description says the nightly failed on `skip`.
- Fastfile: `nightly_beta` description (then the matching line in `fastlane/README.md`).
- Tests: `nightly_fix_task_test.rb` (label, milestone, base branch, prompt, push still to main); `nightly_scripts_test.rb` (the wrapper checks out `origin/skip` by default).

### Phase 2: docs
- Remove the weekly / before-a-task sync: root `AGENTS.md`, `backlog-task` skill, `sync_skip.py` docstring. The script stays, for a sync the user asks for and for KEEP-141 (running it then still needs no extra go-ahead).
- ADR 0075: amendment with the rejected alternatives (keep the weekly sync; nightly stays on main) and the costs: bigger conflicts at KEEP-141, main's work missing from the nightly.
- ADR 0055 and 0063: amendment for the temporary base. `doc/NIGHTLY_BETA.md` and `ios/AGENTS.md`: `origin/skip`, install from a skip checkout.
- KEEP-141: add an acceptance criterion that the nightly (both scripts, fix task labels, milestone, base, docs) points back at `main`.

### Phase 3: PR, then reinstall the job (ask first)
The wrapper launchd runs is the copy inside the nightly worktree, so the job only follows `skip` once this PR is merged into `skip`.
1. Before the merge: run `install_nightly.sh` (creates the missing worktree, reloads the 01:00 agent); put that worktree on this branch's pushed head; run its installed `nightly_beta.sh --dry-run` and check the notes come from `origin/skip` (AC 2, AC 4).
2. That dry run leaves the worktree on `origin/skip`, which still has the old scripts until the merge. So right after `/merge-pr`, run `install_nightly.sh` again from the `skip` checkout and repeat the dry run. If a 01:00 run falls in between, it builds `main`.

No tag bootstrap: `nightly/keep-1.0.0-16` is already in `skip`'s history.

### Failure paths
- `origin/skip` missing or the fetch fails: the wrapper fails at `git checkout` / `git fetch`, records `last-run.json` and posts the existing notification.
- Fix task push, Orca or workspace failure: unchanged handling (status names the step; the task is on `main` to start by hand).
- The new workspace has no task file (it is cut from `skip`): covered by the prompt; the file is already on `origin/main` when the workspace is created.
- A skip build that fails only under launchd (Skip toolchain, plugins): a dry run stops before building, so only the first real night proves it; it is logged and notified as today.

### Tests per AC
1. No regular-merge rule: grep of docs, skills and scripts for `weekly`, `sync_skip`, "before a skip task"; read each hit.
2. Dry run from the installed job: phase 3, log shows `Target:` = `origin/skip` head and the notes.
3. Fix task for skip: lane tests (`ruby fastlane/test/nightly_fix_task_test.rb`, `nightly_scripts_test.rb`).
4. Job installed: `install_nightly.sh --check`, `launchctl print`, `git worktree list`.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
AC 1: grep for weekly / sync_skip / before a skip task over AGENTS.md files, .claude, scripts and ios/doc; the only old wording left is in ADR 0075's original text, replaced by its amendment. AC 3: nightly_fix_task_test.rb (18 runs) and nightly_scripts_test.rb (9 runs) pass. Also corrected the ios-release skill: a version bump on main doesn't reach the nightly without a sync.

AC 2 and 4 (2026-12-23): install_nightly.sh --time 01:00 created ~/Developer/keep-nightly and loaded the agent; its worktree was put on this branch's head and its nightly_beta.sh --dry-run targeted origin/skip 4f3431c7 (22 app commits since nightly/keep-1.0.0-16). Run from a shell, not through launchctl kickstart, which would upload. install_nightly.sh --check passes; the 00:55 pmset wake is set. DoD 1-3: n/a, no packages, screens or Swift changed; the two nightly Ruby test files pass.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Until KEEP-141 the nightly TestFlight build comes from skip: the wrapper and installer use origin/skip, and a nightly fix task (still on main's backlog) gets skip-branch and m-8, with its workspace from origin/skip. The regular sync of main into skip is gone; sync_skip.py stays for a requested sync and KEEP-141. ADRs 0055, 0063, 0075, the runbook and the ios-release skill are updated; KEEP-141 has a criterion to revert. The nightly job is reinstalled at 01:00. Verified by nightly_fix_task_test.rb, nightly_scripts_test.rb and a dry run of the installed script. Follow-ups: the job follows skip for good only once PR 19 is merged (otherwise rerun install_nightly.sh --time 01:00 from the skip checkout); the first real run on skip is the first proof it builds and passes unattended; a version bump on main doesn't reach the nightly without a sync.
<!-- SECTION:FINAL_SUMMARY:END -->
