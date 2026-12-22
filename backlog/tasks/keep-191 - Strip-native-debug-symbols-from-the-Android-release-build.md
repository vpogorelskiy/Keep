---
id: KEEP-191
title: Strip native debug symbols from the Android release build
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-21T13:16:00Z'
updated_date: '2026-12-22T05:51:00Z'
labels:
  - android
  - skip
  - skip-branch
  - tech
milestone: m-8
dependencies: []
references:
  - android/Android/app/build.gradle.kts
  - android/scripts/build.sh
  - ios/doc/decisions/0077-automerge-core-on-android.md
  - https://developer.android.com/build/include-native-symbols
  - https://github.com/vpogorelskiy/Keep/pull/10
type: chore
project: android
ordinal: 135000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
The release APK of the Skip Fuse shell is far bigger than it should be: 472 MB before KEEP-130, 515 MB with AutomergeStore. Its native libraries ship with full debug info. Stripping libKeep.so by hand shrinks it to about 10 MB (arm64), 8.4 MB (armv7) and 11 MB (x86_64). The Swift runtime and Foundation libraries in the APK are unstripped too.

Two causes, neither checked in depth yet:
- android/Android/app/build.gradle.kts (Skip's template, added in KEEP-129) sets packaging.jniLibs.keepDebugSymbols.add("**/*.so"), so the Android Gradle plugin never strips any .so. Find out why Skip keeps them (stack traces, reflection, something else) before removing it.
- android/scripts/build.sh assembleRelease prints "error: No Android NDK is installed at any of the standard locations" after BUILD SUCCESSFUL. The only NDK on the machine is the r30 inside the Swift Android SDK, which Gradle doesn't look at. Find which step prints it and whether stripping needs an NDK that Gradle can see (ndkVersion / ndkPath, or one installed through sdkmanager).

Stripping must keep native crash reports readable, so the symbols are kept outside the APK (AGP's native debug symbols file for Play Console).

Also decide how ABIs are shipped: today one APK carries arm64-v8a, armeabi-v7a and x86_64. An Android App Bundle lets Play deliver one ABI per phone, and x86_64 is mostly for emulators.

Measurements and background: KEEP-130 notes (AC 5) and ADR ios/doc/decisions/0077. Nothing ships to Play yet, so this blocks no other task.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 The release build strips debug info from every native library in the APK, or the task notes say which library keeps its symbols and why
- [x] #2 Where the 'No Android NDK is installed at any of the standard locations' message comes from is known, and it's gone from the release build or the notes explain why it's harmless
- [x] #3 The release build writes the native debug symbols to a file outside the APK, and android/README.md says where it goes and what it's for
- [x] #4 The stripped release APK installs and starts on the emulator, and a Swift crash or fatalError still gives a readable stack trace (with the symbols file if needed)
- [x] #5 APK size per ABI before and after is in the task notes
- [x] #6 The ABI delivery decision (APK or App Bundle, x86_64 in release or not) is recorded in android/README.md, or in an ADR if it's an architectural choice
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
**Phase 1 - Investigate (no code).**
- Build the current release APK (`android/scripts/build.sh assembleRelease`), record the size per ABI (AC 5 "before"): APK size and `unzip -l` of lib/<abi>.
- Find where "No Android NDK is installed at any of the standard locations" comes from: run Gradle with `--info`/`--stacktrace`, grep the Skip plugin and AGP for the string; check whether AGP's `stripReleaseDebugSymbols` / `extractReleaseNativeDebugMetadata` tasks run and which tool they need (AGP needs an NDK `llvm-strip`; without one it keeps the libs as they are and prints a warning).
- Find why Skip's template has `keepDebugSymbols.add("**/*.so")` (skip.dev docs, skip-build-plugin sources, git blame of the template). Check whether Skip's Fuse runtime needs symbols (stack traces, reflection) or it only avoids the missing-NDK strip failure.

**Phase 2 - Strip.**
- Make an NDK visible to Gradle. Options, in order of preference: (a) `ndkPath` pointing at the r30 NDK inside the Swift Android SDK, set in `android/scripts/env.sh` / Gradle property, no extra download; (b) `sdkmanager "ndk;<version>"` and `ndkVersion` in build.gradle.kts. Pick by what works with the Swift-built libs; the choice is recorded in the notes.
- Remove `keepDebugSymbols.add("**/*.so")` (or narrow it to libraries that really need it, with the reason in a comment) so AGP strips every .so.
- Set `ndk { debugSymbolLevel = "FULL" }` in the release build type so AGP writes `native-debug-symbols.zip` (next to the AAB for `bundleRelease`; for `assembleRelease` the symbols come from `extractReleaseNativeDebugMetadata` under `build/outputs/native-debug-symbols/`). Verify that task runs for assembleRelease; if not, add a small Gradle task or script step that copies the unstripped libs into a zip outside the APK.
- Check the Swift runtime / Foundation libs in the APK are stripped too (`llvm-readelf -S`/`file`), and record any library that stays unstripped with the reason (AC 1).

**Phase 3 - ABI delivery.**
- Measure per-ABI sizes and the App Bundle path (`bundleRelease`, per-ABI split size from `bundletool` if available).
- Proposed decision (to confirm with you below): ship an App Bundle to Play (one ABI per phone), keep `arm64-v8a` + `armeabi-v7a`, drop `x86_64` from release (emulators run the debug build; release stays `abiFilters` arm64 + armv7 only if the Swift SDK builds both). Local `assembleRelease` keeps working for emulator checks. Recorded in android/README.md; an ADR only if you consider it architectural.

**Phase 4 - Verify and document.**
- Install the stripped release APK on the emulator and start it. Trigger a native crash (temporary `fatalError` in a throwaway build, not committed) and symbolicate the tombstone/logcat stack with `ndk-stack` and the symbols zip; confirm the frames are readable.
- Update android/README.md: where the symbols zip goes, what it is for (Play Console upload, `ndk-stack`), the size table, the ABI decision, and remove the "release isn't stripped" known-limit line. Update the KEEP-130 size mentions only if they're now wrong.
- Notes: before/after size per ABI, NDK message origin, keepDebugSymbols reason.

**Failure paths:** n/a for app code (build configuration only). Build-side failures: a missing NDK must fail loudly in `env.sh`/Gradle with a message naming the fix, not silently ship an unstripped APK; if the symbols zip isn't produced the release build fails (or the script step exits non-zero) instead of quietly skipping it.

**Tests per AC:**
- AC1: `llvm-readelf -S`/`file` on every .so in the built APK shows no `.debug_*` sections / "stripped"; exceptions listed in notes.
- AC2: command output of `assembleRelease` has no NDK error (or the notes explain the remaining message and its origin).
- AC3: `native-debug-symbols.zip` exists after the release build outside the APK; README section reviewed.
- AC4: manual check on the emulator: install, launch, forced crash symbolicated with `ndk-stack` + symbols zip.
- AC5: size table in the notes (before from Phase 1, after from Phase 2/3).
- AC6: README section "ABI delivery" with the decision.
- No Swift/iOS code changes expected, so iOS unit tests, lint and cloud_tests don't apply; the iOS app build is unaffected. Tasks are tested locally (PR into `skip` has no CI).
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Baseline (2026-12-22, release, clean android/.build): app-release.apk 514,688,660 bytes. Native libs per ABI (uncompressed, stored in the APK): arm64-v8a 345.0 MB, armeabi-v7a 313.3 MB, x86_64 338.3 MB; libKeep.so 38.6 / 35.3 / 38.2 MB, lib_FoundationICU.so 45.8 / 42.6 / 45.0 MB; libKeep.so is 'with debug_info, not stripped'.
NDK message: it comes from the Swift toolchain's `swift build --swift-sdk aarch64-unknown-linux-android28` that Skip's `skip android build` (Gradle task buildAndroidSwiftPackageRelease, generated by skipstone) runs. Without ANDROID_NDK_HOME the build does not print it after success: it fails (swift retries 5 times, then BUILD FAILED). With ANDROID_NDK_HOME pointing at the r30 NDK inside the Swift Android SDK (~/Library/org.swift.swiftpm/swift-sdks/swift-*_android.artifactbundle/swift-android/android-ndk-r30) the message is gone and assembleRelease passes.

Result (2026-12-22): ndkPath + ndkVersion in build.gradle.kts (from ANDROID_NDK_HOME, exported by android/scripts/env.sh), keepDebugSymbols removed, ndk { debugSymbolLevel = FULL; abiFilters arm64-v8a + armeabi-v7a } in release.
Why the template keeps symbols: not found in Skip's docs or plugin; the real effect is that AGP prints 'Unable to strip ... packaging them as they are' when it can't see an NDK (AGP ignores ANDROID_NDK_HOME: CXX1100 / 'Not considering ANDROID_NDK_HOME'), and ndkVersion must equal the NDK's Pkg.Revision. With the r30 NDK visible, all 91 .so (3 ABIs) are stripped (file: no 'not stripped'). Nothing broke: app starts and runs.
Sizes: app-release.apk 514,688,660 B (3 ABIs, unstripped) -> 269,482,204 B (3 ABIs, stripped) -> 181,053,549 B (arm64-v8a + armeabi-v7a). Native libs per ABI raw, before -> after: arm64-v8a 345.0 -> 82.0 MB, armeabi-v7a 313.3 -> 75.4 MB, x86_64 338.3 -> 84.2 MB. libKeep.so arm64 38.6 -> 10.7 MB. lib_FoundationICU.so stays 40 MB (data, not debug info; follow-up candidate). bundleRelease: app-release.aab 173.9 MB incl. 72.8 MB compressed debug-symbols metadata; native libs about 32 MB compressed per ABI. native-debug-symbols.zip 65 MB.
Crash check: stripped release APK installed and started on the API 34 arm64 emulator (screenshot shows the shell). With a temporary fatalError in ContentView (not committed), logcat showed Abort message 'Keep/ContentView.swift:24: Fatal error: KEEP-191 crash probe' and ndk-stack with the symbols zip resolved the libKeep.so frames to ContentView.swift:24:5 and :13:21; .so.dbg build ids match the stripped libs.
Known quirk: native-debug-symbols.zip still lists x86_64 (AGP builds it from the unfiltered libs); harmless.
ABI decision as approved: App Bundle to Play, release arm64-v8a + armeabi-v7a, x86_64 debug only; recorded in android/README.md (not an ADR).
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
The Android release build now strips every native library and writes the symbols to native-debug-symbols.zip outside the APK (and into the App Bundle for Play). Causes: AGP can't strip without an NDK it can see (it ignores ANDROID_NDK_HOME), and Skip's Swift step needs one too. android/scripts/env.sh now exports the Swift Android SDK's NDK, build.gradle.kts passes it as ndkPath/ndkVersion, drops keepDebugSymbols, sets debugSymbolLevel FULL and limits release to arm64-v8a + armeabi-v7a. APK: 515 MB -> 181 MB; per-ABI native libs 345 -> 82 MB (arm64). Verified on the emulator: the stripped APK starts, and a forced Swift fatalError is symbolicated to the source line with ndk-stack and the symbols zip. android/README.md has a Release builds section (NDK, symbols, sizes, ABI decision). Follow-ups: lib_FoundationICU.so is 40 MB of data per ABI (candidate for a smaller ICU data file); a Play upload flow once the app ships.
<!-- SECTION:FINAL_SUMMARY:END -->
