---
id: KEEP-151
title: Android end-to-end tests for the main flows (Compose tests or Maestro)
status: To Do
assignee: []
created_date: '2026-12-01T12:29:00Z'
updated_date: '2026-12-25T16:13:00Z'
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
