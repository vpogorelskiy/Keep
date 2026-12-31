---
id: KEEP-205
title: >-
  Nightly: fix failing ui tests (3):
  KeepUITests/AccountsUITests/testDefaultMarkerFollowsDefaultAccount()
status: To Do
assignee: []
created_date: '2026-12-31T02:33:00Z'
labels:
  - nightly-fix
  - tech
milestone: m-1
dependencies: []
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
- [ ] #1 Fix the cause so this passes: KeepUITests/AccountsUITests/testDefaultMarkerFollowsDefaultAccount(): XCTAssertTrue failed - Second account isn't marked Default: accounts.row.Second Account = "Second Account, Default account, Cash · USD, $0.00"; accounts.row.First Account = "First Account, Cash · USD, $0.00"
- [ ] #2 Fix the cause so this passes: KeepUITests/OverviewUITests/testPeriodMenuSwitchesToWeek(): Asynchronous wait failed: Exceeded timeout of 5 seconds, with unfulfilled expectations: "Expect predicate `label != "December 2026"` for object "overview.dateSwitcher.title" Button".
- [ ] #3 Fix the cause so this passes: KeepUITests/AccountsUITests/testPickedIconIsSavedAndSelectedOnEdit(): XCTAssertTrue failed
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
