---
id: KEEP-204
title: >-
  Nightly: fix failing unit tests (1):
  IntegrationTests/AppDocumentOpenCoordinatorTests/testForeground_PostedRightAfter…
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-30T01:34:00Z'
updated_date: '2026-12-30T06:56:00Z'
labels:
  - skip-branch
  - nightly-fix
  - tech
milestone: m-8
dependencies: []
references:
  - https://github.com/vpogorelskiy/Keep/pull/31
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
- [x] #1 Fix the cause so this passes: IntegrationTests/AppDocumentOpenCoordinatorTests/testForeground_PostedRightAfterStart_IsNotMissed(): failed - Timed out after 2.0s waiting for the condition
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
## Cause

`AppDocumentOpenCoordinator.appDidEnterForeground()` decides from the coordinator's own `availability`, a copy that a separate task fills from `documentAvailabilityUpdates()`. A foreground event handled before that task has delivered sees `.closed`, takes `default: break`, and is consumed: no recheck ever happens, so the test times out (a longer timeout would not help).

The registration itself is fine: `events(named:)` adds its observer synchronously and buffers the post. What is not guaranteed is the order in which the two `for await` loops run.

Not caused by the nightly's commit range (only one line in `Container+Transactions.swift` touches Integration). It is a latent race: the test passed in every earlier run we know of and failed once, under a parallel run.

Not reproduced: a standalone experiment with the same two-loop shape on macOS never swapped the order (2000 iterations per variant), so why the order swapped in the simulator is not confirmed. The fix does not depend on the order.

## Change

1. `AppDocumentOpenCoordinator.appDidEnterForeground()`: switch on `deps.cloudSharing.documentAvailability` (the store's current value, already what `retry()` reads) instead of the copy `availability`. The copy stays for observation (the app root and the recovery screen).
2. `AppDocumentOpenCoordinatorTests`: add a deterministic test where the fake's update stream delivers nothing while `documentAvailability` is `.available`; a foreground post must still call `recheck`. Write it first and see it fail. Keep `testForeground_PostedRightAfterStart_IsNotMissed` as it is.

Behavior change for the user: only a foreground that arrives in the moment between a change of availability and its delivery now acts on the new value. No UI, no ADR, no contract change.

Rejected:
- A longer `waitUntil` timeout: the event is already dropped.
- Setting `availability` synchronously in `start()`: covers launch only, the copy can still lag after later changes.
- Posting the notification later in the test: removes what the test checks.

`main` has the same window in its Combine version (`receive(on:)`), but no such test; the fix goes to `skip` only and reaches `main` with KEEP-141.

## Failure paths

No new I/O or failure path. The recheck and the retry it triggers keep their handling: an open that fails is logged by `handleOpenFailure` and shows the existing recovery situation. A foreground while automatic checks are paused, or while the document is `.closed`, `.opening` or cancelled, still does nothing.

## Tests per AC

- AC 1: `testForeground_PostedRightAfterStart_IsNotMissed` and the new deterministic test, through `test_package package:Integration` (run more than once), then the unit tests of the PR's run.
- Regression: the other `testForeground_*` tests (unavailable retries, paused does nothing, open document rechecks).
- Build and lint: `fastlane build`, `fastlane lint`.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
New test testForeground_BeforeTheAvailabilityIsDelivered_ActsOnTheStoresValue failed before the fix and passes after. Integration tests passed 3 runs in a row; fastlane build and lint green. DoD 2: no screen changes. DoD 4: no docs describe the changed detail.

PR #31 test results: fastlane cloud_tests local:true passed (89 Integration unit tests, 4 AppIntentsUITests; the cloud_tests run before it stopped on a false 'no open PR'). Android run 52696727460: build passed; the test job was still running and was not waited for, on the user's instruction (the failing suite passed).
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
The foreground handler of AppDocumentOpenCoordinator now reads the store's current availability instead of the observed copy, which a separate task fills. A foreground handled before that delivery was dropped, which failed testForeground_PostedRightAfterStart_IsNotMissed in the nightly. Added a deterministic test for the lagging copy. The swapped task order itself was not reproduced. main has the same window in its Combine version; it gets the fix with KEEP-141.
<!-- SECTION:FINAL_SUMMARY:END -->
