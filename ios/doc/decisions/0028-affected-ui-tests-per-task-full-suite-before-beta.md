# 0028. Tasks run affected UI tests; the full suite runs before beta (2026-11-08)

Status: Superseded by 0063 (2026-12-11)

**Decision:**
- A task's UI test check is `fastlane build_ui_tests` (compiles the UI test target without running it) plus
  the affected tests through `ui_test_suite … test:…`. Affected tests are those added or edited, plus existing
  tests that go through the changed behavior. Whole suites run only when the user asks.
- `fastlane beta` runs `ui_test_all` first and stops before the build number changes if a test fails.
  `skip_ui_tests:true` skips the run.
- Changed behavior on a screen still means updating its UI tests in the same change.

**Why:** UI tests were the longest check. The plan has 131 tests that run one at a time at about 20–60 s each,
so a full run is about 90 minutes, and a suite holds the machine-wide xcodebuild lock against every other
worktree. `fastlane build` doesn't compile the UI test target, so without running the tests nothing would
catch one that stopped compiling.

**Rejected alternatives:**
- *Stop running UI tests in task checks:* tests nobody compiles or runs go stale without anyone noticing.
- *Keep whole suites per task:* the cost above, paid again by every screen task.
- *Smoke test plan per task:* a fixed list that's easy to run, but it misses the tests a given change affects.
- *Nightly full run on `main`:* needs a scheduled job on the development Mac or paid macOS runners; before
  `beta` is the point where a regression matters.
- *Parallel test workers as the main fix:* with 16 GB of RAM two workers is the realistic limit, and they
  compete with other worktrees for the machine.

**Consequence:** A test broken by a flow change can reach `main` and only fail at the next `beta`, which then
needs a fix before the upload. KEEP-060 made the full run faster: see decision 0031.

**Update (2026-11-19, KEEP-102):** `beta` no longer bumps the build number in the project. A failing test stops it before a build number is reserved (decision 0043).
