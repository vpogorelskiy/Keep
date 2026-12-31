---
id: KEEP-141
title: Merge the `skip` integration branch into main and retire it
status: To Do
assignee: []
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-31T07:28:00Z'
labels:
  - tech
  - android
  - skip
milestone: m-8
dependencies:
  - KEEP-134
  - KEEP-135
  - KEEP-136
  - KEEP-138
  - KEEP-139
  - KEEP-140
  - KEEP-142
  - KEEP-144
  - KEEP-145
  - KEEP-146
  - KEEP-147
  - KEEP-148
  - KEEP-149
  - KEEP-150
  - KEEP-151
  - KEEP-152
  - KEEP-153
  - KEEP-154
  - KEEP-193
  - KEEP-195
  - KEEP-196
  - KEEP-197
type: chore
project: shared
ordinal: 19000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
**ON HOLD (user, 2026-12-31): don't start this task and don't merge `skip` into `main`, even when every other task of the milestone is done. It waits for the user's explicit go-ahead.** Until then `skip` stays the integration branch, and the nightly builds it.

Part of the Android (Skip) plan, the last task of the milestone. **PR:** `skip` → `main`.

### Why
`skip` holds all the Android work until the app is ready, so `main` carries only what ships with iOS (changed 2026-12-23; before, the merge came right after the shell). The cost is a long-lived branch that edits the same shared views as iOS features, so sync it at least weekly.

### Scope
1. Final `main` → `skip` sync, then a PR from `skip` into `main`. Review it as a whole: iOS build settings, Package.resolved, the app target, Fastlane lanes.
2. **Verify iOS is unaffected:** fastlane build, test_all and the UI suites pass; the iOS app size and launch time are compared with `main` before the merge.
3. **Android CI** runs on `main` (KEEP-139's job).
4. **Shared package location:** carry out what the KEEP-113 ADR decided (e.g. move `ios/Packages` shared packages to a top-level folder), or record that they stay.
5. **Workflow:** remove the `skip-branch` label handling, or keep it documented as unused. Update AGENTS.md (branch rule, layout), the backlog skills, and `android/AGENTS.md`. Point the nightly build back at `main` (KEEP-197). Delete the `skip` branch (ask first).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 skip is merged into main; fastlane build, test_all and the UI suites pass on main, and the iOS app size and launch time match main before the merge (numbers in the notes)
- [ ] #2 The Android build and tests run in CI on main
- [ ] #3 The shared-package location from the KEEP-113 ADR is applied, or the decision to keep ios/Packages is recorded
- [ ] #4 AGENTS.md, android/AGENTS.md and the backlog skills no longer describe an active skip branch; the skip branch is deleted
- [ ] #5 The nightly is back on main: nightly_beta.sh and install_nightly.sh use origin/main, nightly fix tasks drop skip-branch/m-8 and start from origin/main, docs say so (undoes KEEP-197); the job is reinstalled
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

2026-12-30 (KEEP-203, ADR 0087): scope 4 and AC #3 are done on skip: shared packages are in shared/Packages. Before merging skip into main, add `shared/Packages` to the files filter of Xcode Cloud's "PR Tests" by hand (ADR 0054 → Workflow "PR Tests", row Files and folders). Without it a PR that changes only shared packages starts no cloud run.

2026-12-30 (KEEP-203): the shared packages are in `shared/` (no `Packages` level). The folder to add to Xcode Cloud's files filter is `shared`, not `shared/Packages` as in the note above.
<!-- SECTION:NOTES:END -->
