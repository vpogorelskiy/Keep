---
id: KEEP-130
title: Automerge Rust core on Android for the sync-document core
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:26:00Z'
updated_date: '2026-12-21T10:43:00Z'
labels:
  - android
  - skip
  - skip-branch
  - sync
milestone: m-8
dependencies:
  - KEEP-129
  - KEEP-127
references:
  - https://github.com/automerge/automerge-swift
  - https://github.com/automerge/automerge-java
  - docs/contracts/sync-document.md
  - >-
    backlog/drafts/draft-028 -
    Share-the-Automerge-sync-layer-upstream-to-automerge-swift-write-up-the-format-extract-later.md
type: spike
project: android
ordinal: 7000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 1 (replaces part of KEEP-113's AC #1 and #2). **Base branch:** `skip` (label `skip-branch`).

### Why
automerge-swift 0.7.2 ships its Rust core (UniFFI) only as an Apple xcframework (binaryTarget). Linux and wasi use a systemLibrary you build yourself, and Swift Package Index shows the Android build failing on every Swift version. Without Automerge on Android, Skip gives no shared sync document, which is its main benefit over Flutter.

### Approach (decide in the plan)
1. **Check upstream first:** see whether automerge-swift has gained Android support or has an open issue or PR for it. If not, open one and offer this work (ties in with DRAFT-028 step 1).
2. **Preferred:** cross-compile the UniFFI Rust core for `arm64-v8a` and `x86_64` (`cargo-ndk`), pinned to the core version automerge-swift 0.7.2 uses. Link it through the systemLibrary path in a fork or a local package. The repo already has a local build of `libuniffi_automerge.a` under `AutomergeStore/build/` (ignored by git).
3. **Fallback:** automerge-java (`org.automerge:automerge`, JNI) through a Kotlin bridge. This means rewriting the document code, so record the estimate rather than doing it.

### Scope
The document-core package from KEEP-127 builds and tests on Android. The script and the prebuilt libraries' location (built in CI or committed as binaries; decide in the plan) are documented in `android/README.md`.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 A reproducible script builds the Automerge core for the Android ABIs, pinned to the Rust core version used by the iOS app's automerge-swift
- [x] #2 The sync-document core package (KEEP-127) builds for Android with it
- [x] #3 Its tests, including the sync-document contract vectors, pass on an emulator with skip android test
- [x] #4 A .wg fixture written by iOS is read on Android, and a file changed on Android merges back on iOS (round-trip test)
- [x] #5 The notes record the approach chosen, fork or upstream status, the maintenance cost and the library size per ABI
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
## Approach
Unchanged upstream automerge-swift 0.7.2 (commit aa45d17) plus a one-line patch, with its Rust core cross-compiled for Android and linked through upstream's existing systemLibrary target `_CAutomergeUniffi` (module `automergeFFI`).

- `android/scripts/build-automerge.sh`: fetches automerge-swift at the pinned commit into a gitignored folder, fails if that commit differs from the automerge-swift revision in the iOS Package.resolved files, applies `android/patches/automerge-swift-android.patch` (adds `.android` to the `_CAutomergeUniffi` condition), then builds `libuniffi_automerge.a` for arm64-v8a and x86_64 with cargo-ndk, `--locked` against upstream's Cargo.lock (automerge 0.7.2, uniffi 0.28.2), a pinned Rust toolchain and the NDK r30 of the Swift Android SDK.
- AutomergeStore's `KEEP_ANDROID` block swaps the URL dependency for that local checkout and adds `-L<lib dir for the ABI>` and `linkedLibrary("uniffi_automerge")`. iOS resolution doesn't change (ADR 0076).
- Libraries are built locally and not committed; no CI on `skip` (ADR 0075). Revisit in KEEP-139.
- Machine setup (new tools): rustup (Homebrew), the pinned toolchain, targets aarch64-linux-android and x86_64-linux-android, cargo-ndk.

Rejected: a public fork on GitHub (publishes under the owner's account for a one-line change, and the spike may be a no-go); a vendored copy of automerge-swift in the repo (large, drifts); committed prebuilt libraries (large binaries in history); automerge-java (rewrites the document code).

Upstream (checked 2026-12-21): no Android issue or PR; #201 "Linux Support" is open (maintainer offered help); PR #230 (Linux) was closed unmerged; the GoodNotes fork already adds `.android` to the same condition. Opening an upstream issue offering the Android work needs the owner's OK: draft the text in the notes, post only then.

## Phases
1. Script, patch, toolchain pin; both ABIs build.
2. Package builds: Android blocks and `skip.yml` for AutomergeStore, AutomergeStoreApi, Analytics; `#if` guards (Combine/OpenCombine, SwiftUI in Analytics' trackScreen, UserDefaults alias); TestSupport's XCTest link limited to Apple. Add AutomergeStore to `android/Package.swift` so the APK build proves the link and gives the size. Run `fastlane test_all` for iOS.
3. AutomergeStoreTests pass on the arm64 emulator (`android/scripts/test.sh Services/AutomergeStore`).
4. Round trip (below).
5. Docs: `android/README.md`, `android/AGENTS.md`, ADR (next free number), sync-document contract if a platform difference shows up; notes with sizes, upstream status, maintenance cost.

Stop and report if the link through the systemLibrary path can't be made to work: then record the automerge-java estimate (approach 3) instead of building it.

## Round trip (AC 4)
The task says ".wg fixture"; the contract's extension is `.keep`, so the fixtures are `.keep`.
1. iOS test writes a space with AutomergeStoreImpl; the file is committed as a test fixture.
2. An Android test opens it, checks the entities, edits and adds some, and writes the result to a device path; a script pulls it with adb and it is committed as the second fixture.
3. An iOS test edits its own copy of the first fixture, merges the Android file and checks both sides' changes, a delete included.
If test resources don't reach the device, the fixtures are embedded as base64 in the test sources.

## Failure paths
- Script: missing rustup/cargo-ndk/NDK, no network, commit mismatch with Package.resolved, patch doesn't apply, cargo failure: non-zero exit with a message naming the fix. A stale checkout is reset to the pin and patched again.
- Android build without the libraries: the Android scripts check first and say to run build-automerge.sh.
- Runtime: no new behaviour or UI; a corrupt or newer file goes through the existing DocumentOpenError paths and tracking. A test failure that is Android-specific and not a build guard is reported before changing document code.

## Tests per AC
1. Clean run of build-automerge.sh (checkout and target folders removed) gives both libraries; a deliberately wrong pin fails.
2. `skip android build` of AutomergeStore for both ABIs and `android/scripts/build.sh` (APK).
3. `android/scripts/test.sh Services/AutomergeStore` on the emulator, SyncDocumentContractTests included (x86_64 is build-checked only: the emulator is arm64).
4. The three tests above (two on iOS, one on Android).
5. Notes: approach, upstream status, maintenance cost, per ABI the size of the .a and of its share in the APK.
iOS unchanged: `fastlane test_all` and `fastlane lint`.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-21, implementation (Claude):
- Linking: the plan's systemLibrary path (`-L` per ABI) doesn't work: lld refuses a wrong-ABI archive found on the search path ("is incompatible with elf_x86_64") instead of skipping it, and SwiftPM has no per-triple linker condition. Used SwiftPM's per-triple static-library artifact bundle instead (SE-0482, supported by the host SwiftPM 6.4.2): the patch adds a binary target `automergeFFIAndroid` (module `automergeFFI`) for `.android` next to the Apple XCFramework; build-automerge.sh fills the bundle. Still a 3-line patch on a pinned upstream checkout.
- ABIs: the app ships armeabi-v7a as well (Skip's Gradle template), so the core is built for arm64-v8a, armeabi-v7a and x86_64. Tests ran on the arm64 emulator; x86_64 and armv7 are build-checked (release APK links all three).
- Smoke test: upstream automerge-swift's own 285 tests pass on the arm64 emulator against the Android-built core.
- AutomergeStoreTests on the emulator: 118 tests, 0 failures, 2 skipped (the opt-in benchmark, the fixture recorder), SyncDocumentContractTests included.
- Android-only blockers fixed: Combine → OpenCombine (AutomergeStore, Analytics), Analytics' SwiftUI modifier Apple-only, TestSupport's `-framework XCTest` link Apple-only, `Bundle` spelled `Foundation.Bundle` in a test (skipstone exports an internal `Bundle`). Skip's `UserDefaults` on Android goes through SharedPreferences over JNI, which `skip android test` (no JVM) can't reach: the store now takes a `UserDefaultsStorageProtocol` (also for the DevTools slow-open switch), the tests pass an in-memory one via `AutomergeStoreImpl.makeForTesting`. In the app the JVM is there.
- Round trip (AC 4): fixtures are `.keep` (the task's ".wg" is the old extension). written-on-ios.keep recorded on the iOS simulator, edited-on-android.keep recorded on the emulator from it; CrossPlatformRoundTripTests pass on both (iOS merges the Android edits with concurrent local ones; Android's delete wins).
- Size (release APK, libKeep.so stripped with llvm-strip, before → after adding AutomergeStore with Analytics, automerge-swift and the Rust core): arm64-v8a 4.6 → 10.2 MB (+5.6), armeabi-v7a 4.1 → 8.4 MB (+4.3), x86_64 4.9 → 11.0 MB (+6.1); about +2.2 MB per ABI compressed. Static archives before linking: 33.7 / 27.7 / 33.4 MB. The Gradle release build doesn't strip at all today ("No Android NDK is installed at any of the standard locations"): the APK is 472 MB without and 515 MB with AutomergeStore. Not this task's scope; worth a follow-up (point Gradle at the SDK's NDK, ship arm64 only or split per ABI).
- iOS: test_package AutomergeStore, Analytics, Integration pass; lint clean.
- Missing core: android/scripts/* stop with "run android/scripts/build-automerge.sh" (checked).

AC 5 summary:
- Approach: upstream automerge-swift 0.7.2 (aa45d17), unforked, a 3-line patch (Android binary target) applied by android/scripts/build-automerge.sh to a git-ignored checkout; Rust core cross-compiled locally per ABI into a per-triple static-library bundle (SE-0482). Not committed, no CI build (ADR 0077). automerge-java fallback not needed.
- Fork/upstream status (2026-12-21): no fork. Upstream has no Android issue or PR; #201 "Linux Support" is open (the maintainer offered to help, 2024); PR #230 (Linux, 0.7.2) was closed unmerged; the GoodNotes fork adds `.android` to the systemLibrary condition (the path we couldn't link per ABI). Nothing posted upstream: that publishes under the owner's account, so it waits for their go (draft below).
- Maintenance cost: per machine, rustup + cargo-ndk + one ~45 s script run (~3 GB of Rust build cache in android/automerge). Per automerge-swift update: run the script again; if the patch stops applying, update 3 lines in android/patches/. Per format or document-code change: re-record the two round-trip fixtures (one iOS test run with TEST_RUNNER_RECORD_ROUNDTRIP_FIXTURES=1, then android/scripts/record-roundtrip-fixture.sh). Risks: SE-0482 bundles are new in SwiftPM; a Rust toolchain bump may be needed for a newer automerge core.
- Size per ABI: see the implementation note above (+5.6 MB arm64-v8a, +4.3 MB armeabi-v7a, +6.1 MB x86_64 stripped; ~+2.2 MB compressed).

Draft upstream issue (automerge/automerge-swift, not posted):
Title: Android support: build the UniFFI core per ABI and ship it as a static-library artifact bundle
Body: We use automerge-swift in an app that also builds for Android through Skip (Swift on Android, Swift Android SDK 6.4.2). The Rust core builds unchanged with cargo-ndk for aarch64/armv7/x86_64-linux-android. On the Swift side, the `_CAutomergeUniffi` systemLibrary path can't pick a library per ABI (lld stops at a wrong-ABI archive on the search path, and SwiftPM has no per-triple linker condition), so we add a `binaryTarget` pointing at a static-library artifact bundle (SE-0482) with one variant per Android triple, used by `AutomergeUniffi` when `.android`. With that, the package's 285 tests pass on an arm64 emulator. Would you take a PR adding the target plus a script (or CI job) that builds the bundle, alongside the XCFramework release asset? Related: #201.

Correction to the maintenance cost above: android/automerge takes about 0.8 GB (measured), 0.7 GB of it the Rust build cache in rust/target; not ~3 GB.
<!-- SECTION:NOTES:END -->
