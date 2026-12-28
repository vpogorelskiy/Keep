# 0075. Skip-specific work goes to a `skip` integration branch until the Android app is ready (2026-12-20)

Status: Accepted (KEEP-124). Temporary: ends with KEEP-141. Amended twice on 2026-12-23 and on 2026-12-28 (below).

**Decision:**
- A long-lived `skip` branch, cut from `main`, takes the Skip-specific work of the Android plan (milestone m-8).
  Platform-neutral work keeps going to `main`. The rules are in the root `AGENTS.md` → The `skip` branch.
- A task's base is its label: `skip-branch` means `skip`, everything else `main`
  (`scripts/task_base_branch.py`). The task hook (`check_backlog_task.py`) blocks a PR whose base doesn't fit.
- `scripts/sync_skip.py` merges `origin/main` into `origin/skip` in its own worktree, builds the iOS app and
  pushes only when the build passes, without `--force`. Agents may run it without asking: it is the one push to
  `skip` outside a task's PR that needs no go-ahead. A conflict or a failed build is resolved with the user.
- `backlog` in the planning checkout doesn't see a status set only on `skip` (checked with 1.55.3, with
  `check_active_branches: true`). So after a PR is merged into `skip`, `/merge-pr` copies what it changed under
  `backlog/` to `main` and pushes (`scripts/backlog_to_main.py`).
- No CI on `skip`: "PR Tests" stays limited to PRs into `main` (ADR 0054). Tests of a `skip` PR run locally.

**Why:** the spike's changes (the skipstone plugin, `skip.yml`, Android builds of Automerge and GRDB,
`android/`) shouldn't reach `main` before the go/no-go of KEEP-113, while iOS work and the refactors Android
also needs continue there.

**Rejected alternatives:**
- *Everything on `main`, behind platform conditions:* a no-go would leave dependencies and build settings to
  take out of the iOS app again, and each spike step would risk the release being polished.
- *A fork or a separate repository for the spike:* the shared packages are the point; they would drift apart.
- *Rebasing `skip` onto `main`:* task branches are cut from `skip`, and each rebase would rewrite their base.
- *A scheduled or CI sync:* the sync ends in a push after an iOS build and, on a conflict, in a decision. It runs
  where the person who decides is: before a `skip` task starts, and by hand at least weekly.
- *Status of `skip` tasks only on `skip`, dependency checks reading `origin/skip`:* the board and `task list` on
  `main` would stay wrong until KEEP-141, and tasks on `main` depend on `skip` tasks (KEEP-113 on KEEP-130..132).
- *Setting such a task to Done by hand on `main`:* easy to forget, and follow-up tasks created on the branch
  would stay invisible.

- *`skip` as a second target branch of "PR Tests":* left out for now (the user's call, 2026-12-20): Xcode Cloud
  had started no run for any PR of this repository.

**Consequence:**
- A `skip` task starts only after its task file and its dependencies are on `origin/main` and `skip` has them.
- A task on `main` that needs the code of a `skip` task waits for KEEP-141; `Done` doesn't mean merged into `main`.
- A test broken on `skip` shows up only when someone runs it; the sync catches build failures alone.
- KEEP-141 is the last task of milestone m-8. It merges `skip` into `main`, removes the label handling and the two scripts' reason to exist, and
  deletes the branch.

**Amendment (2026-12-23, KEEP-195):** KEEP-141 no longer follows the Android shell. It depends on every other
task of m-8, and all of them, the screens and platform features too, carry `skip-branch`.
- *Rejected: merging once the shell builds, with later Android tasks on `main`* (the original plan). It keeps the
  branch short-lived and conflicts small, but puts unfinished Android work into `main`.
- *Cost:* `skip` lives much longer and edits the same shared SwiftUI views as iOS features. The weekly sync is
  what keeps the conflicts small, and `skip` still has no CI.

**Amendment (2026-12-23, KEEP-197):** there is no regular sync any more; `scripts/sync_skip.py` runs when the user
asks, and for KEEP-141. This replaces "before a `skip` task starts and at least weekly" above. Until KEEP-141 the
nightly TestFlight build comes from `skip` (ADR 0055), and a nightly failure is fixed there.
- *Rejected: keeping the weekly sync* (the user's call).
- *Rejected: the nightly staying on `main`.* `skip` has no CI, so the nightly is its only scheduled full test run.
- *Cost:* work merged into `main`, a version bump included, isn't in the nightly until a sync; differences pile up,
  so a later sync and KEEP-141 get more conflicts.

**Amendment (2026-12-28, KEEP-139):** `skip` has CI for Android. GitHub Actions builds the shared packages for Android and
runs their tests on PRs into `skip` and on pushes to it (ADR 0083). The iOS tests of a `skip` PR still run locally.
