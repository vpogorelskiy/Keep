# Android app

Skip Fuse app: native Swift on Android, SwiftUI rendered as Compose. What is ported so far, setup,
commands and versions are in `README.md`. Work on it goes to the `skip` branch (`../AGENTS.md`).

- Build and test only through `scripts/`. They set `KEEP_ANDROID`; without it the shared packages declare
  nothing for Android (ADR `../ios/doc/decisions/0076`).
- `Package.swift` holds everything only Android ships: the app (`Sources/Keep`), its storage modules (`Sources/LocalFileStorage`,
  `Sources/DocumentFileStorage`), voice input's recognizer (`Sources/SpeechInput`), its pending reminders (`Sources/ReminderAlarms`), usage statistics and crash reports (`Sources/UsageReporting`), their tests (`Tests/`) and the umbrella target `SharedPackages`. It never depends on `../ios`
  (ADR `../ios/doc/decisions/0087`).
- Shared code is in `../shared/` and imports no Apple-only framework: the platform's part sits behind a protocol
  that iOS implements in Integration and Android here (`AndroidLogBackend`; ADR `../ios/doc/decisions/0081`).
- The composition root is `Sources/Keep/Composition` (ADR `../ios/doc/decisions/0084`). A new storage key is registered
  there as well as in Integration. In UI code guard
  it (`#if canImport(…)`, `#if os(Android)`) so the Apple branch doesn't change. Then run `fastlane test_all` in `../ios`.
- Every package in `../shared/` (except Support) gets the gated block at the end of its
  `Package.swift`, `Sources/<Target>/Skip/skip.yml` and two lines in `Package.swift` (the path, and the product in `SharedPackages`). It needs `SkipFuse`
  among its dependencies (skiptools/skip#154). `fastlane lint` checks all of it, and that its dependencies build too.
- After changing shared code run `scripts/build-packages.sh`. CI does it on PRs into `skip` for every ABI, with the
  tests of CoreDomain, CoreUtilities, AppLock, SQLiteStore, AutomergeStore, VoiceInput and `Tests/` on an emulator. It doesn't build the app: run `scripts/build.sh` after changing shared code (`.github/workflows/android.yml`, ADR `../ios/doc/decisions/0083`).
- A task's Android tests are CI's run on its PR: wait for it with the iOS tests at the end of the implementation,
  not at merge time (`backlog-task` skill, step Work).
- End-to-end tests are Maestro flows in `e2e/`: `scripts/e2e.sh` runs them on an emulator; how to write one is in
  `e2e/README.md` (ADR `../ios/doc/decisions/0092`). CI runs them after a merge into `skip`, not on every PR: after a
  change to a flow's screens, run them yourself.
- `no such module 'SwiftUI'` in a dependency, when a package is built on its own: Skip renamed the module for that
  package's `SkipFuseUI`. If a dependency already brings `SkipFuseUI`, leave it out of the package (`IconPickerApi`,
  `VoiceInput`).
- `missing required module 'CJNI'` in Factory: the package's `.build` is left over from another kind of build. Build from a clean one.
- AutomergeStore links automerge-swift's Rust core. `scripts/build-automerge.sh` builds it once per machine into
  `~/Library/Caches/Keep-automerge/<key>/`, and the scripts call it, so a missing core is built on first use
  (ADR `../ios/doc/decisions/0077`). Never edit a cached key (read-only); patch work uses `--local` (`README.md`).
- SQLiteStore builds GRDB with its own SQLite (the NDK ships none). `scripts/prepare-grdb.sh` puts them into
  `~/Library/Caches/Keep-grdb/<key>/`, and the scripts call it (ADR `../ios/doc/decisions/0078`). A GRDB update on
  iOS can need a new `patches/grdb-android.patch`.
- `Locale.current` is always `en_001` here. Shared code shows dates, numbers and names with `Locale.app` and
  `Calendar.app`: `.formatted(….locale(.app))`, `formatter.locale = .app` (ADR `../ios/doc/decisions/0084`, update).
  `CurrencyFormatter` and `AppDateFormatter` already do, so a screen using them needs nothing.
- The user can change Keep's language in Android's settings while it runs, with tags of its own (`de`, not `de-DE`): what
  is read from the system at launch is read again in `AndroidLaunchTasks.appResumed()`.
- Links open through the `openURL` that `KeepRootView` sets (`OpenURLAction.android`). SkipUI's own crashes the app when no
  app takes the link, so a new root view has to set it too.
- App lock covers the app only as long as every window comes from Compose: while it's locked, `AppLockWindow` stops the
  content's recomposition, so SkipUI opens no sheet over it (ADR `../ios/doc/decisions/0090`). Don't open a platform `Dialog`
  or add a view to the window manager, and don't let work that must go on while locked hang on `onChange` or a new `.task`.
- Nothing may reach Google before the user chose Share (ADR `../ios/doc/decisions/0093`): Firebase is called only through
  `AndroidAnalyticsService`. Don't update Crashlytics past 20.0.6 (20.1.0 and later prepare heap dumps, 21.1.0 and later upload them), and after any update of a
  Firebase library check the merged manifest and the files it writes (`README.md`, Analytics).
- The debug app is `com.vpogorelskiy.keep.dev`. Never send test events from the release id.
- No Combine or OpenCombine in the shared packages: view models are `@Observable` and streams are `AsyncStream`s
  (ADR `../ios/doc/decisions/0074`). `fastlane lint` in `ios/` fails on either import.
- A file with `@Observable` imports SwiftUI, or SkipFuse behind `#if canImport(SkipFuse)`. With `Observation` alone it
  compiles, but views don't redraw: only Skip's registrar tells Compose about a change. `fastlane lint` checks it.
- Code that tests run on Android doesn't reach `UserDefaults.standard` in a skipstone module (it needs the JVM);
  inject a `UserDefaultsStorageProtocol`.
- Never commit changes an Android build makes to `shared/**/Package.resolved`: the scripts undo them when they end,
  so don't stage files while one runs. `fastlane lint` fails on a committed one.
- Kotlin and Gradle files are Skip's generated template: change them only when a feature needs it.
- SkipUI misses some SwiftUI API: shared views don't check the platform, `CoreUI/Compatibility/` does. API SkipUI
  lacks gets a same-name stand-in in `SkipUIFallbacks.swift`; API it marks unavailable or ambiguous gets a named helper in
  `View+PlatformCompat.swift` whose doc says what Android does. The view right inside `.sheet` gets `sheetEdgeBackground()`,
  or parts of the sheet are black in dark mode. A full-screen flow whose screens are sheets on iOS gets `fullScreenBackground()`. Icons are the shared Phosphor
  glyphs (`Image(icon:)`); an SF Symbol name needs a symbol set here (ADR `../ios/doc/decisions/0079`).
