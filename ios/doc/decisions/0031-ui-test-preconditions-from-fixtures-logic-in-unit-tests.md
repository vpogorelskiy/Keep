# 0031. UI tests get their data from fixtures; logic is tested in unit tests (2026-11-09)

Status: Accepted (2026-11-09)

**Decision:**
- A UI test gets its precondition data from a fixture loaded on its one launch (`BaseUITest.launchFixture`,
  `extraLaunchArguments`). It doesn't create accounts, categories, transactions or favorites through the UI,
  and it doesn't terminate and relaunch to set launch state. `terminate()` stays only in tests that check
  behavior across a relaunch.
- Each creation flow keeps one test that goes through the real form: `testAddAccountViaAddAccountRow`,
  `testAddCategoryHappyPath`, `testAddTransactionViaAddTab`, `testAddFavoriteFromNewFavoriteTile`. Tests of
  behavior that depends on what the real form writes, like the default account marker, also stay UI-seeded.
- A UI test checks what only the running app can show: navigation, wiring, gestures, accessibility, state
  across launches. Validation, filtering and calculations belong in ViewModel or use case unit tests.
- Functional tests use their own fixtures (`ui-base`, `ui-transactions`). The `demo`, `favorites` and
  `overview` fixtures serve the screenshot tests too, so a functional test doesn't require changing them.

**Why:** A full run was 151 tests at about 38 s each, and `fastlane beta` runs it first (0028). About half the
time in `FavoriteFormUITests` went to entering that data through the UI, suites using a fixture or premium flag
launched the app twice, and 44 tests repeated what unit tests already covered, duplicated another test, or
could pass without checking anything.

**Rejected alternatives:**
- *Keep creating data through the UI:* every test pays again for the same forms, which a handful of tests
  already cover, and an unrelated form bug fails dozens of tests at once.
- *A `launch(fixture:)` call at the top of every test, as screenshot tests do:* the launch state sits next to
  the test, but it means editing every test, and a test that forgets the call fails with no app running.
  Suites choose by test name instead; the rest need nothing.
- *Parallel test workers:* already rejected in 0028, since 16 GB of RAM allows about two.
- *Share `demo` for every test:* its size and its data are tuned for screenshots, and a change for one
  would break the other.

**Consequence:** Fixture data skips the forms, so a form bug is caught only by the four creation tests and the
ViewModel tests. Fixtures load after launch-time hydration, so `BaseUITest` waits for the last entity a
`ui-*` fixture writes before a test starts.

**Update (2026-12-11, KEEP-171):** task checks run only the edited feature's UI tests and compile the
whole target; the nightly runs every suite. See ADR 0063, which supersedes 0028.
