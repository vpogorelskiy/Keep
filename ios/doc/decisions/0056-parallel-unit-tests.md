# 0056. Unit tests run in parallel everywhere, UI suites in parallel in Xcode Cloud (2026-12-03)

Status: Accepted (KEEP-156). Replaces the "no parallel testing" part of ADR 0052.

**Decision:**
- Every target in `UnitTests.xctestplan` and in `CI.xctestplan` is `"parallelizable": true`. In `CI` that
  includes the UI target: Xcode Cloud spreads the UI suites over several simulators (it chose 5). Local UI and
  screenshot runs (`UITests`, `Screenshots`) stay serial: each UI worker needs its own booted simulator.
- `test_all`, `test_package` (Debug), `affected_tests run:true` and the `cloud_tests` local fallback pass
  `-maximum-parallel-testing-workers <n>`. The default `n` is CPU cores − 2, at least 2 (6 on the 8-core M1 Pro).
  `test_workers:<n>` or env `ET_TEST_WORKERS=<n>` overrides it; `1` runs serially (`-parallel-testing-enabled NO`).
  The lanes pass only the cap, not `-parallel-testing-enabled YES`: that flag would also override a target the
  plan marks not parallelizable.
- What xcodebuild (Xcode 27.2) does with this: it clones the worktree's simulator once (`Clone 1 of
  ET-<worktree>`, in `~/Library/Developer/XCTestDevices`) and runs up to `n` `xctest` processes on that clone,
  each taking whole test classes. It deletes the clone when the run ends. A killed run leaves it behind:
  `release_simulator` (after every simulator lane) and `cleanup_worktree` delete this worktree's clones, matched
  by name.
- A parallel run's log has no assertion messages (they stay in the test runners). On failure, the lanes print
  the failed tests from the log (`Test case '…' failed on 'Clone 1 of …'`) and each failure's message from the
  result bundle (`xcresulttool get test-results summary`).

**Why:** ADR 0052 kept unit tests serial because parallel testing seemed to need one simulator per worker, too
much RAM on a 16 GB Mac running several worktrees. It said to revisit if the test phase became the slow part,
and it had: a warm `test_all` spent ~200 s in `xcodebuild`, ~110 s of it running 31 test bundles one after
another, while the build check uses all cores and the test phase about one. Measured on the M1 Pro (8 cores,
16 GB), with a warm DerivedData and no lock wait (KEEP-156 notes):

| `test_all` | Total | `xcodebuild` step | Memory added at peak | Swap |
|---|---|---|---|---|
| serial | 222–231 s | 199–207 s | +1.8–2.3 GB | none |
| 2 workers | 186 s | 173 s | +1.7 GB | none |
| 4 workers | 154 s | 140 s | +2.1–2.5 GB | none |
| 6 workers (default) | 131 s | 118 s | +1.5 GB | none |
| 8 workers | 128 s | 114 s | +1.5 GB | none |

- About 42% off a warm `test_all`, so other worktrees wait about that much less on the xcodebuild lock.
- No flaky failures: 10 parallel `test_all` runs (2–8 workers, including 3 in a row at the default) were green
  (2,637 tests, 3 of them skipped), although ~165 older tests still sleep a fixed time before asserting.
- Memory doesn't grow with the worker count: there is one clone, and the workers are processes on it.
- Xcode Cloud (full PR Tests run, measured from the result bundle's action log): the 31 unit targets took 150 s
  one after another (run #8) and 21 s in parallel (run #13), and the test action went from 5,651 s to 5,565 s.
  Small next to the ~90 min of UI tests, but free, so `CI.xctestplan` keeps it.
- Parallel UI suites in Xcode Cloud cut a full run from 107 min (run #13) to 43 and 50 min (runs #14, #15), and
  its test step from 93 to 30 min. Each UI test runs slower on the shared machine (+19% summed over the suites in
  run #14). Run #14 had one failure, an app bug that load made visible (KEEP-121); its test was skipped until
  KEEP-135 stopped the account form from losing the picked currency (KEEP-121 stays open), and run #15 passed.
- `test_package` with a few packages gains little (Transactions + SQLiteStore + AutomergeStore: 82–112 s serial,
  82–88 s parallel). One class runs in one process, and `AddTransactionRedesignedViewModelTests` (145 tests)
  sets the floor. Parallel stays on there too: it costs nothing.
- Shared state was audited before turning it on: every temp folder and `UserDefaults` suite the tests write has a
  UUID name, tests touch no Keychain, App Group or iCloud container, and classes that register on
  `Container.shared` reset it in `tearDown`. No class depends on another class running first.

**Rejected alternatives:**
- *Keep tests serial (ADR 0052):* the RAM reason doesn't hold for unit tests (one clone), and serial runs hold the
  machine-wide lock ~100 s longer.
- *No cap (xcodebuild's default):* it picks the worker count itself; a cap keeps two cores free for the rest of the
  machine and gives one knob (`ET_TEST_WORKERS`) for a busy or a bigger Mac.
- *A fixed default (e.g. 4 or 6):* the gain flattens at cores − 2 here; a fixed number would under-use a 12- or
  14-core Mac or overload a smaller one.
- *`-parallel-testing-worker-count` (exact count):* it starts that many runners even for a one-package run.
- *Swift Testing's in-process parallelism:* the tests are XCTest; only an empty template uses Swift Testing.
- *Split the biggest classes now:* worth it only if `test_package` on Transactions becomes the bottleneck.

**Consequence:**
- Test classes of a target can run at the same time in separate processes on one simulator. A test must not write a
  fixed path or `UserDefaults` suite another class also uses; give it a UUID name
  (`.claude/rules/ios/unit-tests.md`).
- Runs share the CPU with up to `n` test processes, so a fixed `Task.sleep` before an assertion fails more often
  than before; use `waitUntil` (same rule).
- The longest UI suite (`CategoriesUITests`, ~15 min) limits how fast a full cloud run can get: a class runs on one
  simulator. Split a suite that grows much longer.
- A UI test that fails only in Xcode Cloud may depend on load. Read its recording and app log before calling it
  flaky: the first such failure was a real bug.
- `test_workers:1` / `ET_TEST_WORKERS=1` brings back the serial run, e.g. to rule parallelism out when a test fails.
