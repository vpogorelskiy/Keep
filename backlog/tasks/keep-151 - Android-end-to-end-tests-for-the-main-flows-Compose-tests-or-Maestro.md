---
id: KEEP-151
title: Android end-to-end tests for the main flows (Compose tests or Maestro)
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:29:00Z'
updated_date: '2026-12-31T12:09:00Z'
labels:
  - android
  - skip
  - tests
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-144
  - KEEP-142
  - KEEP-146
  - KEEP-149
references:
  - https://maestro.mobile.dev/
  - https://developer.android.com/develop/ui/compose/testing
  - https://github.com/vpogorelskiy/Keep/pull/42
type: task
project: android
ordinal: 29000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Why
The 46 XCUITest files don't run on Android. The ~329 accessibility identifiers carry over as Compose test tags, so Android end-to-end tests can reuse them.

### Scope
1. **Choose the tool** in the plan: Maestro (YAML flows, black-box, fast to write) or Compose UI tests (in Gradle, more control). Record the choice and the rejected option.
2. **Flows:** first launch and create a space, add a transaction (manual), edit and delete it, search, open a shared file fixture, the Settings round trip, app lock (if the emulator supports biometrics).
3. **Launch fixtures:** the same idea as the iOS UI-test launch fixtures (seeded `.wg` files) so the tests start from known data.
4. **Runner:** a Fastlane lane or Gradle task plus a CI job (maybe nightly if it's slow); the `android-ui-tests` skill or a section in `android/AGENTS.md`.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 End-to-end tests cover the flows in scope and pass on an emulator, starting from seeded fixtures
- [x] #2 The tests find elements by the shared accessibility identifiers
- [x] #3 One command runs them locally and CI runs them (per PR or nightly, as decided); android/AGENTS.md or a skill explains how to write and run them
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
**Tool:** Maestro 2.14.0 (pinned, checksum-verified, `android/scripts/maestro.sh`), chosen after a trial of App lock (the riskiest flow) in both tools. Rejected: Compose UI tests. Recorded in ADR 0092.

**Steps**
1. Identifiers: add the ones Android lacks (tab items, + button, Settings button, swipe actions), shared view so iOS keeps the same identifier.
2. Fixtures: two committed space files (`android/e2e/fixtures`), recorded by an opt-in test through the app's own store; the runner copies one in with `adb run-as`. No switch in the app.
3. Flows (`android/e2e/flows`) and one command `android/scripts/e2e.sh`: fresh app per flow, PIN set and removed by the script, emulator only, no retries.
4. CI: nightly GitHub workflow (`android-e2e.yml`): APK built on the `xcode-27` runner, flows on an Ubuntu emulator. Docs: ADR 0092, android/e2e/README.md, AGENTS.md, README.md.

**Failure paths** (all test tooling; the app gets identifiers only, no new error UI)
- No emulator, several devices, a physical device, or a screen lock already set: the script stops before touching anything.
- A flow fails or is interrupted: reported by name with Maestro's output and logcat; the PIN is removed by a trap; no retry.
- Maestro download with a wrong checksum: the script stops.
- Fixture format drift: the flows fail; re-record with `record-e2e-fixtures.sh`.

**Tests per AC**
- #1: flows first-launch, add-transaction, edit-and-delete-transaction, search, open-shared-file, settings-round-trip, app-lock pass on the emulator, three rounds in a row.
- #2: flows use identifiers only; system screens by resource id or the fixture's file name.
- #3: `android/scripts/e2e.sh`; the workflow's run on the PR; android/AGENTS.md section.
- Release build: `run-as` is refused for the release APK, and the app sources hold no fixture code.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Review light 2026-12-31: 0 Critical, 4 Important (1 comments, 1 project-rule, 1 state, 1 test-gap), 5 Advisory; added: none (each needs judgment)

Decisions (2026-12-31):
- Maestro, not Compose UI tests (ADR 0092, with the trial on App lock).
- Fixtures are committed space files copied into the debug app with adb run-as. Rejected: an iOS-like launch argument (a switch inside the app) and data created through the UI. Release proof: the release APK installed on the emulator answers run-as with "package not debuggable", its manifest has no debuggable flag, it holds no fixture, and app sources have no fixture code. No App lock code changed.
- The fixtures have fixed dates, so the flows select All time.
- CI runs after a merge into skip and nightly, per PR only when the test tooling changes: the APK job takes about 45 minutes on the Mac runner. The Mac nightly is untouched. The schedule trigger only starts working once the workflow is on main (KEEP-141).
- App lock is proven with a PIN as the device credential. A fingerprint is not covered.
- No retries and no ANR-dialog suppression: a failure is reported.
- Deleted-row and tab identifiers were added in the views; iOS keeps its identifiers.
Follow-ups:
- On a heavily loaded host the debug app can miss Android 5 s input deadline during startup ("Keep isn't responding"); traces show main-thread DI resolution in one case and first composition in another.
- android/Sources/Keep/KeepApp.swift prints a non-fatal compile error (NSNotification.Name.appDidEnterBackground, not guarded for Android) in every build, since KEEP-149.
- SkipUI drops accessibility identifiers inside alerts (tag editor) and on swipe buttons; swipe buttons in Accounts, Recurring and Apple Pay screens are not labelled yet.
- android.yml does not run shared/Features/Recurring tests: test.sh on that package fails with "no such module SwiftUI", so it was not a one-line addition (KEEP-150 review).

DoD: the iOS UI suites are left to the nightly runs, on the user's instruction; they were compiled with build_ui_tests. No screen changes its look, so no screenshots. Shared/Core/CoreUI and Features/Transactions tests run on iOS only (their Android test build fails; neither is in android.yml).
<!-- SECTION:NOTES:END -->

## Comments

<!-- COMMENTS:BEGIN -->
author: @claude
created: 2026-12-31T10:26:00Z

---

Review advisory (android/scripts/e2e.sh): --repeat is not validated; 0 or an empty value runs no flow and exits 0. Require a positive number.

---

author: @claude
created: 2026-12-31T10:26:00Z

---

Review advisory (android/e2e/subflows/cancel-prompt.yaml): the repeat loop has no "times" limit, so a prompt that Back no longer closes hangs the flow until the job timeout.

---

author: @claude
created: 2026-12-31T10:26:00Z

---

Review advisory (.github/workflows/android-e2e.yml): e2e/output is uploaded on failure() only, so a job cancelled by timeout-minutes leaves no Maestro logs.

---

author: @claude
created: 2026-12-31T10:26:00Z

---

Review advisory (android/scripts/e2e.sh): cleanup sets the three animation scales to 1 instead of the values they had before.

---

author: @claude
created: 2026-12-31T10:26:00Z

---

Review advisory (android/README.md): the table of opt-in tests does not list EndToEndFixtureRecorder.testRecordFixtures.

---
<!-- COMMENTS:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Android end-to-end tests: seven Maestro flows (first launch and a new space, add, edit and delete, search, open a shared file, Settings round trip, App lock with a device PIN), two committed space fixtures, one command (android/scripts/e2e.sh) and a GitHub workflow (android-e2e.yml). ADR 0092 records Maestro over Compose UI tests. The app changes are accessibility identifiers only.

Verified on 909aa2261: fastlane lint, build, build_ui_tests; unit tests 3201 passed, 0 failed, 5 skipped; android/scripts/build.sh; Android tests 149 run, 1 skipped, 0 failed; GitHub "Android" and "Android end-to-end" (7 flows on an x86_64 emulator) passed. Last local set of three rounds: 21 passed, 0 failed.

Every end-to-end failure seen on the way:
- 7c06d84cb, loaded Mac: 19/2 (open-shared-file, add-transaction: "Keep isn't responding" at startup). Repeat on a quiet Mac: 21/0.
- 52b53d647, loaded Mac: 6/1 (open-shared-file, same dialog).
- 7c06d84cb on GitHub: 0/7, the APK had no x86_64 libraries (fixed with SKIP_EXPORT_ARCHS). The next run's APK job was never picked up by a runner.
- 28690ff94: stopped in round 2 after 12 passes on the new fixture size check: adb exec-in returned before the file was written (fixed in 909aa2261).
- 909aa2261, load average above 200: 19/2 (edit-and-delete-transaction: the swipe did not open the row; first-launch: "Keep isn't responding"). Repeat on a quiet Mac, same code: 21/0.

Release proof: the release APK (built from 52b53d647; app/build.gradle.kts unchanged since) refuses run-as ("package not debuggable"), its manifest has no debuggable flag and it holds no fixture; the app sources have no fixture or test switch. App lock code is unchanged.

UI suites (iOS) are left to the nightly runs, on the user's instruction. The schedule trigger of the new workflow only starts once it is on main.
<!-- SECTION:FINAL_SUMMARY:END -->
