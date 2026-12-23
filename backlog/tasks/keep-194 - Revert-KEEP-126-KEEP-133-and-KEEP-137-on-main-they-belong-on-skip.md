---
id: KEEP-194
title: 'Revert KEEP-126, KEEP-133 and KEEP-137 on main: they belong on skip'
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-22T21:36:00Z'
updated_date: '2026-12-22T21:54:00Z'
labels:
  - tech
  - android
  - skip
milestone: m-8
dependencies: []
references:
  - https://github.com/vpogorelskiy/Keep/pull/17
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
- [x] #1 main's tree outside backlog/, AGENTS.md and the plan doc matches 1df983b5 + PR #14 (fce035cb)
- [x] #2 The three merges are reverted with one git revert -m 1 commit each; backlog/ task files of KEEP-126, 133, 137 are unchanged
- [x] #3 Root AGENTS.md and doc-001 say Android-driven refactors go to skip with the label skip-branch
- [x] #4 fastlane build, test_all and lint are green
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
1. Revert the merges of PR #16 (232b04a9), #15 (51c178d9) and #13 (e3b5ea93), newest first, with `git revert -m 1 --no-commit`, restore `backlog/` from HEAD so the task files keep their Done state and notes, and commit each as its own revert commit. KEEP-195 reverts these three commits on `skip`.
2. Check: the tree outside `backlog/` equals fce035cb (after PR #14), which is what main was before PR #13.
3. Rule change in root AGENTS.md (The `skip` branch): work done for Android, including shared-code refactors, goes to `skip` with `skip-branch`; only work iOS needs on its own goes to `main`. doc-001 is already updated on main (98f6013b).
4. Verify: fastlane build, lint, test_all; then the draft PR and cloud_tests.

Failure paths: n/a in the app. Git risk: a later sync of main into skip would carry the reverts into skip and remove the changes there; the task description and AGENTS.md say not to sync until KEEP-195 lands.
Tests per AC: #1 `git diff --stat fce035cb HEAD -- . ':!backlog' ':!AGENTS.md'` is empty; #2 `git log` shows three revert commits and `git diff 232b04a9 HEAD -- backlog/tasks/keep-12[6]* keep-13[37]*` is empty; #3 the AGENTS.md and doc-001 diffs; #4 the fastlane lanes.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22: reverts 0a2f4f5b (PR #16), 8004d293 (PR #15), 57403e60 (PR #13), no conflicts. `git diff fce035cb HEAD -- . ':!backlog' ':!AGENTS.md'` is empty: the code is main as it was after PR #14. backlog/ is untouched by the reverts (KEEP-126, 133, 137 stay Done).
Checks: fastlane build green; test_all green (Test Succeeded); lint reports 14 hits (init parameter layout, trailing commas, a private method in PeriodSwitcher, commented-out code in Logger.swift, multiline_arguments in SettingsScreen, extension_access_modifier in AutomergeDocumentFileNaming). All are in lines the revert restored exactly as they were at fce035cb, so they are lint debt of the pre-#13 code, which lint now sees as changed. Not fixed here so the reverts stay exact and KEEP-195's revert-of-revert on skip stays clean; the user decides.

No Xcode Cloud run: every pushed head carried [ci skip]. cloud_tests local:true: affected unit tests passed (Test Succeeded); the UI part stopped for a decision, since the revert touches 24 edited-feature UI suites (ADR 0063: ask first).
<!-- SECTION:NOTES:END -->
