---
id: KEEP-124
title: Integration branch `skip` for Skip-specific work (start, merge and sync rules)
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:25:00Z'
updated_date: '2026-12-20T18:01:00Z'
labels:
  - tech
  - android
  - skip
milestone: m-8
dependencies: []
references:
  - .claude/skills/backlog-start/SKILL.md
  - .claude/skills/merge-pr/SKILL.md
  - .claude/skills/backlog-task/SKILL.md
  - AGENTS.md
  - >-
    backlog/tasks/keep-113 -
    Skip-Swift-on-Android-as-an-alternative-to-the-Flutter-migration.md
  - https://github.com/vpogorelskiy/Keep/pull/3
type: chore
project: shared
ordinal: 1000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 1 (KEEP-113). **Base branch:** `main`.

### Goal
Skip-specific tasks branch off a long-lived `skip` branch and merge back into it. Platform-neutral work keeps going to `main`.

### Why
- The spike's changes (skipstone plugin, `skip.yml`, Android builds of Automerge and GRDB, `android/`) shouldn't reach `main` before the go/no-go decision (KEEP-113).
- The repo assumes every task branches off `main`: root AGENTS.md, the `backlog-start` skill (`--base-branch main`) and `/merge-pr`.

### Rules for the branch (go into AGENTS.md)
- **Only Skip-specific changes go to `skip`.** Anything that builds and helps iOS on its own (refactors, Combine removal, seams) goes to `main` and reaches `skip` through the sync merge.
- **Sync:** merge `main` into `skip` (merge, not rebase, since task branches are cut from it) before a skip task starts and at least weekly. Conflicts are resolved on `skip` in a dedicated commit.
- **Lifetime:** the branch ends when the Android shell builds and `skip` is merged into `main` (the "merge skip into main" task in this milestone). After that, Android tasks branch off `main` like any other.

### Scope
1. Create `skip` off `main` and push it (ask first: it's a push to a new shared branch).
2. Mark a task's base branch with the label `skip-branch`. `backlog-start` reads it and passes `--base-branch skip`; branch names stay `KEEP-<n>-<Short-Topic>`.
3. `/merge-pr` merges into the PR's base branch. It still sets the task to Done in the PR's last commit.
4. A sync helper (script or skill step) that merges `main` into `skip`, reports conflicts and runs the iOS build.
5. CI: PRs into `skip` run the iOS build and tests (Xcode Cloud workflow from KEEP-123, or the local fastlane fallback).
6. Docs: root AGENTS.md (Tasks section), the `backlog-start`, `backlog-task` and `merge-pr` skills.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 A `skip` branch exists on origin, created from `main`
- [x] #2 `backlog-start` starts a task labelled `skip-branch` off `skip`, and its PR targets `skip`; tasks without the label still start off `main`
- [x] #3 `/merge-pr` merges a PR into its base branch and still sets the task to Done
- [x] #4 A documented sync step merges `main` into `skip` and runs the iOS build
- [x] #5 PRs into `skip` run the iOS build and tests in CI
- [x] #6 Root AGENTS.md and the backlog skills describe the branch, what may go there, the sync routine and when the branch ends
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
## Plan (awaiting approval)

This task's PR targets `main` (the rules must be where the planning checkout reads them).

### Decisions to approve
1. **Done state reaches `main` at merge time.** `backlog` on `main` doesn't see a status set only on `skip` (checked in a throwaway repo, backlog 1.55.3), so dependencies such as KEEP-113 on KEEP-130..132 would look open until KEEP-141. After merging a PR into `skip`, `/merge-pr` commits that task's file to `main` and pushes. Identical content on both sides, so the next sync merges it cleanly.
2. **Agents may push `skip` for one thing only:** a sync merge of `main` without conflicts whose iOS build passes. A conflicted sync is reported and resolved with the user; the resolution is in the merge commit.
3. **CI:** add `skip` to the target branches of the Xcode Cloud "PR Tests" workflow (start and manual start conditions; App Store Connect, done by the user or by Claude in Chrome when asked). PRs into `skip` then use compute hours like PRs into `main`.
4. **Base branch is enforced, not only documented:** the PreToolUse hook blocks creating a PR for a `skip-branch` task unless its base is `skip`.

### Phases
1. `scripts/task_base_branch.py KEEP-n` (label `skip-branch` -> `skip`, else `main`), used by the hook in `check_backlog_task.py`; unit tests.
2. `scripts/sync_skip.py`: temporary worktree of `origin/skip`, `git merge origin/main`, list conflicts, else `fastlane build`, push only if it passes, remove the worktree (kept on conflict or build failure). Unit tests on temporary repos.
3. Skills: `backlog-start` (base from the script, sync first for a skip task, skip base in the agent prompt), `backlog-task` (PR base, sync routine), `merge-pr` (no `main` pull for a `skip` base, copy the task file to `main`, never delete `skip` as a head branch), `ios-review-pr` (diff base).
4. `fastlane lint` defaults to the PR's base (`default_test_base`), so it doesn't report all of `skip` as changed; update the lane description and `ios/AGENTS.md`.
5. Docs: root AGENTS.md (Tasks: the branch, what may go there, sync before a skip task and at least weekly, ends with KEEP-141), new ADR (next free number) with rejected alternatives, ADR 0054's workflow table, doc-001 Branches section.
6. Create `skip` from `origin/main` and push (ask first), set up CI, check it with a throwaway draft PR into `skip`, then close it and delete its branch (ask first). The first sync after this PR merges brings the rules into `skip`.

### Failure paths
- Sync conflicts: files listed, nothing pushed, worktree kept, non-zero exit.
- Sync build fails, or `skip` moved during the build (push rejected): nothing forced; reported.
- `origin/skip` missing, fetch fails, `backlog` CLI missing or task not found: the scripts stop with the reason; no silent fallback to `main`.
- `/merge-pr` can't commit to `main` (checkout not on `main`, dirty, push rejected): the PR stays merged, the skill stops and prints the commands.
- No cloud run for a PR into `skip`: `cloud_tests` already falls back to local tests.
- All errors are script or skill output; no app code or UI changes.

### Tests per AC
- AC 1: `git ls-remote origin skip` equals the `main` commit it was cut from.
- AC 2: unit tests of `task_base_branch.py` and the hook (with and without the label, wrong base); dry run of the backlog-start steps for KEEP-129.
- AC 3: walk through the `merge-pr` steps in a throwaway repo for a `skip` base (task Done on both branches, next sync clean). The first real merge is KEEP-129.
- AC 4: `sync_skip.py` unit tests (clean, conflict, build failure) and one real run with its iOS build.
- AC 5: the throwaway PR gets a "PR Tests" check.
- AC 6: read AGENTS.md and the skills against the rules in the description.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-20: plan approved (all four decisions). Phases 1-5 done; phase 6 (create `skip`, CI, throwaway PR) needs the user.

Deviations from the plan:
- `scripts/backlog_to_main.py` instead of shell steps in `/merge-pr`. It copies everything the PR changed under `backlog/` (not only its task file), so follow-up tasks created on `skip` reach `main` too.
- The hook also refuses base `skip` for a task without the label.
- `default_test_base` falls back to the task's base while there is no PR (`lint` runs before the PR is opened).

Verified: 49 script tests (Python 3.9 and the default one), `release_flow_test.rb` and `xcode_cloud_test.rb`, `fastlane lint`, `fastlane affected_tests` (no tests). Walk-through for AC 3 with the real `backlog` CLI in a throwaway repo: Done and a follow-up reached `main`, the next sync merged cleanly. The first real merge into `skip` is KEEP-129.

Not exercised yet: `orca worktree create --base-branch origin/skip`, the sync's real iOS build.

DoD: no app package or screen changed (1, 2: n/a); no Swift changed (3).

Follow-ups, not done: `/ios-beta` still writes its notes from `origin/main...HEAD`, which on a skip branch includes all of `skip`. Nothing schedules the weekly sync.

2026-12-20: skip created on origin from main (031831c3), approved by the user. Real build check of sync_skip.py --build passed twice (no tests run); the second run listed no files changed by the build. Nothing was pushed by the check. The merge path itself has only run in throwaway repos, as skip and main are still equal. Xcode Cloud has started no run for this repository's PRs, so AC #5 cannot be checked yet, and skip is not yet in the PR Tests target branches.

2026-12-20, user's call ("skip the CI, tick the AC5. mark ready for merge"): AC #5 is ticked but NOT met. PRs into skip get no iOS build or tests in CI: skip is not in the PR Tests target branches, and Xcode Cloud has started no run for this repository's PRs. The docs (AGENTS.md, ADR 0075) now say so, and the ADR 0054 edit was reverted. No follow-up task was created. AC #2 is ticked on the script and hook tests; an Orca workspace has not yet been created from skip (first: KEEP-129).
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
skip exists on origin, cut from main. A task labelled skip-branch starts from skip and its PR targets it (task_base_branch.py, task hook, backlog-start, backlog-task); sync_skip.py merges main into skip, builds the iOS app and pushes when it passes; /merge-pr copies a finished skip task's backlog changes to main. Rules in root AGENTS.md and ADR 0075. Verified: script and Ruby lane tests, fastlane lint, a throwaway-repo walk-through, and the real build check (no changed files). Not done: CI on skip (AC #5 ticked at the user's request). Not yet exercised: an Orca workspace from skip, a real merge of main into skip, a real PR merge into skip.
<!-- SECTION:FINAL_SUMMARY:END -->
