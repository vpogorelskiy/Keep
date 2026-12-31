# 0092. Android end-to-end tests: Maestro, seeded space files, nightly in CI (2026-12-31)

Status: Accepted (KEEP-151). Part of the Android plan (ADR 0080, milestone m-8).

**Decision:**
- **Maestro drives the app from outside.** Flows are YAML files in `android/e2e/flows`; `android/scripts/e2e.sh` runs them
  on an emulator. The CLI is pinned by version and SHA-256 (`android/scripts/maestro.sh`) and runs locally: no account,
  no Maestro Cloud, its analytics and update check off.
- **Elements are found by the shared accessibility identifiers** (`UITestIdentifiers`), which SkipUI turns into resource
  ids. Android's system screens are found by resource id, and a picked file by its name. No translated text.
- **A flow starts from a space file.** `android/e2e/fixtures/*.keep` are recorded by an opt-in test through the app's own
  store, and the runner copies one into a fresh debug app with `adb run-as`. The app has no switch that loads data, and
  nothing that opens App lock: `run-as` works only for a debuggable app, and the flow sets and enters a real device PIN.
- **The fixtures' dates are fixed,** and the flows switch the list to All time. iOS's fixtures write dates relative to the
  load day; a committed space file can't.
- **Every failure counts.** The runner retries nothing.
- **CI runs them after a merge into `skip` and nightly, not on every pull request** (`.github/workflows/android-e2e.yml`):
  the APK needs a Mac (ADR 0084) and that Mac has no Android emulator, so one job builds on `xcode-27` and another tests
  on Ubuntu. A pull request that changes the flows or the runner runs it too. The `schedule` trigger starts only from the
  default branch, so the nightly run begins with KEEP-141.

**Why:** the trial ran App lock, the riskiest flow: it crosses into Android's PIN screen, a window of its own over the
activity and a restart of the process. With Maestro it passed as written, on the first run. With Compose UI tests
(`createAndroidComposeRule<MainActivity>` and UiAutomator for the PIN screen, a throwaway `androidTest` that isn't in the
repository):
- a test runs inside the app's process, so it can't stop the app and start it again, and "a killed app starts locked"
  can't be checked;
- Android's PIN screen needs UiAutomator beside the Compose rule, and `adb` or a host script around both;
- one run took over four minutes, 3 min 43 s of them between Settings being shown and the tap on the switch;
- after the tap the PIN screen didn't appear within 30 seconds, by a touch or by a semantics click. The cause wasn't
  investigated.

**Rejected alternatives:**
- *Compose UI tests:* above. They would give Kotlin's compiler and direct access to the semantics tree, at the cost of a
  second Gradle source set in Skip's generated project.
- *A launch argument that loads a fixture, as on iOS:* iOS's `FixtureLoader` is in `ios/Packages/Support/DevTools`, so it
  would move to `shared/`, and a release build would have to be kept free of it. A file copied from outside needs neither.
- *Creating the data through the UI* (ADR 0031's reasons).
- *The tests on every pull request:* the Mac build alone takes longer than the Android checks that run there now.
- *Running the flows on the Mac's own nightly:* it needs the Mac awake and an emulator beside the iOS suites (KEEP-206
  changes that script).

**Consequences:**
- A change to the document format that the app can't read breaks the flows: record the fixtures again
  (`android/scripts/record-e2e-fixtures.sh`).
- SkipUI drops an identifier in two places: on a swipe action's button (the label carries it now,
  `swipeLabelAccessibilityIdentifier`) and in an alert's fields and buttons, such as the tag editor's. A flow can't use
  the latter.
- Biometrics aren't covered: the flow unlocks with the PIN.
