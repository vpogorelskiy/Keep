# Android app

Skip Fuse app: native Swift on Android, SwiftUI rendered as Compose. A shell so far (KEEP-129); setup,
commands and versions are in `README.md`. Work on it goes to the `skip` branch (`../AGENTS.md`).

- Build and test only through `scripts/`. They set `KEEP_ANDROID`; without it the shared packages declare
  nothing for Android (ADR `../ios/doc/decisions/0076`).
- Shared code stays in `../ios/Packages` and imports no Apple-only framework: the platform's part sits behind a protocol
  that iOS implements in Integration and Android here (`AndroidLogBackend`; ADR `../ios/doc/decisions/0081`). In UI code guard
  it (`#if canImport(…)`, `#if os(Android)`) so the Apple branch doesn't change. Then run `fastlane test_all` in `../ios`.
- A package the app uses gets the gated block at the end of its `Package.swift` and
  `Sources/<Target>/Skip/skip.yml`. It needs `SkipFuse` among its dependencies (skiptools/skip#154).
- `no such module 'SwiftUI'` in a dependency, when a package is built on its own: Skip renamed the module for that
  package's `SkipFuseUI`. If a dependency already brings `SkipFuseUI`, leave it out of the package (`IconPickerApi`).
- AutomergeStore links automerge-swift's Rust core. `scripts/build-automerge.sh` builds it once per machine into
  `~/Library/Caches/Keep-automerge/<key>/`, and the scripts call it, so a missing core is built on first use
  (ADR `../ios/doc/decisions/0077`). Never edit a cached key (read-only); patch work uses `--local` (`README.md`).
- SQLiteStore builds GRDB with its own SQLite (the NDK ships none). `scripts/prepare-grdb.sh` puts them into
  `~/Library/Caches/Keep-grdb/<key>/`, and the scripts call it (ADR `../ios/doc/decisions/0078`). A GRDB update on
  iOS can need a new `patches/grdb-android.patch`.
- Write `import CombineCompat`, never `import Combine` or `import OpenCombine`, in a package built for Android: it
  re-exports Combine on iOS and OpenCombine here, and it is the only manifest that names OpenCombine. OpenCombine lacks
  `combineLatest`, `AsyncPublisher` and a plain `DispatchQueue` scheduler (`CombineCompat` adds `receive(on:)`): put any
  other Android stand-in under `#if !canImport(Combine)`. New streams are `AsyncStream`s (ADR `../ios/doc/decisions/0074`).
- Code that tests run on Android doesn't reach `UserDefaults.standard` in a skipstone module (it needs the JVM);
  inject a `UserDefaultsStorageProtocol`.
- Never commit changes an Android build makes to `ios/Packages/**/Package.resolved` (the scripts undo them).
- Kotlin and Gradle files are Skip's generated template: change them only when a feature needs it.
- SkipUI misses some SwiftUI API: shared views don't check the platform, `CoreUI/Compatibility/` does. API SkipUI
  lacks gets a same-name stand-in in `SkipUIFallbacks.swift`; API it marks unavailable or ambiguous gets a named helper in
  `View+PlatformCompat.swift` whose doc says what Android does. Icons are the shared Phosphor
  glyphs (`Image(icon:)`); an SF Symbol name needs a symbol set here (ADR `../ios/doc/decisions/0079`).
