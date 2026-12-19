---
id: KEEP-124
title: Integration branch `skip` for Skip-specific work (start, merge and sync rules)
status: To Do
assignee: []
created_date: '2026-12-01T12:25:00Z'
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
- [ ] #1 A `skip` branch exists on origin, created from `main`
- [ ] #2 `backlog-start` starts a task labelled `skip-branch` off `skip`, and its PR targets `skip`; tasks without the label still start off `main`
- [ ] #3 `/merge-pr` merges a PR into its base branch and still sets the task to Done
- [ ] #4 A documented sync step merges `main` into `skip` and runs the iOS build
- [ ] #5 PRs into `skip` run the iOS build and tests in CI
- [ ] #6 Root AGENTS.md and the backlog skills describe the branch, what may go there, the sync routine and when the branch ends
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
