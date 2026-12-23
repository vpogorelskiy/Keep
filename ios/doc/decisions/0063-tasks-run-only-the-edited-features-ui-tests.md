# 0063. Tasks run only the edited feature's UI tests; the nightly runs them all (2026-12-11)

Status: Accepted (KEEP-171). Supersedes 0028.

**Decision:**
- A task's local UI-test check is `fastlane build_ui_tests` (the whole UI test target must compile) plus
  only the tests for the feature it edited, normally through `ui_test_suite … test:…`. The
  `ios-ui-tests` skill maps screens to their feature suites.
- Changing `BaseUITest`, fixtures, `UITestIdentifiers` or other shared UI-test code does not widen the
  selection. The task still runs only its feature's tests; the nightly full run catches regressions in
  other suites.
- Before running another suite, a whole suite, several suites or `ui_test_all`, the agent asks the user.
  The exception is an explicitly requested local fallback: `affected_tests run:true` and
  `cloud_tests`' local fallback run the affected unit tests and, when the changed files map to exactly
  one non-smoke UI suite, that edited feature's suite. They compile the UI test target first. When no
  single feature suite can be identified, or several are needed, they fail before UI tests with a
  message telling the agent to ask the user.
- `fastlane beta` still runs `ui_test_all` first. The nightly also runs the full unit and UI suites on
  `main`; a failure creates or updates a `nightly-fix` backlog task and starts a plan-only Orca workspace
  (ADR 0055).

**Why:** UI tests are the longest local check and hold the machine-wide xcodebuild lock. Running tests
from every suite that happens to share a helper makes small tasks expensive without testing the merged
result any better than the scheduled full run. Compiling the whole target catches broken test code even
when the task runs only its own feature's tests.

**Rejected alternatives:**
- *Keep affected tests, including one test from each suite after a `BaseUITest` change:* this is the
  cross-suite cost the user asked to remove.
- *Run the full suite per task:* pays the full lock-held cost for every screen change.
- *Run a fixed smoke selection:* it misses the edited feature's own behavior.
- *Rely on Xcode Cloud alone:* its compute-hours limit already causes frequent local fallbacks, and a
  cloud selection can include whole mapped suites.
- *Rely on `beta` alone:* beta is rare, so regressions can sit on `main` for a long time. The nightly is
  the continuous safety net; beta keeps its full pre-upload gate.

**Consequence:** A regression outside the edited feature can reach `main` and fail in the nightly. That
failure is durable work: the nightly files or updates a fix task, pushes it to `main`, and starts an Orca
agent that researches and writes a plan but waits for approval before changing code.

**Update (2026-12-23, KEEP-197):** until KEEP-141 the nightly runs on `skip`, not `main` (ADR 0055). A regression
on `main` shows up there only after a sync (ADR 0075).
