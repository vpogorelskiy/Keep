---
id: KEEP-131
title: GRDB with a bundled SQLite (FTS5) on Android for SQLiteStore
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:26:00Z'
updated_date: '2026-12-21T15:16:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-129
references:
  - >-
    https://forums.swift.org/t/grdb-v7-10-0-android-linux-windows-and-sqlcipher-swiftpm/84754
  - ios/doc/decisions/0039-local-store-sqlite-grdb.md
  - ios/Packages/Services/SQLiteStore/
  - https://skip.dev/docs/modules/skip-sql/
  - https://github.com/vpogorelskiy/Keep/pull/8
type: spike
project: android
ordinal: 8000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 1 (replaces part of KEEP-113's AC #1 and #2). **Base branch:** `skip` (label `skip-branch`).

### Why
GRDB 7.10 announced Android support, but Swift Package Index shows 7.12 failing on Android. Its `GRDBSQLite` systemLibrary needs `sqlite3.h` and libsqlite3, which the NDK doesn't ship. The local store (ADR 0039, about 4.4k source lines and 6.4k test lines) also needs FTS5 with the trigram tokenizer for search.

### Scope
1. Find the supported way to build GRDB on Android: the 7.10 announcement, a custom SQLite build through SwiftPM, or GRDB's SQLCipher setup. Bundle SQLite with FTS5 enabled.
2. Build SQLiteStore for Android and run its tests on the emulator.
3. **If GRDB can't be made to work,** stop and estimate the fallback, a SkipSQL rewrite of SQLiteStore, in the notes. Don't do the rewrite here.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 SQLiteStore builds for Android, linking a bundled SQLite with FTS5 and the trigram tokenizer
- [x] #2 SQLiteStore's tests pass on an emulator with skip android test, including the full-text search tests
- [x] #3 The notes record the GRDB version, how SQLite is bundled, the library size and, if GRDB failed, the SkipSQL fallback estimate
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
## Finding
GRDB 7.12.0 takes SQLite from a `GRDBSQLite` systemLibrary (`#include <sqlite3.h>`, link sqlite3). Neither the NDK nor the Swift Android SDK has that header or library, and there is no SwiftPM option to replace them (package traits wait for Xcode). GRDB's Swift code already defines SQLITE_ENABLE_FTS5 and, outside Linux, uses the snapshot API.

## Approach
Same pattern as Automerge (ADR 0076/0077): the iOS app's GRDB revision, patched for Android only, in a machine-wide cache.
- The patch changes only GRDB's Package.swift: `GRDBSQLite` becomes a C target that compiles the official SQLite amalgamation, with the same module name, so no GRDB Swift file changes.
- SQLite: the latest amalgamation from sqlite.org (3.55.0 today), version and SHA3-256 pinned in the script; SQLITE_ENABLE_FTS5 and SQLITE_ENABLE_SNAPSHOT. The trigram tokenizer is part of FTS5.
- iOS keeps the URL dependency and the system SQLite.

## Phases
1. `android/scripts/prepare-grdb.sh` and `android/patches/grdb-android.patch`: fetch the pinned revision, patch, download and verify SQLite, store under ~/Library/Caches/Keep-grdb/<key>/GRDB.swift (key: revision + script + patch). `env.sh` exports KEEP_GRDB_PATH.
2. SQLiteStore: gated Android block in Package.swift and `Skip/skip.yml`; GRDB from KEEP_GRDB_PATH; OpenCombine where Combine is missing; swift-crypto for CryptoKit. Build for Android.
3. Tests on the emulator (`android/scripts/test.sh Services/SQLiteStore`): make the test target compile (Combine, UserDefaults, resource bundle path) and fix real platform differences. Add tests that the linked SQLite is the bundled version and that FTS5 trigram works.
4. Check inside the app process and measure size: temporarily (not committed) add SQLiteStore to the app, log sqlite3_libversion(), build the release APK for all three ABIs. If Android's system SQLite wins the symbol lookup, hide or bind the bundled symbols locally and check again.
5. Docs: ADR 0078 (with the rejected alternatives), android/README.md, android/AGENTS.md, SQLiteStore README. Notes: GRDB version, how SQLite is bundled, library size.

## Stop condition
If GRDB needs more than the manifest patch and small guards (changes across its Swift sources, or failures on Android that can't be fixed in our code), stop, report, and estimate the SkipSQL rewrite (about 4.4k source and 6.4k test lines) in the notes. No rewrite here.

## Rejected
- Prebuilt static SQLite with -I/-L flags: flags per ABI in two build systems; lld stops at a wrong-ABI archive (ADR 0077).
- A public GRDB fork: publishes a repository for a manifest change while the spike may end in a no-go.
- skiptools/swift-sqlcipher: brings an encryption layer we don't use and still needs a GRDB patch.
- swiftlang/swift-toolchain-sqlite: builds without FTS5 and still needs a GRDB patch.
- The amalgamation committed to the repo: about 9 MB per version in git history.

## Failure paths
Build time:
- Fetching GRDB or SQLite fails, or the hash differs: the script stops with a message and leaves no cache entry.
- The patch no longer applies after a GRDB update on iOS: the script stops; the patch is updated by hand.
- KEEP_GRDB_PATH is missing or incomplete: env.sh stops before the build.
Run time: no new behaviour or UI. LocalStore already deletes and recreates a file it can't open or migrate (ADR 0039). A SQLite without FTS5 would fail migration, which the phase 3 and 4 checks catch before release.

## Tests per AC
- AC1: Android build of SQLiteStore; a test asserting the bundled sqlite3_libversion() and a trigram table; the in-app version log; the APK build for all ABIs.
- AC2: `android/scripts/test.sh Services/SQLiteStore` passes on the emulator, including the search tests; report any skipped test with its reason.
- AC3: task notes and ADR 0078.
- iOS unchanged: `fastlane test_all` and lint in ios/ (android/AGENTS.md).
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
GRDB 7.12.0 (92a554cd, the iOS app's revision) with SQLite 3.55.0, compiled from the official amalgamation with FTS5 and snapshots by a manifest-only patch of GRDB (android/scripts/prepare-grdb.sh, ADR 0078). GRDB and SQLite compiled for Android without changes to GRDB's Swift, so no SkipSQL fallback is needed or estimated.

Porting SQLiteStore needed: OpenCombine stand-ins for GRDB's ValueObservation.publisher, combineLatest/AsyncPublisher and receive(on: DispatchQueue); swift-crypto for CryptoKit; in tests Foundation.UserDefaults and async setUp/tearDown in four @MainActor classes.

Results (2026-12-21): android/scripts/test.sh Services/SQLiteStore on API 34 arm64: 370 tests, 1 skipped (opt-in rebuild benchmark), 0 failures. Inside the app process (temporary, not committed): sqlite_version() 3.55.0, ENABLE_FTS5, LocalStore.inMemory() migrates. Release APK builds for arm64-v8a, armeabi-v7a, x86_64; only arm64-v8a was run. iOS: fastlane test_all and lint pass.

Size added to libKeep.so (stripped / gzip -9): arm64-v8a +4.91 MB / +2.06 MB, armeabi-v7a +4.63 / +2.04, x86_64 +5.07 / +2.09. SQLite alone is about 1.0 MB of it (arm64 code+data).

Found on the way: a release build over a debug build can fail because Skip copies path packages (GRDB.swift, automerge-swift) into its Packages folder and doesn't replace them. A build from an empty android/.build passes, twice in a row. Recorded in android/README.md known limits.

DoD #2: n/a, no screen changes.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
SQLiteStore builds and passes its tests on Android. GRDB 7.12.0 had no SQLite to link there, so the Android build uses a manifest-only patch of GRDB that compiles SQLite 3.55.0 (FTS5, trigram), prepared once per machine by android/scripts/prepare-grdb.sh (ADR 0078). iOS is unchanged. SQLiteStore got OpenCombine stand-ins for the Combine APIs Android lacks.

Verified: 370 tests on an API 34 arm64 emulator (1 opt-in benchmark skipped, 0 failures); the bundled SQLite is the one used inside the app process; release APK builds for three ABIs; fastlane test_all and lint pass. Size: +4.9 MB stripped on arm64-v8a.

Follow-ups: a release build over a debug build can fail on Skip's copies of local packages (android/README.md, known limits); x86_64 and armeabi-v7a weren't run. The app doesn't use SQLiteStore yet (KEEP-140).
<!-- SECTION:FINAL_SUMMARY:END -->
