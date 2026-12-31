# Keep for Android

The Android app, built with [Skip Fuse](https://skip.dev/docs/modes/) on the shared Swift packages in
`shared/`. So far: the tab bar, a space file with its SQLite copy, and the iOS screens of Home, Transactions with
search, Budget with the plan editor, and Overview, plus the Add and Edit Favorite forms, the Add Transaction form with
split, transfers and its account, category, tag and favorite pickers, voice input, Settings with everything it opens
(accounts, categories, currencies, tags, recurring rules with reminders (ADR 0091), CSV export and import, App lock, About; ADR 0088, 0090),
Shared access with the recovery screen, and usage statistics with the question on first launch (ADR 0093). The space file is in the app's storage or a document the user picked, for example in Google Drive
(ADR 0086).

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
| Tests on the device: shared packages by folder, `android` for the modules here | `android/scripts/test.sh [Core/CoreDomain … android]` |
| Build every shared package and the modules here in one graph (a package alone can fail with "no such module 'SwiftUI'") | `android/scripts/build-packages.sh [aarch64 armv7 x86_64]` |
| Build Automerge's Rust core into the cache now (the scripts do it when it's missing); print its path | `android/scripts/build-automerge.sh` (`--key` prints the key only) |
| Prepare GRDB with its bundled SQLite now (the scripts do it when it's missing); print its path | `android/scripts/prepare-grdb.sh` (`--key` prints the key only) |
| Delete cached Automerge cores no worktree uses | `android/scripts/build-automerge.sh --prune` |
| Work on the patch or run upstream's tests: a writable checkout in `android/automerge/` | `android/scripts/build-automerge.sh --local`, then `KEEP_AUTOMERGE_PATH=<printed path> android/scripts/<script>` |
| Add an icon: a line in the script's table, then run it (ADR 0079; needs network) | `python3 -I android/scripts/material_symbols.py` |
| Record the Android round-trip fixture of AutomergeStore | `android/scripts/record-roundtrip-fixture.sh` |
| End-to-end tests on an emulator (`e2e/README.md`, ADR 0092) | `android/scripts/e2e.sh [--apk <path>] [--repeat <n>] [flow…]` |
| Record the space files the end-to-end tests start from | `android/scripts/record-e2e-fixtures.sh` |

The scripts set `KEEP_ANDROID=1`, which turns on the Android part of the shared packages (ADR 0076), and put
back the `Package.resolved` files an Android build rewrites. They also merge the git-ignored catalogue icons
(`scripts/merge_icons.py`).

## Shared packages on Android

Every package in `shared/` builds for Android, except the Support ones (ADR 0087). Some build only a part or do
less: AppReview's prompt does nothing, Settings hides the rows listed below.
The target `SharedPackages` in `Package.swift` is the list, and `fastlane lint` keeps it complete.

| iOS-only package | Why |
|---|---|
| AppleFileStorage | The iCloud and file-provider layer; Android gets a storage provider of its own (ADR 0073) |
| AppleSystemUI | UIKit's side of `PlatformPresenters` (ADR 0082) |
| WalletPayments | Records Apple Pay payments |
| Monetization (its `MonetizationApi` is shared) | StoreKit |
| Integration, AppUI | The iOS app's wiring and shell |
| DevTools | Developer screens of the iOS app |
| Help | It moves to `shared/` with its screens (milestone m-8) |

Rows of Settings and About that Android hides, most until their task is done (services left out in `Composition/`, and
`SettingsViewModel` and `AppLinks`):

| Row | Why |
|---|---|
| Apple Pay | WalletPayments is iOS only |
| Support Keep | Nothing is sold on Android; tips are KEEP-153 |
| Developer section | DevTools is iOS only |
| Terms of use (About) | They are Apple's agreement for App Store apps; Keep has none of its own yet (`AppLinks.termsOfUse`) |

**CI** (`.github/workflows/android.yml`, ADR 0083) runs on PRs into `skip` and pushes to it, on Linux, in 10 to 14 minutes (up to 19 without caches),
free for a public repository. One job builds arm64-v8a and armeabi-v7a; the other builds x86_64 and runs the tests of
CoreDomain, CoreUtilities, AppLock, SQLiteStore, AutomergeStore, VoiceInput and the ones in `Tests/` on an API 34 emulator.
The APK isn't built there: Gradle's `skip plugin --prebuild` needs Xcode (ADR 0084). `scripts/ci-setup.sh` installs the tools
(`scripts/ci-setup-mac.sh` on the Mac runner that builds the end-to-end APK);
their versions are the ones under Setup, change all three together. A Skip update also changes `Package.resolved`. armeabi-v7a is only compiled: no test runs on it.

Tests of those packages that don't run on Android:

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

## Layout

| Path | Contents |
|---|---|
| `Package.swift` | One manifest for everything only Android ships |
| `Sources/Keep/` | The app module (SwiftUI) |
| `Sources/LocalFileStorage/`, `Sources/DocumentFileStorage/` | The storage providers: the space file on the device, or a document in another app's storage (ADR 0084, 0086) |
| `Sources/ReminderAlarms/` | The pending recurring reminders and the notification permission, without the Kotlin part (ADR 0091) |
| `Sources/UsageReporting/` | Usage statistics and crash reports: what the consent allows, without the Kotlin part (ADR 0093) |
| `Sources/SpeechInput/` | Voice input's recorder over Android's speech recognition, without the Kotlin part (ADR 0089) |
| `Tests/` | The tests of these modules |
| `e2e/` | The end-to-end flows, their fixtures and how to write them (ADR 0092) |
| `Sources/Keep/Composition/` | The composition root: Factory registrations, the deps of the features' views factories, and adapters for feature packages not built here yet (ADR 0084) |
| `Sources/Keep/SharedFile/` | The shared space's document: Android's Storage Access Framework, its pickers, the check for other devices' changes (ADR 0086) |
| `Sources/Keep/AppLock/`, `Sources/Keep/Skip/DeviceOwnerAnswer.kt`, `Android/app/src/main/kotlin/AppLockWindow.kt` | App lock: Android's prompt, the bridge to the shared `AppLockController`, the window over the activity (ADR 0090) |
| `Sources/Keep/Reminders/`, `Sources/Keep/Skip/ReminderAlarms.kt` | Recurring reminders: alarms, their receiver, the notification and its tap, the permission prompt (ADR 0091) |
| `Sources/Keep/UsageReporting/`, `Sources/Keep/Skip/FirebaseReporting.kt` | The calls into Firebase's Kotlin SDK (ADR 0093) |
| `Sources/Keep/VoiceInput/` | The Kotlin bridge to `SpeechRecognizer`, the microphone permission, the voice sheet and the + button that opens it (ADR 0089) |
| `Sources/Keep/Startup/` | The launch work, the document open with its repair, the logcat backend, the device locale |
| `Sources/Keep/Presentation/` | The tab bar; per tab its `NavigationStack` with what its screens open (AppUI's routers don't build here); the sheets of the transaction and favorite forms with their routes; the Settings flow over the tabs (ADR 0088) |
| `Android/app/src/main/res/xml/locales_config.xml` | The languages of the per-app language setting; add new ones here |
| `Sources/SharedPackages/` | The umbrella target over every shared package with an Android part; the app doesn't use it |
| `Sources/Keep/Resources/Module.xcassets` | Material Symbols standing in for the two icon names that aren't glyphs (ADR 0079) |
| `Android/` | The Gradle project, as Skip generates it |
| `Skip.env` | App name, application id and version |
| `patches/` | The patches on automerge-swift (its Android binary target) and GRDB (SQLite compiled from source) |
| `automerge/` | Only with `build-automerge.sh --local`: a writable automerge-swift checkout with its Android libraries (not in git) |

The generator also writes `Darwin/`, an iOS app for the same code. The Android build doesn't use it, so it
isn't here: the iOS app is `ios/`.

## Analytics (ADR 0093)

The config is private: `~/.config/keep/android/firebase/<Debug|Release>/google-services.json`, from the Firebase console, with
the apps `com.vpogorelskiy.keep.dev` and `com.vpogorelskiy.keep`. A debug build without it warns and sends nothing; a release
build fails. A fresh clone and CI need nothing.

To see what the debug app sends, on an emulator:

```bash
for tag in FA FA-SVC FirebaseCrashlytics FirebaseSessions TransportRuntime; do adb shell setprop log.tag.$tag VERBOSE; done
adb shell pm clear com.vpogorelskiy.keep.dev     # a first launch again
adb logcat -s FA FA-SVC FirebaseCrashlytics FirebaseSessions TransportRuntime General
adb shell run-as com.vpogorelskiy.keep.dev find . -iname '*firebase*' -o -iname 'PersistedInst*' -o -iname '*crashlytics*' -o -iname '*measurement*' -o -iname '*datatransport*'
```

Before Share the log (third command) has no line of a Google tag and the last lists nothing. After Share `FA` logs each event
and "Successful upload". `screen_view` starts only after the app has been in the background once (ADR 0093). The Firebase console shows them live in DebugView after
`adb shell setprop debug.firebase.analytics.app com.vpogorelskiy.keep.dev`.

The manifest of the built APK must have no `AD_ID`, no `ADSERVICES` and no `FirebaseInitProvider`:
`apkanalyzer manifest print <apk>`.

## App lock on an emulator (ADR 0090)

```bash
adb shell locksettings set-pin 1234            # a screen lock; without one Settings disables App lock
adb shell am start -a android.settings.FINGERPRINT_ENROLL   # then `adb emu finger touch 1` until it's done
adb emu finger touch 1                         # the enrolled finger; any other number is a wrong one
adb shell locksettings clear --old 1234        # when you're done
```

With App lock on, `adb exec-out screencap` fails and writes an empty file, on the lock screen too: Keep's secure window is
still under it. `adb emu screenrecord screenshot <folder>` photographs the emulator's own display from the Mac instead. That
works with any build, a release one included, and needs no switch in the app; a real phone has no such way round.

## Known limits

- `Locale.current` is `en_001` in native Swift, whatever the device or app language. `DeviceLocale` reads both from
  Java and hands them to `Locale.app` and `Calendar.app` (CoreUtilities), which shared code formats with. The device's
  12/24-hour switch isn't read: times follow the language's habit. A language change made while the app runs reaches
  dates and numbers on the next resume; the translated texts change after a restart.
- SkipUI announces a symbol image by its asset name (`glyph.gear.bold`) and drops an `accessibilityLabel` on a tab
  item; `TabBarAccessibility` names the tabs.
- Lists have no edit mode and views no drag and drop: favorites are reordered in the list layout, with a long press.
- SkipUI doesn't animate custom shapes: a selected slice of Overview's donut changes size at once (ADR 0085). TalkBack
  reads the category rows, not the slices.
- SkipUI starts a title at the bar's leading edge. `MainTabView` centres every `navigationTitle`, on the tabs, in sheets and on pushed screens; a title in
  a `.principal` toolbar item is drawn next to the leading button instead and needs `centeredInTopBar()` (CoreUI).
- SwiftUI's `\.calendar` environment value is unavailable. `environmentCalendar(_:)` (CoreUI) passes the app's calendar to
  `GraphicalDayPicker` and the custom period picker, which are Material's; SkipUI's own `DatePicker` ignores it.
- A sheet has one height: SkipUI takes one detent and can't resize a sheet. `sheetDetents(_:androidDetent:)` names it.
- Categories are reordered with a long press in one flat list; TalkBack has no other way to move a row.
- Text can't be selected (`selectableText()` in CoreUI): SkipUI has no `textSelection(_:)`.
- A sheet shrinks above the system keyboard: `ignoresSafeArea(.keyboard)` does nothing. A form with a text field and
  an on-screen keypad leaves the keypad out while the keyboard is up (`hiddenBehindKeyboard()`, CoreUI).
- Material's `Done` key on a multi-line `TextField` submits instead of adding a line, and SwiftUI's `Layout`, `Grid` and
  `ViewThatFits` over a list don't work: see the helpers in `CoreUI/Compatibility`.
- A string with plural forms needs its count interpolated (`defaultValue: "\(count) rows"`): with a format string the
  catalog's raw pattern is shown. `scripts/check_xcstrings_locales.py` checks this.
- `navigationDestination(isPresented:)` doesn't pop when its binding turns `false`: put `popsWithBinding(_:)` (CoreUI)
  on the destination. A `LazyVStack` inside a `ScrollView` gets a height of its own, not its rows': use `LazyRows` (CoreUI).
- A field in a row draws Material's outline without `.plainTextField()`, and a `List` Material's background without
  `systemListBackground()` and `systemListRowBackground()` (CoreUI). A resizable image needs `.scaledToFit()` to be drawn.
- Skip's `UserDefaults` ignores arrays and dictionaries without an error: `UserDefaultsStorage` stores them as JSON text.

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
  `number(from:)` also ignores `generatesDecimalNumbers` and returns a plain `NSNumber`. With the decimal style it
  ignores `maximumFractionDigits` (shows up to 3) once `minimumFractionDigits` is above zero: use
  `value.formatted(.number.precision(.fractionLength(2...4)).locale(.app))`, as `CurrencyRateFormatter` does.
- The test process has no JVM and no home folder: strings come from their default values (no plural forms), and the
  caches folder can't be written.
- On Android's XCTest a plain `setUp()` or `tearDown()` isn't on the main actor, even in a `@MainActor` test class:
  override the `async` form.
- Incremental builds don't always pick up a new folder of resources in the app module (a new symbol set stays out
  of the APK). Remove `.build/plugins/outputs/android/Keep` and build again.
- Skip copies the read-only Automerge and GRDB packages into its build folder; `env.sh` makes the copies writable so
  the next build can replace them.
- The Android build also compiles the app and packages for iOS (arm64), so Apple-side tools such as `actool` check
  the same sources and resources.
