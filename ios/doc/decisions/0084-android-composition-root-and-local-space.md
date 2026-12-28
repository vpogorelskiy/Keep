# 0084. Android's composition root is in the app module; the local space file has its own package (2026-12-28)

Status: Accepted (KEEP-140). Part of the Android plan (ADR 0080, milestone m-8).

**Decision:**
- **The composition root is `android/Sources/Keep`.** `Composition/` registers the Factory keys, `Startup/` runs the
  launch work in the order of iOS's `AppLaunchTasks` (ADR 0019), `Presentation/` is the tab bar. Integration and AppUI
  stay the iOS app's.
- **`Services/LocalFileStorage`** is a `SpaceFileProvider` (ADR 0073) over one file in the app's own storage. It is pure
  Foundation, never imports Automerge, and has its tests on both platforms. It can't link a shared file: those calls
  throw.
- **Use cases of feature packages that don't build for Android are adapted in the app** (`Composition/FeatureAdapters`)
  until their screens arrive. A ported screen replaces its adapter with the package's implementation.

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
- The GitHub workflow builds the debug APK (ADR 0083 left that to KEEP-140).
- `Locale.current` is `en_001` in native Swift on Android, whatever the device or app language. The default currency is
  read from Java (`DeviceLocale`); month names and number formats stay English until the shared formatters take a locale.
