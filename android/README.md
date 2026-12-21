# Keep for Android

The Android app, built with [Skip Fuse](https://skip.dev/docs/modes/) on the shared Swift packages in
`ios/Packages`. So far a shell with one placeholder screen.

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
```

Versions this was set up with (2026-12-20): Skip 1.9.27, Swift 6.4.2 (Xcode 27.2), Swift Android SDK 6.4.2,
NDK r30, swiftly 1.2.0, Gradle 9.9.4, OpenJDK 27, Android Studio 2026.2.3, emulator API 34 (arm64-v8a).

## Commands (from the repo root, with an emulator or device connected)

| Task | Command |
|---|---|
| Build the debug APK (`.build/Android/app/outputs/apk/`) | `android/scripts/build.sh` |
| Build the release APK | `android/scripts/build.sh assembleRelease` |
| Install and start the app | `android/scripts/run.sh` |
| A shared package's tests on the device | `android/scripts/test.sh [Core/CoreDomain]` |

The scripts set `KEEP_ANDROID=1`, which turns on the Android part of the shared packages (ADR 0076), and put
back the `Package.resolved` files an Android build rewrites.

## Layout

| Path | Contents |
|---|---|
| `Package.swift`, `Sources/Keep/` | The app module (SwiftUI) |
| `Android/` | The Gradle project, as Skip generates it |
| `Skip.env` | App name, application id and version |

The generator also writes `Darwin/`, an iOS app for the same code. The Android build doesn't use it, so it
isn't here: the iOS app is `ios/`.

## Known limits

- `CoreUtilities` builds for Android, but its tests don't compile there yet (`UserDefaults` is ambiguous).
- `UserDefaults` in a skipstone module is an internal alias backed by SharedPreferences: a public API has to
  say `Foundation.UserDefaults`.
- `NumberFormatter` outside Apple platforms keeps 2 fraction digits for every currency. `Amount` asks
  `Decimal.FormatStyle` instead; `CurrencyFormatter` in CoreUtilities hasn't been checked on Android.
