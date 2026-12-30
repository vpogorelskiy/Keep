---
paths:
  - "ios/Packages/**/Tests/**/*.swift"
  - "shared/Packages/**/Tests/**/*.swift"
  - "android/Tests/**/*.swift"
---

# Unit tests (SPM packages)

Run through Fastlane from `ios/`: `bundle exec fastlane test_package packages:<DirA>,<DirB>` (one
`xcodebuild` run; `package:<DirName>` for one). Tests in `android/Tests`: `android/scripts/test.sh android` from the repo root, on an
emulator.

- **Which packages:** the ones you changed, plus those that import an API you changed (find them with
  `grep -l '"<Package>"' {ios,shared}/Packages/*/*/Package.swift`). Not `test_all` by default: it holds the machine-wide
  xcodebuild lock for minutes. It's for a user request or a change that reaches most packages (a widely used
  Core or StorageApi type, build settings, the workspace or test plans); `ios/AGENTS.md` → Definition of done.

- **One test plan:** every package test target is in `ios/KeepTests/UnitTests.xctestplan`, next to
  the app's `KeepTests`, and the package is a `FileRef` in `ios/Keep.xcworkspace` (a project
  package reference alone doesn't expose its tests). `test_all` builds and runs that plan once; `test_package`
  runs one target of it in the same DerivedData. A new package with `Tests/` goes into both and into
  `CI.xctestplan` (Xcode Cloud's PR runs, ADR 0054), or `test_all` fails and names it (ADR 0052).

- **Classes run in parallel** (ADR 0056): several test processes share one simulator, so a class must not
  write a fixed file path, `UserDefaults` suite or other on-disk state that another class also uses. Name temp
  folders and suites with a `UUID` and remove them in `tearDown`. A test that fails only in parallel: rerun
  with `test_workers:1` to confirm, then fix the shared state or the timing (below).

- **Waiting for async state:** use `waitUntil { … }` from `TestSupport`
  (`shared/Packages/Support/TestSupport`, add it to the test target's dependencies) instead of a fixed
  `try await Task.sleep(…)` before an assertion. It polls the condition and returns as soon as it holds,
  and fails with a timeout only when the state never arrives:

  ```swift
  mockObserveAccounts.send(accounts)
  await waitUntil { sut.summary?.netWorth == 20 }
  XCTAssertEqual(sut.summary?.groups.count, 2)
  ```

  A fixed sleep guesses how long a stream's delivery or a `Task` in an init takes: too short on a
  busy machine (random failures), wasted time otherwise. Older tests still sleep; move them over when
  you touch them.
- **No source checkout in Xcode Cloud:** its tests run on a machine without the repository. Load fixtures from the
  test bundle (`resources:` + `Bundle.module`); a test that must read a repo file through `#filePath` (another
  package's resources, `design/`) starts with `try XCTSkipUnless(FileManager.default.fileExists(atPath: …))`,
  so it runs locally and skips in the cloud (ADR 0054, KEEP-123). Tests also run on virtual machines there.
- **Assert formatted output against literals** ("$750.00", "left of $3,100", the VoiceOver label), with the locale
  pinned, not against a value built by the code under test: comparing with `SomeState(summary:)` passes whatever the
  formatting does (KEEP-094).
- **Every decided failure path gets a test:** each row of the task's Failure paths table that logs or
  tracks gets a test that makes the dependency fail and asserts the `trackError` metadata (layer, entity,
  operation), plus a `CancellationError` case that tracks nothing. A "doesn't ask / doesn't learn" decision
  (a split, another type) gets a test that reaches the guard with everything else set up to ask (KEEP-104).
- **Wait for the exact state you assert**, not just "some value": `ValueBroadcast` mocks and
  repositories emit their initial value (often `[]`) first, so `waitUntil { sut.summary != nil }` can
  return before the data you sent arrives. Wait on the data itself (`sut.state.accounts.count == 2`).
- **Every stream a type follows gets a test that sends a value through it** and waits for the effect. A stub
  that never emits passes with the loop deleted (KEEP-134: favorites, a scheduler's triggers).
- **State a view follows gets an invalidation test** (`invalidation(of:)` from `TestSupport`): polling the property
  passes with `@ObservationIgnored` on it, when no view would redraw (KEEP-136).
- **A change made while the screen is covered gets a test:** cancel the task that stands in for `.task` and await it,
  make the change, start again, and assert what the screen shows (KEEP-136).
- **Send only once the reader is there:** a load can finish before the streams next to it are open, and a value sent
  before that is the stream's first one, not a change. Wait for `readerCount` / `activeStreamCount` (KEEP-136).
- **A one-time load run from `.task` gets two tests:** a cancelled first call loads on the next one, and a call after a
  finished load changes nothing the user entered (KEEP-134).
- **Exactly N events:** `waitUntil { recorder.values == [x] }` returns as soon as the first event matches, while a
  second one may still sit in the stream's buffer. A test that asserts "one change" lets the reader drain (a short
  sleep with a comment, as below) and asserts the list again.
- **Asserting that something did *not* happen** has no condition to wait for. Keep a short sleep there
  and say why in a comment (e.g. "let the fire-and-forget task run").
- A `.singleton` registration that serializes work (a runner, a scheduler) gets a test that resolves it
  twice and compares identity, in the package that registers it, when it is added or moved (KEEP-100:
  `RecurringRegistrationsTests`).
- Mocks live in `Tests/<Package>Tests/Mocks/`. Tests that register `Container` overrides call
  `Container.shared.reset()` in `tearDown()`. Prefer passing mocks through the type's `Deps`.
- Test helpers follow the Swift layout rules (`.claude/rules/ios/swift-style.md`): private helpers go in
  a `private extension`.
