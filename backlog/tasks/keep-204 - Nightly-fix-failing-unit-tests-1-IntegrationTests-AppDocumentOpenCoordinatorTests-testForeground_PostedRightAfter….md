---
id: KEEP-204
title: >-
  Nightly: fix failing unit tests (1):
  IntegrationTests/AppDocumentOpenCoordinatorTests/testForeground_PostedRightAfter…
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-30T01:34:00Z'
updated_date: '2026-12-30T01:35:00Z'
labels:
  - skip-branch
  - nightly-fix
  - tech
milestone: m-8
dependencies: []
priority: high
type: bug
project: ios
ordinal: 146000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
The nightly failed on `skip`. Research the failures and write a plan in this task; wait for the user's approval before changing code.

- Stage: unit tests
- Tested commit: `ebdb90bf71ee149ee82704d094520241543ea588`
- Commit range: `nightly/keep-1.0.0-20..ebdb90bf71ee149ee82704d094520241543ea588`
- Nightly log: `/Users/vpogorelskiy/Library/Logs/KeepNightly/2026-12-30-0100.log`
- Unit results: `ios/fastlane/test_output/unit/`
- Unit log: `ios/fastlane/test_output/logs/unit-tests.log`
- UI results and per-test app logs: `ios/fastlane/test_output/ui/`

## Failing tests

unit tests:
- IntegrationTests/AppDocumentOpenCoordinatorTests/testForeground_PostedRightAfterStart_IsNotMissed(): failed - Timed out after 2.0s waiting for the condition
## Stage errors

- unit tests: Exit status of command 'set -o pipefail && xcodebuild test -workspace '/Users/vpogorelskiy/Developer/keep-nightly/ios/Keep.xcworkspace' -scheme Keep -testPlan UnitTests -maximum-parallel-testing-workers 3 -destination 'platform=iOS Simulator,id=CDBDBC24-5409-4D69-B76B-E18F1871AE2A' -resultBundlePath '/Users/vpogorelskiy/Developer/keep-nightly/ios/fastlane/test_output/unit/UnitTests.xcresult' 2>&1 | tee '/Users/vpogorelskiy/Developer/keep-nightly/ios/fastlane/test_output/logs/unit-tests.log' | xcpretty --no-color' was 65 instead of 0.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Fix the cause so this passes: IntegrationTests/AppDocumentOpenCoordinatorTests/testForeground_PostedRightAfterStart_IsNotMissed(): failed - Timed out after 2.0s waiting for the condition
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
