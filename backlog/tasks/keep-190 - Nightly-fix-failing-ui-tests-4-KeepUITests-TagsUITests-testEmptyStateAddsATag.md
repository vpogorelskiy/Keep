---
id: KEEP-190
title: >-
  Nightly: fix failing ui tests (4):
  KeepUITests/TagsUITests/testEmptyStateAddsATag()
status: To Do
assignee: []
created_date: '2026-12-19T01:36:00Z'
labels:
  - nightly-fix
  - tech
milestone: m-1
dependencies: []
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
- [ ] #1 Fix the cause so this passes: KeepUITests/TagsUITests/testEmptyStateAddsATag(): XCTAssertTrue failed
- [ ] #2 Fix the cause so this passes: KeepUITests/TagsUITests/testListShowsCountsAndRenamesATag(): XCTAssertTrue failed
- [ ] #3 Fix the cause so this passes: KeepUITests/TagsUITests/testNewUnusedTagIsDeletedWithUndo(): XCTAssertTrue failed
- [ ] #4 Fix the cause so this passes: KeepUITests/TagsUITests/testRenameOntoAnExistingTagAsksForAnotherName(): XCTAssertTrue failed
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
