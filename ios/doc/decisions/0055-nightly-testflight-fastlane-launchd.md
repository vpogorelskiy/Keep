# 0055. Nightly TestFlight builds: fastlane + launchd on the dev Mac, from a worktree on origin/main, marked by git tags (2026-12-01)

Status: Accepted (KEEP-083); updated by KEEP-171 (2026-12-11), KEEP-197 (2026-12-23) and KEEP-206 (2026-12-31, below)

**Decision:**
- Every night at 03:00, a launchd agent (`com.vpogorelskiy.keep.nightly`) on the dev Mac runs
  `ios/scripts/nightly/nightly_beta.sh`. The wrapper moves a **dedicated persistent worktree**
  (`~/Developer/keep-nightly`) to a fresh detached `origin/main`, then runs
  `bundle exec fastlane nightly_beta` there. Testers get whatever has been merged.
- **Change marker: an annotated git tag** `nightly/keep-<marketing version>-<build>` on each commit a nightly
  run uploaded, pushed to origin. The next run diffs `HEAD` against the newest `nightly/*` tag in its
  history (`git describe --match`). Nothing is committed; only tags are pushed. The first tag comes from
  `nightly_beta bootstrap:true`, which tags HEAD with the latest TestFlight build number and doesn't build.
- **Changes** are the non-merge commits since that tag that touch `ios/`, except `ios/doc/`. When there
  are none, the lane exits successfully before any test or build. When there are some, it runs the
  **full suites locally**: `test_all` (`UnitTests.xctestplan`, ADR 0052) and `ui_test_all` (`UITests.xctestplan`),
  under the machine-wide xcodebuild lock. Then it reserves a build number (ADR 0043), archives and uploads like `beta`,
  waits for processing (a build that fails processing isn't tagged), and only then tags and pushes. It doesn't
  assign the internal group: "Close circle" has automatic distribution, gets every build by itself, and App Store
  Connect refuses an explicit assignment ("Cannot add internal group to a build"). Any failure
  tags nothing, so the next night retries with all pending changes.
- **What to Test** is generated: each `KEEP-<n>` the commits name, with its backlog task title, then the
  subjects of commits without a task id, then `<sha> · <tag>..<sha> · <n> app commits`. It's trimmed to
  TestFlight's 4000 characters ("… and N more").
- Manual `fastlane beta` shares the archive-and-upload helper and the build-number source, but never
  reads or moves `nightly/*` tags and sends only a hand-written changelog. A manual upload in between
  doesn't shorten the next nightly's notes.
- Unattended signing: when `APP_STORE_CONNECT_API_KEY_*` is set, the export gets
  `-authenticationKeyPath/-ID/-IssuerID` next to `-allowProvisioningUpdates`, so no Xcode account login
  is needed. The user stays logged in, so the login keychain with the signing identity is unlocked.
- The wrapper sends a macOS notification on **failure only**; TestFlight already announces new builds.
  It also logs to `~/Library/Logs/KeepNightly/` (30 dated logs), runs fastlane through `bundle exec`
  with the pinned `ios/Gemfile`, keeps the Mac awake with `caffeinate -i`, and can be paused with
  `~/.config/keep/nightly.paused`.

**Why:** Testers should get every merged change without anyone remembering to run `beta`, and without an
upload on nights when the app didn't change. Signing, the Beta flags (`BETA_SWIFT_CONDITIONS`) and the
build-number reservation already work in fastlane on this Mac, so the nightly reuses them instead of
rebuilding that setup elsewhere. There's no Keep server and no CI (product principles), so the cheapest
reliable runner is the dev Mac.

**Rejected alternatives:**
- *Only the affected tests, or the Xcode Cloud run (ADR 0054):* PRs already ran those before merging. The
  nightly is the one place where everything is tested together on the merged result, right before it goes to
  testers, and on a schedule where the run time (about 1.5 h for unit and UI tests) costs nothing. It also
  uses no Xcode Cloud compute hours.
- *Branch and flow:*
  - *The repo-root planning checkout on `main`:* it's the planning desk and often dirty or mid-edit.
    The clean-tree check would skip nights, and a run could touch files being edited.
  - *A promotion branch (`beta`) fast-forwarded by hand:* more control over what reaches testers, but
    it's a manual step, and when it's forgotten nothing is built. A tester build that's bad can be
    expired in TestFlight instead.
  - *A fresh clone every night:* the cleanest state, but every run is a cold build (Firebase, Automerge)
    plus an SPM fetch, so it's the slowest and most network-dependent option.
- *Xcode Cloud:* it builds per merge rather than nightly. The Beta flags come from the fastlane command
  line, and Beta's signing is manual, so both would have to be rebuilt there. Scheduled builds can't skip
  nights when nothing changed.
- *GitHub Actions scheduled runs:* need a match/certificate setup in CI, and macOS minutes cost 10× Linux.
- *Change marker in a local state file:* it's lost with the checkout, and other machines can't see it.
- *Change marker from TestFlight's latest build:* TestFlight knows the build number, not the commit, and
  manual uploads would move it.
- *Notifications from a fastlane `error do` block:* they miss failures before the lane starts (fetch,
  Bundler, a missing API key), so the wrapper notifies from the exit code instead.

**Consequence:**
- The nightly depends on the dev Mac being on, logged in and on power. `pmset repeat wakeorpoweron`
  wakes it 5 minutes before the run, and launchd runs a missed job at the next wake.
- `nightly/*` tags are the record of which commit each nightly build came from. Deleting one makes the
  next nightly list more changes; it never breaks anything.
- The worktree `~/Developer/keep-nightly` belongs to the nightly. Local changes there stop the runs
  until it's clean again. It gets its own simulator (`ET-keep-nightly`) and takes the machine-wide
  xcodebuild lock like any worktree.
- Runbook: `ios/doc/NIGHTLY_BETA.md`.

**Update (2026-12-11, KEEP-171):**
- The wrapper checks `pmset -g batt` before doing any work. On battery it skips, tags nothing, and records
  `skipped: on battery` in the dated log and `~/Library/Logs/KeepNightly/last-run.json`. On AC it uses
  `caffeinate -s -i`; the lid must stay open because macOS can still sleep a closed laptop.
- The wrapper defaults to its own worktree, adds Orca's CLI directory to PATH, and warns when
  `install_nightly.sh --check` finds a stale launchd plist. The installer can move the pre-rename
  `wage-nightly` worktree to `keep-nightly` after cleaning its simulator.
- `test_all` and `ui_test_all` still run in full. A unit failure no longer stops the lane before the UI
  suite: both stages run, and one combined fix task covers both when both fail.
- A unit or UI-test failure creates or updates a backlog task labelled `nightly-fix`. It contains the
  failing tests and messages, nightly log, result paths, tested commit and commit range. An open task that
  names any of the same tests gets a dated recurrence note instead of a duplicate. The task is committed
  and pushed to `main`; a push rejection gets one fetch/rebase/retry.
- For a new task, the nightly ensures Orca is running and creates an independent workspace on
  `origin/main` with a Claude agent. The prompt says to research, write the plan in the task, and wait for
  the user's approval before changing code. An existing task is updated without starting another workspace.
- The fix task is the durable after-night report and the only report when it is created or updated. The
  wrapper posts a best-effort macOS notification only when the fix-task step fails or the failure is outside
  the test stages. Success stays silent because TestFlight announces it. A battery skip is recorded in
  `last-run.json` and the log. There is no morning-report launchd agent.
- If backlog, git or Orca fails, the step is logged as `Fix task: <step> failed: <reason>`, the wrapper's
  status names the step, and the nightly still exits non-zero and tags nothing. If the task reached
  `main` but Orca failed, the status names the task to start by hand.

**Rejected alternatives added in this update:**
- *Morning-report launchd agent or notification-only reporting:* a 01:00 notification can be missed in a
  dark wake, and a second scheduled reporter adds another agent to maintain. The fix task is the report.
- *Run on battery with only `caffeinate -i`:* the 2026-12-08 run took ten hours because the laptop slept
  between dark wakes. Skipping is explicit and retries the next night.
- *Stop before UI tests after a unit failure:* it hides independent UI regressions and delays the full
  picture needed for one useful fix task.

**Update (2026-12-23, KEEP-197), until KEEP-141:** the nightly builds `origin/skip` instead of `origin/main`
(wrapper and installer). A fix task is still committed to `main`'s backlog, but carries `skip-branch` in milestone
m-8, its workspace starts from `origin/skip` and its PR goes into `skip`. KEEP-141 points all of it back at `main`.
- *Why:* the user's call; the builds to try are the ones with the Android work (ADR 0075).
- *Rejected: two nightlies, one per branch:* two full test runs a night and two sets of TestFlight builds.

**Update (2026-12-31, KEEP-206):** the nightly worktree is never switched by the fix-task step: the task is
committed and pushed from a temporary worktree of `origin/main`. Before, the step checked out `origin/main`
in place, so the next night launchd ran `main`'s copy of the wrapper and built `main`. The wrapper also
removes untracked merged icons that are identical to those in `~/.config/keep/icons`.
- *Rejected: checking `skip` out again after the push:* a killed or failed step can leave the worktree on
  `main`, which is the worktree the next run starts from.
- *Rejected: `git clean` of the icon folders, or ignoring both layouts on both branches:* the first deletes
  files the merge didn't write; the second needs a change on `main` too and hides leftovers.
