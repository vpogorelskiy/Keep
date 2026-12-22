---
id: KEEP-141
title: Merge the `skip` integration branch into main and retire it
status: To Do
assignee: []
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-22T07:35:00Z'
labels:
  - tech
  - android
  - skip
milestone: m-8
dependencies:
  - KEEP-140
type: chore
project: shared
ordinal: 19000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3 gate. **PR:** `skip` → `main`.

### Why
Once the foundation packages build under Skip (KEEP-139) and the shell runs (KEEP-140), the remaining Android work is mostly `android/` code and `#if os(Android)` branches in shared SwiftUI views: the same files iOS features edit. Keeping that on a side branch for months would pile up conflicts. From here on, Android tasks branch off `main` like any other.

### Scope
1. Final `main` → `skip` sync, then a PR from `skip` into `main`. Review it as a whole: iOS build settings, Package.resolved, the app target, Fastlane lanes.
2. **Verify iOS is unaffected:** fastlane build, test_all and the UI suites pass; the iOS app size and launch time are compared with `main` before the merge.
3. **Android CI** runs on `main` (KEEP-139's job).
4. **Shared package location:** carry out what the KEEP-113 ADR decided (e.g. move `ios/Packages` shared packages to a top-level folder), or record that they stay.
5. **Workflow:** remove the `skip-branch` label handling, or keep it documented as unused. Update AGENTS.md (branch rule, layout), the backlog skills, and `android/AGENTS.md`. Relabel open m-8 tasks from `skip-branch` to base `main`. Delete the `skip` branch (ask first).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 skip is merged into main; fastlane build, test_all and the UI suites pass on main, and the iOS app size and launch time match main before the merge (numbers in the notes)
- [ ] #2 The Android build and tests run in CI on main
- [ ] #3 The shared-package location from the KEEP-113 ADR is applied, or the decision to keep ios/Packages is recorded
- [ ] #4 AGENTS.md, android/AGENTS.md and the backlog skills no longer describe an active skip branch; open m-8 tasks no longer carry the skip-branch label; the skip branch is deleted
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
2026-12-22 (KEEP-113 go, ADR 0080): The merge also brings ADRs 0076 to 0079 and ADR 0080's decision into main.
<!-- SECTION:NOTES:END -->
