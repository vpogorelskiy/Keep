---
id: KEEP-151
title: Android end-to-end tests for the main flows (Compose tests or Maestro)
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:29:00Z'
updated_date: '2026-12-31T09:03:00Z'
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
- [ ] #1 End-to-end tests cover the flows in scope and pass on an emulator, starting from seeded fixtures
- [ ] #2 The tests find elements by the shared accessibility identifiers
- [ ] #3 One command runs them locally and CI runs them (per PR or nightly, as decided); android/AGENTS.md or a skill explains how to write and run them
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
