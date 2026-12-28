# Keep for Android

The Android app, built with [Skip Fuse](https://skip.dev/docs/modes/) on the shared Swift packages in
`ios/Packages`. So far one screen: the iOS Transactions list on in-memory demo data (`Sources/Keep/Demo/`), with a
toolbar button that swaps in 10,000 rows.

## Setup (Apple Silicon Mac)

```bash
brew tap skiptools/skip && brew trust skiptools/skip
brew install --cask skiptools/skip/skip android-studio
skip android sdk install --version 6.4.2      # match Xcode's `swift --version`
yes | ANDROID_HOME=/opt/homebrew/share/android-commandlinetools sdkmanager --licenses
skip android emulator create                  # also installs adb and the emulator
/opt/homebrew/share/android-commandlinetools/emulator/emulator -avd emulator-34-medium_phone
export PATH="/opt/homebrew/share/android-commandlinetools/platform-tools:$PATH"
skip checkup --native

# Automerge's Rust core for Android (AutomergeStore links it; ADR 0077)
brew install rustup
cargo install --locked cargo-ndk@4.1.2        # cargo comes with rustup: /opt/homebrew/opt/rustup/bin
```

The scripts build Automerge's core on first use, about a minute, into `~/Library/Caches/Keep-automerge/<key>/`.
Every worktree uses that one build (about 100 MB per key, plus a 54 MB mirror of automerge-swift). The key is the
automerge-swift revision the iOS app resolves plus a hash of `build-automerge.sh`, the patch and the NDK, so an
automerge-swift update or a change to the build makes a new key, built once again. A finished key is read-only;
two builds started together build it once. `KEEP_AUTOMERGE_CACHE` moves the cache, `KEEP_AUTOMERGE_PATH` points the
scripts at another build (`--local`).

`SQLiteStore` compiles GRDB with a bundled SQLite (ADR 0078). The scripts prepare both on first use (a few seconds;
needs network) in `~/Library/Caches/Keep-grdb/<key>/`, shared by every worktree. A new key is made when the GRDB
revision the iOS app resolves, `prepare-grdb.sh` or the patch changes; delete the folder to reclaim old keys.
`KEEP_GRDB_CACHE` moves the cache, `KEEP_GRDB_PATH` points the scripts at another copy. The SQLite version and its
hash are pinned at the top of `prepare-grdb.sh`.

Versions this was set up with (2026-12-20): Skip 1.9.27, Swift 6.4.2 (Xcode 27.2), Swift Android SDK 6.4.2,
NDK r30, swiftly 1.2.0, Gradle 9.9.4, OpenJDK 27, Android Studio 2026.2.3, emulator API 34 (arm64-v8a).
Automerge core (2026-12-21): rustup 1.29.4, Rust 1.91.1 (pinned in the script), cargo-ndk 4.1.2, automerge-swift 0.7.2.

## Commands (from the repo root, with an emulator or device connected)

| Task | Command |
|---|---|
| Build the debug APK (`.build/Android/app/outputs/apk/`) | `android/scripts/build.sh` |
| Build the release APK | `android/scripts/build.sh assembleRelease` |
| Install and start the app | `android/scripts/run.sh` |
| Shared packages' tests on the device | `android/scripts/test.sh [Core/CoreDomain …]` |
| Build every shared package through `SharedPackages/` (a package alone can fail with "no such module 'SwiftUI'") | `android/scripts/build-packages.sh [aarch64 armv7 x86_64]` |
| Build Automerge's Rust core into the cache now (the scripts do it when it's missing); print its path | `android/scripts/build-automerge.sh` (`--key` prints the key only) |
| Prepare GRDB with its bundled SQLite now (the scripts do it when it's missing); print its path | `android/scripts/prepare-grdb.sh` (`--key` prints the key only) |
| Delete cached Automerge cores no worktree uses | `android/scripts/build-automerge.sh --prune` |
| Work on the patch or run upstream's tests: a writable checkout in `android/automerge/` | `android/scripts/build-automerge.sh --local`, then `KEEP_AUTOMERGE_PATH=<printed path> android/scripts/<script>` |
| Add an icon: a line in the script's table, then run it (ADR 0079; needs network) | `python3 -I android/scripts/material_symbols.py` |
| Record the Android round-trip fixture of AutomergeStore | `android/scripts/record-roundtrip-fixture.sh` |

The scripts set `KEEP_ANDROID=1`, which turns on the Android part of the shared packages (ADR 0076), and put
back the `Package.resolved` files an Android build rewrites. They also merge the git-ignored catalogue icons
(`scripts/merge_icons.py`).

## Shared packages on Android

Every Core and `*Api` package, StorageApi, SQLiteStore, AutomergeStore, AppLock's `AppLockApi` and the list part of
Transactions build for Android; `SharedPackages/Package.swift` is the list, and `fastlane lint` keeps it complete.

| iOS-only package | Why |
|---|---|
| AppleFileStorage | The iCloud and file-provider layer; Android gets a storage provider of its own (ADR 0073) |
| AppleSystemUI | UIKit's side of `PlatformPresenters` (ADR 0082) |
| AppLock, except `AppLockApi` | Face ID and Touch ID through LocalAuthentication, a cover on a `UIWindow` |
| WalletPayments | Records Apple Pay payments |
| Monetization, AppReview | StoreKit |
| Integration, AppUI | The iOS app's wiring and shell |
| DevTools, PreviewMocks | Developer screens and preview data of the iOS app |
| The other feature implementations | They follow with their screens (milestone m-8) |

**CI** (`.github/workflows/android.yml`, ADR 0083) runs on PRs into `skip` and pushes to it, on Linux, in 10 to 14 minutes (up to 19 without caches),
free for a public repository. One job builds arm64-v8a and armeabi-v7a; the other builds x86_64 and runs the tests of
CoreDomain, CoreUtilities, SQLiteStore and AutomergeStore on an API 34 emulator. `scripts/ci-setup.sh` installs the tools;
its versions are the ones under Setup, change them together. A Skip update also changes both `Package.resolved` files
(here and in `SharedPackages/`). armeabi-v7a is only compiled: no test runs on it.

Tests of those four packages that don't run on Android:

| Tests | Why |
|---|---|
| `HashingTests`: the comparison with CryptoKit | No CryptoKit |
| `AmountTests.test_fractionDigits_matchFoundationForEveryCurrency` | Android's Foundation reports 2 digits for every currency |
| `CurrencyFormatterTests.testPatternFallbackMatchesFoundationsCompactCurrency` | The iOS 17 fallback never runs there |
| `NotificationCenterEventsTests`: the two on removing observers | `removeObserver` can't be overridden there |
| `LocalStoreRebuildBenchmarkTests`, `DocumentCostBenchmarkTests`, `CrossPlatformRoundTripTests.testRecordFixture` | Opt-in on every platform: benchmarks and the fixture recorder |

## Release builds

`scripts/build.sh assembleRelease` (APK, for the emulator) and `bundleRelease` (App Bundle, for Play). Both need an NDK:
`scripts/env.sh` points `ANDROID_NDK_HOME` at the one inside the Swift Android SDK (set the variable to use another),
and `Android/app/build.gradle.kts` hands it to the Android Gradle plugin as `ndkPath` and `ndkVersion`, which doesn't
read the variable itself. Without an NDK, Swift's `swift build --swift-sdk ...-android28` fails with "No Android NDK is
installed at any of the standard locations"; with one the plugin can't find `llvm-strip` and ships every library
unstripped ("Unable to strip the following libraries").

- **Stripped, symbols outside the APK.** The release build strips every `.so`; their debug info goes to
  `.build/Android/app/outputs/native-debug-symbols/release/native-debug-symbols.zip` (one `.so.dbg` per library and ABI,
  matched by build id), and `bundleRelease` also puts it into the bundle (`BUNDLE-METADATA`), where Play Console reads it
  for symbolicated native crashes. Keep the zip of every build you ship. Without Play, symbolicate a tombstone from
  `adb logcat -d` with the NDK's `ndk-stack -sym <unzipped zip>/arm64-v8a -dump <log>`: a Swift `fatalError` shows its
  message and the source file and line.
- **Size (arm64-v8a, KEEP-191).** Native libraries per ABI: about 345 MB before, 82 MB after (`lib_FoundationICU.so` is
  40 MB of that: its data isn't debug info). The release APK went from 515 MB (three ABIs) to 181 MB (two).
- **ABIs.** Release ships `arm64-v8a` and `armeabi-v7a`; `x86_64` is for emulators, which run the debug build (an Intel
  Mac's emulator too). Google Play gets an App Bundle (`bundleRelease`) and delivers one ABI per phone: about 32 MB of
  native libraries compressed per ABI against 181 MB in the APK. The APK stays for emulator checks. Skip's Swift build
  still compiles all three ABIs; the filter only drops `x86_64` from the package.

## Release to Google Play

Decisions and rejected alternatives: ADR `ios/doc/decisions/0084`. Run the lanes from `android/`, after `bundle install` and
`brew install bundletool`:

| Task | Command |
|---|---|
| Build the signed App Bundle and check it; uploads nothing | `bundle exec fastlane build` |
| The shared packages' tests on the running emulator or device | `bundle exec fastlane test` |
| Reserve a version code, build, check, upload to internal testing, tag `android/<version>+<code>` | `bundle exec fastlane beta` (`status:draft` while the app is a draft in Play) |
| Tests of the lanes' helpers and the bundle check | `ruby fastlane/test/android_release_test.rb`, `python3 -m unittest discover -s scripts/tests` |

With several emulators connected, name one for `test`: `ANDROID_SERIAL=emulator-5554 bundle exec fastlane test`.
`beta` needs a clean worktree. The version is `MARKETING_VERSION` in `Skip.env`. The bundle is
`.build/Android/app/outputs/bundle/release/app-release.aab`.

**Secrets**, none of them in the repo. Back up all three:

| What | Where |
|---|---|
| Upload key | `~/.config/keep/android/upload-key.p12`, made once by `scripts/create-upload-key.sh` |
| Its password | Login Keychain, item `keep-android-upload-key` |
| Play service account key | `~/.config/keep/android/play-service-account.json` |

A lost upload key is replaced through Play Console (App integrity → request an upload key reset); the app key stays
with Google.

**Size budget.** `scripts/check_bundle.py` compares each ABI with `size-budget.json` (MB = 1,000,000 bytes). Install size is
what the phone unpacks from the bundle; download size is bundletool's compressed estimate.

### Play Console setup (once, by hand)

1. Finish the developer account: identity, and the check with a physical Android phone (Android 10 or later, not rooted).
2. Create the app: name Keep, type app, free. Keep Play App Signing on, with a key generated by Google.
3. In Google Cloud, enable the Google Play Android Developer API for the service account's project. In Play Console →
   Users and permissions, invite the service account's email with access to this app and permission to release to
   testing tracks.
4. Testing → Internal testing: create an email list with the testers.
5. Run `bundle exec fastlane build` and upload the bundle by hand to a new internal testing release: the API can't do the
   first one. This fixes the application id for good.
6. Open the opt-in link on a phone and install the app from Play.
7. From then on use `bundle exec fastlane beta`. If Play answers that only draft releases are allowed on a draft app, run it
   with `status:draft` and roll the release out in the console.

Before the app leaves internal testing it also needs the Data safety form (KEEP-148) and the store listing.

## Layout

| Path | Contents |
|---|---|
| `Package.swift`, `Sources/Keep/` | The app module (SwiftUI) |
| `SharedPackages/` | The umbrella package over every shared package with an Android part; no product uses it |
| `Sources/Keep/Resources/Module.xcassets` | Material Symbols standing in for the two icon names that aren't glyphs (ADR 0079) |
| `Android/` | The Gradle project, as Skip generates it |
| `Skip.env` | App name, application id and version |
| `fastlane/`, `size-budget.json` | The release lanes and the size limits they enforce |
| `patches/` | The patches on automerge-swift (its Android binary target) and GRDB (SQLite compiled from source) |
| `automerge/` | Only with `build-automerge.sh --local`: a writable automerge-swift checkout with its Android libraries (not in git) |

The generator also writes `Darwin/`, an iOS app for the same code. The Android build doesn't use it, so it
isn't here: the iOS app is `ios/`.

## Known limits

- In a skipstone module `UserDefaults` is Skip's SharedPreferences bridge, which needs the JVM. `skip android test`
  starts none, so code under test takes a `UserDefaultsStorageProtocol`; the app is fine.
- A skipstone module also exports an internal `Bundle`: in its tests write `Foundation.Bundle.module`.

- Building release over a debug build can fail with "The file “GRDB.swift” (or “automerge-swift”) couldn’t be saved
  in the folder “Packages”": Skip copies those path packages and doesn't replace the copy. Move `android/.build`
  away and build again.
- `UserDefaults` in a skipstone module is an internal alias backed by SharedPreferences: a public API has to
  say `Foundation.UserDefaults`.
- `NumberFormatter` outside Apple platforms reports 2 fraction digits for every currency, and shows HUF with 2 where
  iOS shows none. Take the digits from `Amount.fractionDigits`, as `CurrencyFormatter` does on Android. Its
  `number(from:)` also ignores `generatesDecimalNumbers` and returns a plain `NSNumber`.
- On Android's XCTest a plain `setUp()` or `tearDown()` isn't on the main actor, even in a `@MainActor` test class:
  override the `async` form.
- Incremental builds don't always pick up a new folder of resources in the app module (a new symbol set stays out
  of the APK). Remove `.build/plugins/outputs/android/Keep` and build again.
- Skip copies the read-only Automerge package into its build folder; `env.sh` makes the copies writable so the next
  build can replace them.
- The Android build also compiles the app and packages for iOS (arm64), so Apple-side tools such as `actool` check
  the same sources and resources.
