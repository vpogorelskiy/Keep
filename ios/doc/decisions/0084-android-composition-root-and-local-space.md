# 0084. Android's composition root is in the app module; the local space file has its own package (2026-12-28)

Status: Accepted (KEEP-140). Part of the Android plan (ADR 0080, milestone m-8).
Amended by ADR 0087 (2026-12-30): `LocalFileStorage` is a target of `android/Package.swift`, not a package in
`Services/`, and its tests run on Android only.

**Decision:**
- **The composition root is `android/Sources/Keep`.** `Composition/` registers the Factory keys, `Startup/` runs the
  launch work in the order of iOS's `AppLaunchTasks` (ADR 0019), `Presentation/` is the tab bar. Integration and AppUI
  stay the iOS app's.
- **`Services/LocalFileStorage`** is a `SpaceFileProvider` (ADR 0073) over one file in the app's own storage. It is pure
  Foundation, never imports Automerge, and has its tests on both platforms. It can't link a shared file: those calls
  throw.
- **Use cases of feature packages that don't build for Android are adapted in the app** (`Composition/FeatureAdapters`)
  until their screens arrive. A ported screen replaces its adapter with the package's implementation.

- **Navigation is there too** (`Presentation/`, added with the transaction form, KEEP-144): the tab view builds a form
  once, when its action arrives, and keeps the view and its context in the sheet's item. AppUI's routers and their
  `*FormHost` views aren't ported.

**Why:** Integration imports every feature package, UIKit, Firebase and the Apple provider. An Android branch in it would
be a second file behind `#if os(Android)` in each of its parts, and would stop building whenever an iOS-only dependency
is added. The app module already is the only place that knows the platform.

**Rejected alternatives:**
- *Integration behind `#if os(Android)`* (what the task proposed): see above.
- *A shared composition package for both apps:* storage wiring is the only common part, about 100 lines. It would pull
  a refactor of the iOS app into the shell task.
- *The provider inside the app module:* then only the app build compiles it, and its tests can't run.
- *Building the other feature packages for Android now:* that is the work of the screen tasks.

**Consequence:**
- A new storage key is registered twice: `Container+StorageRegistration` (Integration) and `Container+Storage`
  (Android). A missing Android one fails when something first resolves it.
- **CI still doesn't build the APK**, though ADR 0083 expected this task to add it. Gradle runs `skip plugin --prebuild`,
  which builds for iOS and stops on a Linux runner with "An executable tool named 'xcrun' could not be found". It needs a
  macOS runner with the project's Xcode; until then the APK is built locally.
- `Locale.current` is `en_001` in native Swift on Android, whatever the device or app language. The default currency is
  read from Java (`DeviceLocale`); month names and number formats stay English until the shared formatters take a locale.
