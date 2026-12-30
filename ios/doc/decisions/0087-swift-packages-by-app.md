# 0087. A Swift package's folder says which app ships it (2026-12-30)

Status: Accepted (KEEP-203). Part of the Android plan (ADR 0080, milestone m-8). Amends ADR 0083 (the umbrella) and 0084
(where `LocalFileStorage` is). Settles the package location ADR 0080 left to KEEP-141.

**Decision:**
- **`shared/Packages`** holds what both apps ship: Core, every `*Api` package, StorageApi, SQLiteStore, AutomergeStore,
  AppReview, the features the Android app shows, and TestSupport and PreviewMocks, which they need.
- **`ios/Packages`** holds what only iOS ships: AppUI, Integration, AppleFileStorage, AppleSystemUI, AppLock,
  Monetization, DevTools, and the features not ported yet.
- **`android/Package.swift`** is one manifest for what only Android ships: the app (`Sources/Keep`), the storage modules
  `LocalFileStorage` and `DocumentFileStorage`, and `SharedPackages`, the umbrella that proves the shared packages build
  (ADR 0083). It has one test target, `android/Tests/AndroidTests`, with a folder per module.
- **Dependencies:** `shared/` depends on neither `ios/` nor `android/`, and those two never on each other.
- **Everything in `shared/` builds for Android,** except the Support packages, which never ship. A feature moves there, in
  a move-only commit, when its Android screen is ported.
- `check_module_graph.py` (`fastlane lint`) checks both rules, in manifests and imports. Where a package is replaces the
  script's list of shared services. The Android storage modules follow the same rules as the other storage packages.
- **AppLock is split:** `AppLockApi` is a package in `shared/`; Face ID and the window cover stay in iOS.

**Why:** shared packages were in `ios/Packages`, next to two that iOS never shipped, and `android/` had Swift in two
packages. Nothing but a name list in a script said what a change could break. With the folder saying it, a review, the path
filter of the Android CI and the module check all read it from the path.

**Rejected alternatives:**
- *Keep everything in `ios/Packages`* (ADR 0080's interim answer): Android-only code in the iOS folder, and lists to maintain.
- *One top-level `Packages/` with a marker per package:* the platform is again something to look up.
- *`ios/Packages/Shared`:* an Android change would still be a change under `ios/`.
- *A package per Android module, in `android/Packages`:* two or three manifests more for code only one app uses, and
  `android/.gitignore` ignores folders named `Packages`.
- *The umbrella as a package of its own* (ADR 0083): a second `Package.resolved` that nothing kept equal to the app's.
- *A test target per Android module:* SwiftPM builds a runner for each, and `skip android test` runs one of them and reports
  success: 9 of 88 tests ran. Lint fails on a second test target. The rule that the storage modules' tests don't import
  Automerge (ADR 0073) is checked per folder.
- *Moving the unported features to `shared/` now:* the rule that everything there builds for Android would need exceptions.

**Consequence:**
- **The storage modules' tests, and `SharedDocumentStoreTests` from Integration, run only on Android** (`android/scripts/test.sh
  android`, CI). Before, `fastlane test_all` ran them on iOS too.
- The umbrella build also compiles the app module, so CI now notices when a shared change breaks the Android app's Swift code.
  The APK still isn't built there (ADR 0084).
- Links between packages of the two folders are long (`../../../../shared/Packages/Core/CoreUI`). The `Packages/<Group>/<Name>`
  levels stayed, so links inside `shared/` didn't change.
- The nightly's path filter, SwiftLint, the test selection and the other scripts look in both folders. Xcode Cloud's files
  filter is set by hand and needs `shared/Packages` before KEEP-141 (ADR 0054).
- About and Settings can't move until Monetization (StoreKit) has an Api package (KEEP-146).
- The Android app itself isn't linted by SwiftLint yet; its storage modules are.
