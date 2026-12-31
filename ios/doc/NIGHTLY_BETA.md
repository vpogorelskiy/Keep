# Nightly TestFlight beta

Every night the dev Mac builds `origin/skip` (until KEEP-141 merges it, then `origin/main` again) and uploads it to TestFlight, but only when the app changed
since the last nightly upload. "What to Test" lists those changes. A unit or UI-test failure creates or
updates a backlog fix task and starts a plan-only Orca workspace; that task is the durable after-night
report. Design and rejected alternatives: ADR 0055 and ADR 0063.

Work merged into `main` isn't in the nightly until `main` is synced into `skip` (ADR 0075).

| Piece | Where |
|---|---|
| Lane | `bundle exec fastlane nightly_beta` (`ios/fastlane/Fastfile`) |
| Wrapper launchd runs | `ios/scripts/nightly/nightly_beta.sh` |
| launchd agent | `~/Library/LaunchAgents/com.vpogorelskiy.keep.nightly.plist`, made from `ios/scripts/nightly/com.vpogorelskiy.keep.nightly.plist.template` |
| Nightly worktree | `~/Developer/keep-nightly`, detached on `origin/skip`. Don't work in it |
| Logs | `~/Library/Logs/KeepNightly/<YYYY-MM-DD-HHMM>.log` (newest 30 kept), launchd's own output in `launchd.out` |
| Last run | `~/Library/Logs/KeepNightly/last-run.json` (result, step, summary, fix task, log, timings) |
| Failure report | A `nightly-fix` backlog task on `main` (label `skip-branch`), plus an Orca workspace from `skip` whose agent plans and waits for approval |
| Marker | Annotated tags `nightly/keep-<version>-<build>` on origin |

## What a run does

1. The wrapper:
   - exits quietly if paused, then records the power source from `pmset -g batt`;
   - on battery, skips the run, tags nothing, and records `skipped: on battery` in the dated log and
     `last-run.json`; on AC, continues with `caffeinate -s -i` so the system doesn't idle-sleep;
   - checks the installed launchd plist with `install_nightly.sh --check`; a stale plist is a warning,
     not a failed run;
   - checks the API key (except for `--dry-run`), runs `git fetch origin --tags`, checks that the worktree
     is clean, then checks out a detached `origin/skip`. Before the check and after the checkout it removes
     merged private icons left by a switch between `main` and `skip` (below);
   - runs `bundle install` if gems are missing.
2. `fastlane nightly_beta`:
   - Finds the newest `nightly/*` tag in HEAD's history and the non-merge commits since it that touch
     `ios/` (except `ios/doc/`) or `shared/`. With none, it stops successfully: no tests, no build.
   - Writes "What to Test": the `KEEP-<n>` tasks with their backlog titles, other commit subjects, and the range.
   - Runs the full suites locally: `test_all` (every unit test), then `ui_test_all` (every UI suite). The UI
     run still happens when unit tests fail. Not the affected selection or Xcode Cloud (ADR 0054), see
     ADR 0055. Then it reserves the next build number (ADR 0043), archives Beta, uploads it, and waits for
     processing. The internal group "Close circle" gets the build through its automatic distribution; the
     lane doesn't assign it.
   - On a unit or UI-test failure, collects the failing tests from the result bundles and creates or
     updates one `nightly-fix` backlog task. The task contains the failures and messages, nightly log,
     `test_output/unit/` and `test_output/ui/` paths, tested commit and `<nightly tag>..<sha>` range. An open
     task covering the same tests gets a dated recurrence note instead of a duplicate. The task is committed
     and pushed to `main` from a temporary worktree of `origin/main`, removed afterwards, so the nightly
     worktree stays on the tested commit, clean, also when a step fails. Then a new Orca workspace from `origin/skip` starts a Claude agent with instructions
     to take the task file from `main`, research,
     write the plan in the task, and wait for the user's approval before changing code.
   - Tags HEAD `nightly/keep-<version>-<build>` and pushes the tag only after a fully successful run.
3. The fix task is the durable report the user sees after the night. When a fix task is created or updated,
  the wrapper posts no second notification: the task is the report. If the fix-task step fails, or the
   failure is outside the test stages, it posts a best-effort "Keep nightly beta failed" notification with
   the step and log path; a dark-wake notification can be missed, so the log remains the fallback. There is
   no morning-report agent. An upload or a night without changes shows no notification because TestFlight
   announces new builds itself. A battery skip is recorded in `last-run.json` and the log.

### Merged icons of the other branch

`scripts/merge_icons.py` copies the private icons into the Icons package, which is in `ios/Packages/` on
`main` and in `shared/` on `skip`, and each branch ignores only its own copies. After a switch the other
copies show up as untracked files. The wrapper deletes an untracked file in those two icon folders only when
`~/.config/keep/icons` holds the very same file. A file that differs (an icon replaced there since the merge)
stays, and the run stops with "local changes".

## Install (once per Mac)

Prerequisites:
- Signing for the Beta app already works here, i.e. `fastlane beta` succeeds.
- `APP_STORE_CONNECT_API_KEY_KEY_ID`, `…_ISSUER_ID` and `…_KEY_FILEPATH` (the `.p8` file) are exported
  in `~/.zshenv`, or in `~/.config/keep/nightly.env`.
- `backlog` is on PATH (`/opt/homebrew/bin`), and Orca is installed. The wrapper adds
  `/Applications/Orca.app/Contents/Resources/bin` to PATH and starts Orca with `orca open` when needed.

From a checkout of `skip` or a branch cut from it (`main`'s copy of the installer would set the job to `main`):

```bash
ios/scripts/nightly/install_nightly.sh            # optional: --time 03:00 --path ~/Developer/keep-nightly
```

This creates the nightly worktree on `origin/skip` (or moves an existing, clean one there), writes and
loads the launchd agent, and prints the remaining steps. If only the pre-rename `~/Developer/wage-nightly`
exists, it cleans that worktree's simulator and moves it to `~/Developer/keep-nightly`. Check the
installed plist without changing it with `install_nightly.sh --check --path ~/Developer/keep-nightly`.

```bash
sudo pmset repeat wakeorpoweron MTWRFSU 02:55:00   # wake 5 minutes before the run (admin)
cd ~/Developer/keep-nightly/ios && bundle install
bundle exec fastlane nightly_beta bootstrap:true   # first tag, see below
launchctl kickstart gui/$(id -u)/com.vpogorelskiy.keep.nightly   # one run now, to check
```

Allow notifications from "Script Editor" in System Settings › Notifications. The wrapper posts through
`osascript`, and macOS lists those notifications under that name.

Keep the user logged in: the login keychain with the signing identity must be unlocked. A locked screen
is fine. Keep the Mac on AC power with the lid open: `caffeinate -s` prevents system sleep on power, but
macOS can still sleep a closed laptop, and the wrapper deliberately skips a battery run. A Mac that's shut
down misses the night; a sleeping Mac is woken by `pmset`, and launchd starts a missed run at the next wake.

## Bootstrap tag

The nightly diffs against the last `nightly/*` tag. Without one, the lane fails and points here.
`nightly_beta bootstrap:true` tags the worktree's HEAD as `nightly/keep-<version>-<latest TestFlight build>`
and pushes the tag without building. The first nightly then lists only changes merged after it.

To start from an older commit instead, so the first notes cover more, add `commit:<sha or ref>`:

```bash
bundle exec fastlane nightly_beta bootstrap:true commit:<commit>
```

## Check without uploading

```bash
~/Developer/keep-nightly/ios/scripts/nightly/nightly_beta.sh --dry-run
# or, without the wrapper's power/worktree checks:
cd ~/Developer/keep-nightly/ios && bundle exec fastlane nightly_beta dry_run:true
```

The wrapper form checks the installed plist, power source and worktree, then prints the base tag and the
"What to Test" text and stops before the tests. It doesn't need the App Store Connect API key. The direct
lane form also works in a dev worktree, since it doesn't need a clean tree.

## Logs

```bash
ls -t ~/Library/Logs/KeepNightly/ | head            # newest first
grep -E 'FAILED|No app changes|Uploaded build|Fix task:' ~/Library/Logs/KeepNightly/*.log
cat ~/Library/Logs/KeepNightly/last-run.json
launchctl print gui/$(id -u)/com.vpogorelskiy.keep.nightly | grep -E 'state|last exit'
```

The fastlane test and build logs are in `~/Developer/keep-nightly/ios/fastlane/test_output/`, as in any
worktree: `logs/unit-tests.log` (`test_all`), the UI results under `ui/`, and xcodebuild's full archive output in
`logs/gym/` (the nightly log only has the formatted lines, which can leave out why an archive failed).

## Pause, resume, uninstall

```bash
mkdir -p ~/.config/keep && touch ~/.config/keep/nightly.paused   # pause: runs exit at once
rm ~/.config/keep/nightly.paused                                 # resume
ios/scripts/nightly/install_nightly.sh --uninstall               # remove the agent (the worktree stays)
sudo pmset repeat cancel                                         # drop the wake schedule
```

## After a failure

Nothing is tagged, so the next night retries with all pending changes. Fix the cause, or run the job at
once with `launchctl kickstart …`.

| Notification says | Do |
|---|---|
| `… isn't set` / `Can't read the API key file` | Fix `~/.zshenv` or `~/.config/keep/nightly.env` |
| `The nightly worktree has local changes` | `git -C ~/Developer/keep-nightly status --untracked-files=all`, then discard the changes there |
| `unit tests failed` / `UI tests failed` / `unit tests and UI tests failed` | Open the `nightly-fix` task named in the status line. A new one has an Orca workspace whose agent is planning only; approve its plan before it changes code. Logs and result bundles are in the worktree's `fastlane/test_output/` |
| `fix task: <step> failed` | Read the dated log. If it names a `KEEP-<n>` on `main`, start that task by hand; otherwise the backlog task wasn't created or pushed. The nightly still exits failed and tags nothing |
| `skipped: on battery` | Plug in AC power and keep the lid open. The skip is in `last-run.json` and the dated log; the next night retries all pending changes |
| `plist out of date` | Re-run `ios/scripts/nightly/install_nightly.sh --time <HH:MM>`; the run continued with a warning |
| `build and upload failed` | Signing or App Store Connect: read the log. A reserved build number stays unused, which is fine |
| `tagging (build N is uploaded …) failed` | The build is in TestFlight but the tag isn't on origin. Push it: `git -C ~/Developer/keep-nightly push origin refs/tags/nightly/keep-<version>-<N>` (if it's missing, create it first on the commit from the log's `Target:` line) |
| `No nightly/* tag in HEAD's history` | Bootstrap, see above |

Manual `fastlane beta` uploads don't touch the nightly tags, so a manual upload doesn't change what the
next nightly lists.
