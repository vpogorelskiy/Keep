---
id: KEEP-129
title: Skip Fuse shell in android/ building the shared core packages
status: To Do
assignee: []
created_date: '2026-12-01T12:25:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-124
  - KEEP-125
references:
  - https://skip.dev/docs/modes/
  - https://skip.dev/docs/project-types/
  - https://skip.dev/docs/porting/
  - >-
    backlog/tasks/keep-113 -
    Skip-Swift-on-Android-as-an-alternative-to-the-Flutter-migration.md
type: spike
project: android
ordinal: 6000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 1 (KEEP-113). **Base branch:** `skip` (label `skip-branch`).

### Goal
The smallest Android app built with Skip Fuse in this monorepo, linking the shared Swift packages from `ios/Packages` by path, with their unit tests running on an emulator.

### Scope
1. **Toolchain:** Skip (`brew install skiptools/skip/skip`), the Swift SDK for Android (Swift 6.3+), Android Studio and an emulator. Run `skip checkup` and record the versions.
2. **Project layout:** an `android/` folder holding the Skip app package and its Gradle project, next to `ios/`. Shared packages stay in `ios/Packages` for now; whether they move to a top-level folder is decided in the ADR (KEEP-113). Check how Skip's `Darwin/` + `Android/` + `Skip.env` layout fits without touching the iOS Xcode project.
3. **Shared packages:** add the skipstone plugin and `Skip/skip.yml` (Fuse mode) to CoreDomain, CoreUtilities and StorageApi. Gate the Android-only dependencies so the iOS build is unchanged (SkipZero).
4. **Verify:** `skip android build`, and `skip android test` for CoreDomain's XCTests.
5. **iOS stays as it is:** fastlane build and test_all are green, and the app size is unchanged.
6. **Docs:** `android/README.md` (setup, commands, versions); a short `android/AGENTS.md`; the root AGENTS.md layout table lists `android/`.

### Record in the notes
Build times (cold and incremental), the APK size of the empty shell, and every setup problem with its fix.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 android/ builds an APK that launches a placeholder screen on an Android emulator
- [ ] #2 CoreDomain, CoreUtilities and StorageApi build for Android, and CoreDomain's XCTests pass with skip android test
- [ ] #3 fastlane build and test_all stay green and the iOS app size does not change
- [ ] #4 android/README.md lists the setup, commands and toolchain versions; root AGENTS.md lists android/ in the layout table
- [ ] #5 The notes record build times, the APK size and the setup problems
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
