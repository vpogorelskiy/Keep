---
id: KEEP-190
title: >-
  Nightly: fix failing ui tests (4):
  KeepUITests/TagsUITests/testEmptyStateAddsATag()
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-19T01:36:00Z'
updated_date: '2026-12-19T18:23:00Z'
labels:
  - nightly-fix
  - tech
milestone: m-1
dependencies: []
references:
  - https://github.com/vpogorelskiy/Keep/pull/2
priority: high
type: bug
project: ios
ordinal: 134000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
The nightly failed on `main`. Research the failures and write a plan in this task; wait for the user's approval before changing code.

- Stage: UI tests
- Tested commit: `7ef41185a199fcae31ab5cd5d5188a05a31de5d5`
- Commit range: `nightly/keep-1.0.0-13..7ef41185a199fcae31ab5cd5d5188a05a31de5d5`
- Nightly log: `~/Library/Logs/KeepNightly/2026-12-19-0100.log`
- Unit results: `ios/fastlane/test_output/unit/`
- Unit log: `ios/fastlane/test_output/logs/unit-tests.log`
- UI results and per-test app logs: `ios/fastlane/test_output/ui/`

## Failing tests

UI tests:
- KeepUITests/TagsUITests/testEmptyStateAddsATag(): XCTAssertTrue failed
- KeepUITests/TagsUITests/testListShowsCountsAndRenamesATag(): XCTAssertTrue failed
- KeepUITests/TagsUITests/testNewUnusedTagIsDeletedWithUndo(): XCTAssertTrue failed
- KeepUITests/TagsUITests/testRenameOntoAnExistingTagAsksForAnotherName(): XCTAssertTrue failed
## Stage errors

- UI tests: Tests have failed
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Fix the cause so this passes: KeepUITests/TagsUITests/testEmptyStateAddsATag(): XCTAssertTrue failed
- [x] #2 Fix the cause so this passes: KeepUITests/TagsUITests/testListShowsCountsAndRenamesATag(): XCTAssertTrue failed
- [x] #3 Fix the cause so this passes: KeepUITests/TagsUITests/testNewUnusedTagIsDeletedWithUndo(): XCTAssertTrue failed
- [x] #4 Fix the cause so this passes: KeepUITests/TagsUITests/testRenameOntoAnExistingTagAsksForAnotherName(): XCTAssertTrue failed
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
## Cause (research 2026-12-19)

The four tests are the ones that submit the New Tag / Rename alert through `TagsUITests.submitNameAlert`. In all four, the Add/Save tap went to y=506 or 519, where the button sits when the software keyboard is hidden. With the keyboard up it is at about y=359. The alert's action never ran (no `alert_action_tapped` in the app log) and the alert stayed open.

The recording of `testEmptyStateAddsATag` shows why: while XCUITest typed, the keyboard minimized, the alert re-centred lower, and the keyboard came back before the tap arrived. A race in the test, not an app defect. A user taps the button they see.

Likely trigger, NOT proven: `ET-keep-nightly` has `AutomaticMinimizationEnabled = true` in `com.apple.keyboard.preferences`, written during that run (01:25, the Tags tests ran about 02:24). This worktree's simulator had no such key. Not reproduced: the four tests pass here unchanged, and two of them also passed after setting the key to true (it read false after the run, so it may not have held).

## Plan (test code only, no app code)

1. `ios/KeepUITests/TagsUITests.swift`, `submitNameAlert`:
   - Tap the text field only when it has text to delete. An empty alert field is already focused, and the extra tap opened the AutoFill menu in the recording (`TagsScreenshotTests.test_deletedUndo` types without it).
   - After typing, wait until the keyboard is up and the button's frame has stopped moving, then tap.
   - Assert that the alert's button was really tapped (the alert closes; for "name exists" it comes back with the message), so a miss fails with a clear message instead of a missing row.
2. `ios/KeepUITests/Screenshots/TagsScreenshotTests.swift`, `test_renameNameExists`: the same wait before tapping Save.
3. Time-boxed (30 min): try again to reproduce with the minimization setting on this worktree's simulator, confirming it holds during the test. If it reproduces, prove the fix against it. If not, record that and rely on step 4.
4. Run the four tests three times locally, then the PR's cloud tests. The next nightly is the real confirmation.

Rejected:
- Setting the simulator keyboard preference in the Fastlane lanes: it rests on the unproven trigger, and the setting is rewritten by the system.
- Submitting with the return key: SwiftUI alerts don't guarantee it runs the intended button.
- Retrying the tap or raising timeouts: hides the race.

## Failure paths

No app code changes, so no new user-visible, logging or tracking paths. In the test helper: if the keyboard never appears or the button never settles within 5 s, or the tap doesn't close the alert, the test fails with a message naming which.

If XCUITest reports no keyboard on a host where the hardware keyboard is used, the wait must require only a stable button frame rather than fail; check this in step 1.

## Tests per AC

- AC1 `testEmptyStateAddsATag`, AC2 `testListShowsCountsAndRenamesATag`, AC3 `testNewUnusedTagIsDeletedWithUndo`, AC4 `testRenameOntoAnExistingTagAsksForAnotherName`: each passes three local runs and in the PR's cloud run.
- Screenshot suite change: compiles (`fastlane build_ui_tests`).
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-19 research: nightly results are in ~/Developer/keep-nightly/ios/fastlane/test_output/ui (the next nightly overwrites them). Tags tests passed in the nightlies that ran them from 2026-12-04 to 12-17 on Xcode 27.2; Tags app code has only comment changes since nightly/keep-1.0.0-13. Local unchanged runs on 2026-12-19: the four tests pass. During research the worktree simulator ET-KEEP-190 got AutomaticMinimizationEnabled written (reads false afterwards).

Plan written, waiting for the user's approval. No code changed.

2026-12-19: plan approved by the user. Work moved to the Keep repository (workspace orca/workspaces/Keep/KEEP-190-Nightly-UI-Fix). The keep-nightly worktree belongs to the old ExpenseTracker repo, so its runs test this fix only once the nightly is pointed at Keep.

2026-12-19 reproduced: with AutomaticMinimizationEnabled re-written every second on the worktree simulator during the test, testEmptyStateAddsATag fails with the old helper (last tap at y=506, no alert_action_tapped, BaseUITest.swift:175, as on the nightly) and passes with the new one. What sets the value on the nightly simulator is still unknown. The setting was set back to false afterwards.
Verification: the four tests passed three local runs (12 of 12); build_ui_tests and lint pass. No app code changed, so no unit tests or docs apply, and the screenshot change is compile-checked only.

2026-12-19: fastlane cloud_tests local:true passed (unit tests of the selection and 8 UI tests, 0 failures). Draft PR: https://github.com/vpogorelskiy/Keep/pull/2
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
The four Tags UI tests failed because the tag alert moved while XCUITest was typing (the keyboard minimized and came back), so the Add/Save tap missed. Test code only: tapAlertButton waits for the button to stop moving, the empty field is no longer tapped again, and the helper checks that the tap took effect. Reproduced by forcing AutomaticMinimizationEnabled on the simulator: the old helper fails like the nightly, the new one passes. Also passed: three local runs of the four tests, lint, build_ui_tests, cloud_tests local:true. Follow-ups: what turns the setting on for the nightly simulator is unknown; the keep-nightly worktree still belongs to the old ExpenseTracker repo.
<!-- SECTION:FINAL_SUMMARY:END -->
