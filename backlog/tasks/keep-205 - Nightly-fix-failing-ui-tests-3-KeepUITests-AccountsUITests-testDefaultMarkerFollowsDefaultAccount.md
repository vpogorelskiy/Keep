---
id: KEEP-205
title: >-
  Nightly: fix failing ui tests (3):
  KeepUITests/AccountsUITests/testDefaultMarkerFollowsDefaultAccount()
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-31T02:33:00Z'
updated_date: '2026-12-31T06:10:00Z'
labels:
  - nightly-fix
  - tech
milestone: m-1
dependencies: []
references:
  - https://github.com/vpogorelskiy/Keep/pull/38
priority: high
type: bug
project: ios
ordinal: 147000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
The nightly failed on `main`. Research the failures and write a plan in this task; wait for the user's approval before changing code.

- Stage: UI tests
- Tested commit: `9fa9ee4f94ddee9c40091ad65f5469ee79084b03`
- Commit range: `nightly/keep-1.0.0-16..9fa9ee4f94ddee9c40091ad65f5469ee79084b03`
- Nightly log: `/Users/vpogorelskiy/Library/Logs/KeepNightly/2026-12-31-0100.log`
- Unit results: `ios/fastlane/test_output/unit/`
- Unit log: `ios/fastlane/test_output/logs/unit-tests.log`
- UI results and per-test app logs: `ios/fastlane/test_output/ui/`

## Failing tests

UI tests:
- KeepUITests/AccountsUITests/testDefaultMarkerFollowsDefaultAccount(): XCTAssertTrue failed - Second account isn't marked Default: accounts.row.Second Account = "Second Account, Default account, Cash · USD, $0.00"; accounts.row.First Account = "First Account, Cash · USD, $0.00"
- KeepUITests/OverviewUITests/testPeriodMenuSwitchesToWeek(): Asynchronous wait failed: Exceeded timeout of 5 seconds, with unfulfilled expectations: "Expect predicate `label != "December 2026"` for object "overview.dateSwitcher.title" Button".
- KeepUITests/AccountsUITests/testPickedIconIsSavedAndSelectedOnEdit(): XCTAssertTrue failed
## Stage errors

- UI tests: Tests have failed
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Fix the cause so this passes: KeepUITests/AccountsUITests/testDefaultMarkerFollowsDefaultAccount(): XCTAssertTrue failed - Second account isn't marked Default: accounts.row.Second Account = "Second Account, Default account, Cash · USD, $0.00"; accounts.row.First Account = "First Account, Cash · USD, $0.00"
- [x] #2 Fix the cause so this passes: KeepUITests/OverviewUITests/testPeriodMenuSwitchesToWeek(): Asynchronous wait failed: Exceeded timeout of 5 seconds, with unfulfilled expectations: "Expect predicate `label != "December 2026"` for object "overview.dateSwitcher.title" Button".
- [x] #3 Fix the cause so this passes: KeepUITests/AccountsUITests/testPickedIconIsSavedAndSelectedOnEdit(): XCTAssertTrue failed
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
### Findings

No app bug and no code regression found. The three failures are UI-test timeouts on an overloaded Mac.

- UI run: 8564 s for 216 tests; the earlier runs since 2026-12-12 took 5157-5314 s. Some suites ran 2-2.5x slower.
- Load average right after the run (03:34): 13 / 45 / 99 (1/5/15 min) on 8 cores, 16 GB RAM, 10 of 11 GB swap used.
- KEEP-146, KEEP-201 and KEEP-202 Android work ran during the nightly: Gradle builds from 01:21 to 03:31 and an emulator. The machine-wide xcodebuild lock does not cover Gradle, the emulator or Android Swift builds.
- testDefaultMarkerFollowsDefaultAccount: the recording shows the star moving within ~1.5 s. One label query took over 2 s, so the 3 s wait expired; the failure message itself prints the correct labels.
- testPeriodMenuSwitchesToWeek: the title already read "Dec 27, 2026 - Jan 2, 2027". The single predicate check took over 4 s of the 5 s wait.
- testPickedIconIsSavedAndSelectedOnEdit: saving took ~20 s from the tap (app log: the document write alone took ~15 s; in the other test a save took under 1 s). The row appeared after the 5 s wait had expired; it is in the failure's hierarchy snapshot.

The load is correlated in time, not reproduced: the slow save has not been re-created on an idle machine.

### Plan

1. `KeepUITests/Support/BaseUITest.swift`: raise the default timeout of `waitFor` and `waitForButton` from 5 s to 30 s. Both assert existence and return as soon as the element appears, so passing runs are not slower; a real failure takes up to 25 s longer to report.
2. `KeepUITests/AccountsUITests.swift`: `waitForLabel` default 3 s to 30 s; same for the "Set as Default" wait and the row-order `waitUntil` in testDefaultMarkerFollowsDefaultAccount.
3. `KeepUITests/OverviewUITests.swift`: period-change expectation 5 s to 30 s.
4. Run the three tests, then lint. No app code changes.

Rejected: changing app code (no defect found); retrying failed tests in the nightly (hides real flakiness).

Not in this task (follow-up, if wanted): make Android builds and the emulator take the machine-wide lock or wait while the nightly runs. It lives on `skip`, and timeouts alone will not protect the other 213 tests from the same load.

### Failure paths
No app behaviour changes. A real UI defect still fails the same assertion, only later. If the load is worse than on 2026-12-31, these or other tests can fail again.

### Tests per AC
- AC1: `ui_test_suite suite:AccountsUITests test:testDefaultMarkerFollowsDefaultAccount`
- AC2: `ui_test_suite suite:OverviewUITests test:testPeriodMenuSwitchesToWeek`
- AC3: `ui_test_suite suite:AccountsUITests test:testPickedIconIsSavedAndSelectedOnEdit`
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Verified 2026-12-31: the three tests pass locally (ui_test_suite single tests), with load averages of about 150-230 shortly after the run, so under heavier load than the nightly had at its end. The tests took 35-87 s each. Lint passes.

PR #38: Xcode Cloud started no run (checked for a3d356e6 and eea6d6c5; App Store Connect listed no open PR for the branch). Local fallback 2026-12-31: unit tests passed (2883 passed, 2 skipped, 0 failed). Its UI part did not run: it needs a go-ahead for the AccountsUITests and OverviewUITests suites (ADR 0063). PR stays draft until then.
<!-- SECTION:NOTES:END -->
