---
id: KEEP-129
title: Skip Fuse shell in android/ building the shared core packages
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:25:00Z'
updated_date: '2026-12-21T09:24:00Z'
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
  - https://github.com/vpogorelskiy/Keep/pull/6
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
- [x] #1 android/ builds an APK that launches a placeholder screen on an Android emulator
- [x] #2 CoreDomain, CoreUtilities and StorageApi build for Android, and CoreDomain's XCTests pass with skip android test
- [x] #3 fastlane build and test_all stay green and the iOS app size does not change
- [x] #4 android/README.md lists the setup, commands and toolchain versions; root AGENTS.md lists android/ in the layout table
- [x] #5 The notes record build times, the APK size and the setup problems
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
Approved by the user 2026-12-20 (D1, D2 with OpenCombine, D3 including the Android SDK licences).

Findings (2026-12-20)
- The Mac has no Android tooling: no skip, adb, emulator, Android Studio or Swift Android SDK. Present: Xcode 27.2 / Swift 6.4.2, JDK 21, Homebrew, 163 GB free.
- The three packages don't compile for Android as they are. CoreDomain: 9 repository protocols use Combine (KEEP-128 moved only TagRepository; the rest is KEEP-133, after the go/no-go), CryptoKit in 2 value objects, OSAllocatedUnfairLock in Amount. CoreUtilities: Combine, UIKit, UserNotifications, SwiftUI, os.log. StorageApi: Combine, os, UniformTypeIdentifiers.
- Skip's own "iOS unaffected" switch (SKIP_ZERO=1) is opt-out: every iOS build (Xcode, fastlane, Xcode Cloud) would have to set it, or it resolves the Skip packages and runs the skipstone plugin.
- Known upstream risks with Swift 6.4: skiptools/skip#735 (swift build fails on duplicate static libraries in a new Fuse app), skiptools/skipstone#244 (skip android test can't find the test binary; that repo is now archived, the tool moved to skiptools/skip). Docs disagree on whether Fuse tests run XCTest.

Decisions for the user
- D1 Gating: opt-in. The manifests add Skip packages, plugin and Android-only dependencies only when the environment has KEEP_ANDROID=1, which the android/ scripts set. iOS resolves exactly what it does today. Rejected: SKIP_ZERO opt-out (above); unconditional Skip dependencies (changes iOS resolution, adds plugin trust to CI).
- D2 Combine on Android: OpenCombine, an Android-only dependency under KEEP_ANDROID; `#if canImport(Combine)` around the imports only, so Android has the same protocols as iOS. Risk: last release April 2023, checked in phase 1; if it fails there, leave the publisher members out on Android and tell the user. KEEP-133 removes the dependency. Rejected: leaving the streams out (Android protocols would differ, KEEP-132 fakes would need their own streams); doing KEEP-133 first (large refactor before the go/no-go).
- D3 Installs on this Mac: brew tap skiptools/skip (third-party tap) + skip, Android Studio, swiftly with the matching swift.org toolchain, the Swift Android SDK, one arm64 emulator image. Includes accepting the Android SDK licences.

Phase 1: toolchain and risk check (stop and report if it fails)
- Install (D3), run `skip checkup --native`, record versions.
- In a temporary folder outside the repo, `skip init` a native app; build it, launch it on the emulator, run its XCTests with `skip android test`, and build OpenCombine for Android with one publisher test. This answers the Swift 6.4 and OpenCombine risks before any repo change. A workaround such as `--build-system native` or a pinned older toolchain is recorded; no workaround means asking the user.

Phase 2: android/ shell
- android/ is the Skip app package (Package.swift, Sources/, Skip.env, Darwin/, Android/), generated with `skip init`, placeholder screen only. Darwin/ is the generator's unused iOS project: keep it unless the Android build works without it. ios/ project and workspace untouched.
- android/scripts/ wrappers set KEEP_ANDROID=1.

Phase 3: shared packages (CoreDomain, CoreUtilities, StorageApi)
- Gated block at the end of each manifest: skip + skip-fuse, skipstone plugin on targets and test targets, swift-crypto for CoreDomain; Sources/<Target>/Skip/skip.yml with mode: native.
- Guards: Combine imports -> OpenCombine on Android (D2); CryptoKit -> swift-crypto on Android; OSAllocatedUnfairLock -> NSLock on Android; UIKit/UserNotifications/SwiftUI files behind canImport; os.log -> SkipFuse's logger on Android; UniformTypeIdentifiers members behind canImport.
- app shell links the three by path (../ios/Packages/...). `skip android build`, then `skip android test` for CoreDomain.

Phase 4: docs
- android/README.md (setup, commands, versions, APK size), android/AGENTS.md, root AGENTS.md layout table, ADR for D1 and D2 with the rejected alternatives. .gitignore entries for Gradle output.

Failure paths
- No new runtime I/O or user-facing states; the shell shows a static screen.
- Toolchain or upstream bug blocks the build: phase 1 finds it before repo changes; report, with the version and issue link.
- SHA-256/SHA-1 differs between CryptoKit and swift-crypto (would break occurrence IDs across platforms): the MerchantKey and OccurrenceID vector tests run on both.
- An Android build writes Skip pins into a tracked ios/Packages/*/Package.resolved: not committed; the wrapper scripts restore it, README says so.
- skip.yml reported as an unhandled file in the iOS build: check the build log; handle in the manifest.
- A guard silently removes something from iOS: every guard is canImport/os(Android) so the Apple branch is unchanged; build + test_all prove it.

Tests per AC
- AC1: build the APK, launch on the emulator, screenshot in the notes.
- AC2: `skip android build` of the three packages; `skip android test` output for CoreDomain, test count compared with the iOS run (guards against 0 tests executed).
- AC3: `fastlane build` and `fastlane test_all` green; no diff in any Package.resolved; Release archive size before and after.
- AC4: README and AGENTS.md reviewed against the commands actually run (re-run them from a clean android/.build).
- AC5: notes with cold and incremental build times, APK size (debug and release), setup problems and fixes.

PR: draft with --base skip. No CI on skip, so tests run locally.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Phase 1 (2026-12-20) passed. Versions: skip 1.9.27, Swift 6.4.2 (Xcode 27.2), Swift Android SDK 6.4.2, NDK r30, swiftly 1.2.0, Gradle 9.9.4, Homebrew openjdk 27 (skip checkup/emulator), Android Studio 2026.2.3, emulator API 34 google_apis arm64-v8a. Probe app outside the repo: skip android build (2:05 cold, packages cached partly), skip android test ran XCTest and Swift Testing, OpenCombine 0.14 built and passed, gradle assembleDebug (6:22 cold) launched on the emulator; template debug APK 233 MB. skiptools/skip#735 and skipstone#244 did not reproduce. Setup problems: 'skip checkup' fails with adb not found until platform-tools is installed ('skip android emulator create' installs it) and ANDROID_HOME/platform-tools is on PATH; brew needs 'brew trust skiptools/skip'.

Phases 2-4 (2026-12-20).
Verified: the debug APK launches on emulator-34 (API 34, arm64) and shows the placeholder; skip android build passes for CoreDomain, CoreUtilities, StorageApi; skip android test CoreDomain ran 128 of 128 declared XCTest methods, 0 failures; fastlane build, lint, test_all (2884: 2880 passed, 4 skipped) green; no tracked Package.resolved changed. No screenshot file is kept: the screen is the words Keep and Android shell (KEEP-129).
Build times (M1 Pro 16 GB, clean copy, SwiftPM and Gradle download caches warm): cold assembleDebug 186 s, no change 29 s, one-line Swift change 31 s, assembleRelease after debug 387 s.
APK size: debug 265-290 MB (arm64 only). Release 469 MB = three ABIs (armeabi-v7a 143, arm64-v8a 157, x86_64 153 MB of unstripped libraries, stored uncompressed; Skip's template sets keepDebugSymbols). arm64 alone: 157 MB as built, about 80 MB after llvm-strip, 29 MB zipped. Largest: _FoundationICU 46 MB, libKeep 23 MB, FoundationNetworking 16 MB.
Setup problems and fixes: (1) a skipstone target without a Skip dependency gets a broken build.gradle.kts (skiptools/skip#154): CoreDomain depends on SkipFuse. (2) Skip declares an internal UserDefaults alias (SharedPreferences) in modules using it: UserDefaultsStorage.init takes Foundation.UserDefaults? and resolves .standard in the body. (3) NumberFormatter on Android gives 2 fraction digits for every currency (JPY, KWD wrong): Amount.fractionDigits uses Decimal.FormatStyle on Android. (4) SkipFuse has no os_log: Logger writes through AndroidLogging on Android. (5) Android builds rewrite tracked ios/Packages/**/Package.resolved: the scripts restore them.
Deviations from the plan: the skipstone plugin is on the main targets only (native XCTest does not need it on test targets); Darwin/ removed (cold build passed without it); UserDefaultsStorage and Amount changes are beyond the planned guards; android/Package.resolved is committed (generator ignored it).
For KEEP-139: CoreUtilities tests do not compile for Android (UserDefaults ambiguous in two test files); CurrencyFormatter is unchecked for the NumberFormatter difference.
For KEEP-132: OpenCombine builds and passed a publisher probe; its last release is from 2023.

iOS app size (fastlane archive app:release, both built at the same path, origin/skip 681acbb8 vs 532459df): main binary 18,358,800 bytes both; IPA 25,815,468 vs 25,815,423; no Skip or OpenCombine files or symbols. (Built at different worktree paths the binary differs by 16 KB, from #file path strings.)
DoD: no screen changes in the iOS app, so no Penpot comparison or UI tests (#2). Lint clean (#3). No CI on skip: test_all run locally instead of cloud_tests.

After review: Amount.fractionDigits is now a hard-coded table (the user's choice), replacing the NumberFormatter call, its lock-guarded cache, the Android NSLock stand-in and the FormatStyle branch. The values are what NumberFormatter returns on Apple platforms; AmountTests compares them for every ISO currency code there. Checked: test_package CoreDomain, fastlane build and lint, Android CoreDomain tests (128/128) and assembleDebug.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
The Android shell exists and the three core packages build for Android.

**Changed**
- android/: Skip Fuse app (placeholder screen), Gradle project, scripts, README, AGENTS.md; listed in the root layout table.
- CoreDomain, CoreUtilities, StorageApi: Android part of the manifests behind KEEP_ANDROID=1, skip.yml, Apple-only code guarded, OpenCombine and swift-crypto on Android (ADR 0076).
- Fixed on Android: currency fraction digits (Foundation reported 2 for every currency).

**Verified locally:** APK launches on an emulator; CoreDomain 128/128 on Android; fastlane build, lint, test_all green; iOS Release binary the same size as before. No CI on skip.

**Follow-ups:** CoreUtilities tests and CurrencyFormatter on Android (KEEP-139); Release APK size and library stripping (KEEP-113).
<!-- SECTION:FINAL_SUMMARY:END -->
