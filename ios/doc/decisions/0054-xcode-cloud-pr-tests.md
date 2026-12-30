# 0054. PRs run their affected tests in Xcode Cloud, with a local fallback (2026-12-01)

Status: Accepted (KEEP-123); updated by KEEP-171 (2026-12-11), KEEP-180 (2026-12-14, ADR 0068), KEEP-140 (2026-12-28) and KEEP-203 (2026-12-30, ADR 0087)

**Decision:**
- An Xcode Cloud workflow, **PR Tests**, runs on every PR into `main` that touches `ios/` (from KEEP-141 on also `shared/`). It runs only the tests
  the PR affects, in one build: `ci_scripts/ci_post_clone.sh` prunes `KeepTests/CI.xctestplan` before
  the build. Its result is a check on the GitHub PR. PRs into `release/*` branches (review fixes, ADR 0068)
  have no cloud run: `cloud_tests` runs their affected tests locally.
- One selection for the cloud and the Mac: `scripts/test_selection.py` (stdlib Python, tests in `scripts/tests/`).
  - A file in a package's sources marks the package **changed**. Unit tests run for the changed packages and their
    **direct** dependents (packages that list a changed one in `.package(path:)`). A change in a package's
    `Tests/` runs only that target; `KeepTests/*.swift` runs the app's unit tests.
  - UI suites run when one of their packages **changed** (`scripts/ui_test_map.json`, suite → packages), or their
    own file changed. Dependents don't pull UI suites: every feature change would pull AppUI and with it every
    suite. `AppLaunchUITests` runs as a smoke test whenever package sources changed.
  - Everything runs when the project, workspace, scheme, test plans, `Package.resolved`, `ci_scripts/`, the
    selection script or map, shared UI-test code (`KeepUITests/Support/`, other non-suite files) or the
    app target (`Keep/`) changed, and when the diff can't be computed.
  - Nothing affected inside `ios/` (docs only): the cloud still needs a non-empty plan, so it runs the app's unit
    tests and the smoke suite. The workflow's file conditions keep most such pushes from starting.
- `CI.xctestplan` in the repo holds every unit target and every UI suite (= `UnitTests` + `UITests`);
  `test_selection.py check` (run by `test_all`, `test_package` and `ci_post_clone.sh`) fails when a package,
  target or suite is missing from a plan, the workspace or the UI map.
- Agents (`backlog-task` skill, step Work): after each phase, build and run the unit tests of the changed
  packages locally, then commit. When every phase is implemented: push, open the PR **ready for review**, run
  `fastlane cloud_tests` (and wait for the Android run of a PR into `skip`, ADR 0083), fix what they report, push
  again. The agent says the PR is ready to merge only when those runs passed, and `/merge-pr` only merges and
  cleans up: it runs no tests or checks (KEEP-140). Before, the PR stayed a draft until the tests had passed and
  `/merge-pr` checked the task and CI itself, so a run started by its own "done" commit held up the merge.
  `affected_tests` lists the selection; `run:true` runs it locally.
- Xcode Cloud checks the files filter against the whole PR, so every push to a PR with iOS changes starts a run
  (seen on PR #66: a backlog-only push started run 2 and cancelled run 1). A push whose last commit says
  `[ci skip]` starts none; agents put it on commits that change no tested code (`backlog/`, docs, fastlane),
  and on every commit of a PR whose iOS changes are only Markdown. The filter matches folders only, so a package
  README would otherwise start a smoke run; an extension list instead (about 20 matchers to leave out 9 READMEs,
  and a new file type wouldn't start a run until someone adds it) was rejected.
- `cloud_tests` finds the run that covers the pushed HEAD: a run of HEAD, or of an ancestor with nothing
  test-relevant since (the `[ci skip]` commits). A run replaced by a newer build sends it to the newer run. It waits up to 3 min for the push to start one, then
  starts one for the branch's open PR (`POST /v1/ciBuildRuns`); without an open PR it stops and says to open the
  draft. No affected tests: no cloud run at all. It polls once a minute without the xcodebuild lock, downloads the
  result bundle to `fastlane/test_output/cloud/<run>/` and prints failing tests. What a finished run means:

  | Run (`completionStatus`, `cancelReason`) | Lane |
  |---|---|
  | `SUCCEEDED` | passes |
  | `FAILED` | prints failing tests and errors, fails; no local run (it would fail the same way) |
  | `CANCELED`, `AUTOMATICALLY_BY_NEWER_BUILD` | follows the newer run if HEAD moved, otherwise runs locally |
  | `CANCELED`, `MANUALLY_BY_USER` | runs locally |
  | `CANCELED`, no reason (usage limit or another Apple-side cancel) | prints the issue messages ("usage limit" when they say so), runs locally |
  | `ERRORED`, `SKIPPED`, unknown | runs locally |
  | API 5xx or unreachable, rate limit for 10 tries, no result in `timeout_minutes` (90) | runs locally |
  | API 401/403, unknown product or workflow, missing key | fails with the fix; no local run |

  "Runs locally" is `affected_tests run:true`: the same selection, under the lock. Nothing else ever passes.
  `local:true`, or `ET_CLOUD_TESTS=off` for the whole machine, skips the cloud; `fallback:false` never runs locally.
- `fastlane cloud_status` lists the product's runs from every worktree and PR in one place (queued and running
  first, then recent ones, with elapsed time or duration, PR, branch and commit); it reads only and starts nothing.
  App Store Connect (Xcode Cloud → Builds) and Xcode's Report navigator show the same runs.
- No usage tracking of our own. The App Store Connect API has no endpoint for used or remaining compute hours, and
  no cancel reason for the usage limit, so the lane decides from the run's status alone.
- Cloud test runs never reach the real Firebase project: the Firebase config isn't in git (ADR 0070), so the Debug
  build has none and Firebase is never configured. (Until 2026-12-16 `ci_post_clone.sh` wrote a stand-in plist.)
- Full suites still run before TestFlight: `fastlane beta` runs `ui_test_all` locally. No scheduled cloud run.

**Workflow "PR Tests"** (created by hand in Xcode or App Store Connect → Xcode Cloud; `cloud_tests` finds it by
name, `ET_XCODE_CLOUD_WORKFLOW` / `ET_XCODE_CLOUD_PRODUCT` override):

| Setting | Value |
|---|---|
| Start condition | Pull Request Changes only, source branch any, target branch `main`; auto-cancel builds: on. No Branch Changes condition (Xcode requires one while it's the only condition; delete it once the PR condition exists) |
| Files and folders | start if any file matches: `shared/Packages` (**add by hand before KEEP-141 merges `skip`**, ADR 0087; without it a PR that only changes shared packages starts no run), `ios/Packages`, `ios/Keep`, `ios/Keep.xcodeproj`, `ios/Keep.xcworkspace`, `ios/KeepTests`, `ios/KeepUITests`, `ios/ci_scripts`, `ios/scripts` |
| Manual start | pull requests from any branch into `main` (`manualPullRequestStartCondition`; the lane starts runs through the API). Manual branch runs aren't allowed: Xcode Cloud refuses a branch that no start condition covers |
| Environment | Xcode: latest release; macOS: latest; clean build: off |
| Action | Test: workspace `ios/Keep.xcworkspace`, scheme `Keep`, test plan `CI`, destination iPhone 17 simulator (latest iOS) |
| Post-actions | none |

Repository access goes through Xcode Cloud's GitHub app (granted once during onboarding). The API key in
`APP_STORE_CONNECT_API_KEY_*` needs the App Manager or Admin role.

**Cloud vs local:**
- No `app-console.log` (the simulator's unified log stream) in the cloud. Per-test app logs still exist: without
  `ET_APP_LOG_DIR`, `BaseUITest` writes them to a temporary folder and attaches the log of a failed test to the
  `.xcresult`.
- No Firebase config (above); analytics are off in UI tests either way (`-disableAnalytics`).
- Cloud runs build on Apple's machines and may reuse build data cached from earlier runs (clean build: off); the
  local lanes build incrementally. A full run (every unit target and UI suite) took 108 min on PR #66 (run 3); 43–50 min since the UI suites run in parallel (ADR 0056).
- Tests run on a different machine than the build, **without the source checkout** (`/Volumes/workspace/repository`
  is missing there). A test that reads a repo file through `#filePath` skips when the file isn't there
  (`ColorTokenTests` reads `design/tokens.json`, `IconSearchTests` the golden queries, `IconSuggesterTests`
  SQLiteStore's seed files); they still run locally, and `ci_post_clone.sh` validates the icon data.
- The test machines are virtual: `ContinuousUptimeClockTests.testIncludesTimeAsleep` skips there, because the
  continuous and uptime clocks come from different sources under a hypervisor and drift apart.

**Why:** parallel worktrees keep the 8-core Mac near 100% CPU and queue on the xcodebuild lock. The heaviest runs
(the affected unit and UI tests of a finished task) move to Apple's machines, where several PRs run side by side.
A full unit + UI run on every push would need about 55–60 compute hours a month at November 2026's pace (47 PRs)
against the 25 included (measured: a full run is 108 min); a one-feature PR with selection runs a fraction of it.

**Rejected alternatives:**
- *Full suite on every PR push:* more than twice the included hours.
- *Transitive dependents:* a Core change would run nearly everything; the app build still compiles every package,
  so compile breaks two levels down are caught anyway.
- *A scheduled full run (weekly or nightly on `main`):* 5–20+ hours a month; `beta` already runs every UI test.
- *Tracking usage ourselves, or the private App Store Connect web API for remaining hours:* the official API has
  no usage endpoint; the private one needs an Apple ID session and can break without notice.
- *Cloud runs on task-branch pushes before any PR (Branch Changes condition):* Xcode Cloud allows manual branch
  runs only for branches a start condition covers, and that condition would also start a run on every push;
  opening the PR then tests the same commit again. A PR opened once all phases are done gives one run per push.
- *Two test actions (unit plan + UI plan):* each action builds on its own, two clean builds per run.
- *Local only:* the CPU contention this task removes.
- *GitHub Actions macOS runners:* billed minutes on a private repo at a 10× macOS multiplier; reconsider when
  Android CI is needed.
- *Self-hosted runner:* the same Mac, or another one to maintain.
- *Cloud tests on every agent iteration:* each run needs a push and a clean build (10–20+ min) and costs hours.

**Consequence:**
- A new UI suite goes into `UITests.xctestplan`, `CI.xctestplan` and `scripts/ui_test_map.json`; a new package with
  `Tests/` into the workspace, `UnitTests.xctestplan` and `CI.xctestplan`. `test_selection.py check` names what's
  missing.
- Each push to an open PR that touches `ios/` costs a cloud run: push when the targeted local checks pass, not per
  commit (`../../AGENTS.md`).
- A regression in a package two levels away from the change, or on a screen whose suite isn't mapped to the
  changed package, can pass the PR check; `beta`'s full UI run catches it before TestFlight.
- When the month's hours run out, runs get cancelled within seconds and every session falls back to local tests
  under the lock, as before this ADR.

**Update (2026-12-11, KEEP-171):** the cloud selection is unchanged, but its local fallback now follows
ADR 0063: it compiles the UI test target, runs the affected unit tests, and runs UI tests only when the
changed files identify exactly one edited-feature suite. It does not add the smoke suite or dependents'
suites. With no single feature suite, or when several would be needed, it fails before UI tests and tells
the agent to ask the user. `affected_tests run:true` uses the same narrow local rule.
