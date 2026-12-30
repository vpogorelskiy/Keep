---
name: backlog-task
description: Lifecycle of a Backlog.md task in Keep (KEEP-<n>): pick or create it, start it, keep the plan and notes in the task, check acceptance criteria, write the final summary, open the PR. Use whenever you start, plan, work on, finish or open a PR for any change in this repo, when the user names a KEEP- id, or when you would otherwise write a plan file.
---

# Backlog task lifecycle

The backlog lives in `backlog/` (Backlog.md, ADR `ios/doc/decisions/0023`). Every change belongs to one task:
**one task = one Orca workspace = one branch `KEEP-<n>-<Short-Topic>` = one PR.**
Two exceptions to "off `main`", both in the branch's start and in its PR's base:
- A task labelled `skip-branch` (Skip-specific work) uses `skip` (The `skip` branch, below).
- A fix for an iOS version in App Review starts from `release/ios-<x.y.z>` and its PR targets that branch
  (ADR `ios/doc/decisions/0068`, step Work 2).

Use the `backlog` MCP server (`task_view`, `task_edit`, `task_create`, `task_list`, `task_search`, …). Without
MCP (Codex without the server, scripts), use the CLI: `backlog task view KEEP-12 --plain`,
`backlog task edit KEEP-12 …` (`--help` lists every flag). Never edit files in `backlog/` by hand. The MCP
resources `backlog://workflow/task-execution` and `backlog://workflow/task-finalization` (CLI:
`backlog instructions task-execution`) are the general rules; this skill adds the repo's own.

## Statuses

| Status | Meaning | Set by |
|---|---|---|
| To Do | Ready to pick up | Planning session on `main` |
| In Progress | A workspace is working on it | The agent, when work starts |
| In Review | Its PR is ready for review; its tests may still be running | The agent, after the last phase commit |
| Done | PR merged | `/merge-pr`, in the PR's last commit |

A status change on the task's own branch also moves its Orca workspace on the board (`onStatusChange` →
`scripts/backlog_orca_status.py`).

## 1. Find the task

- The branch name starts with the task ID (`KEEP-012-Accounts` → KEEP-012). Branches from before the backlog
  have no ID; their task lists the PR URL in its references.
- No task yet: ask whether to create one. New tasks get a description (goal, why, links to Penpot boards,
  ADRs, docs), testable acceptance criteria, `project` (`ios`, `android`, `web`, `shared`), labels,
  milestone and dependencies. Commit a new task file right away so its ID is reserved in other worktrees.
- Ideas that aren't scheduled are **drafts** (`task_create` with status `Draft` / `backlog draft create`).

## 2. Start

1. Read the task, its dependencies (all Done?) and linked docs (`backlog/docs/`, ADRs). For a `skip-branch`
   task, before the first commit: `git fetch origin skip`, then `git log --oneline origin/skip..HEAD` lists
   nothing (commits there mean the branch was cut from `main`: stop and ask), and `git merge --ff-only
   origin/skip`.
2. Set status **In Progress** and assign yourself (`@claude`, `@codex`).
3. Research, then write the plan into the task (`planSet` / `--plan`). **Plans live only in the task**,
   never in `doc/plans/`, `.claude/plans/` or `.claude/PRPs/` (this also applies to `/plan` and `/prp-plan`).
   Ask the user to approve the plan when the task makes a product or architectural decision.
   A plan that changes code has these two sections (a docs-only task writes "n/a"):
   - **Failure paths:** what can fail (I/O, decode, permissions, network, sync, cancellation, missing data),
     what the user sees then, and how it's logged or tracked (`Logger`, `trackError`). A failure that the
     design doesn't cover is a question for the user, not new error UI (`swift-correctness.md` → Ask,
     don't invent UI); record the answer in the plan.
   - **Tests per AC:** each acceptance criterion → the unit test, UI test, screenshot or check that proves
     it, error paths included.
4. Commit the task file alone: `git commit -m "KEEP-012: start" -- backlog/`.

## 3. Work

Phase by phase, then the PR, then the tests:

1. **After each phase:** build, run the unit tests of the packages the phase changed (and of those that import
   an API it changed), then commit. Locally, under the xcodebuild lock (`ios/AGENTS.md` → Definition of done).
2. **Right after the last phase commit,** open the PR **ready for review**, without asking: finish the task
   (step 4), push, then `gh pr create` (a draft that is already open: `gh pr ready`). A branch that started from
   `release/ios-<x.y.z>` (a review fix) opens it with `--base release/ios-<x.y.z>`; after it's merged, the user
   runs `/ios-release merge-back`. A `skip-branch` task opens it with `--base skip` (the hook blocks any other
   base, and `--base skip` for every other task). `lint`, `cloud_tests` and `affected_tests` diff against the
   PR's base, or the task's base while there's no PR. Add the PR URL to the task (`addReferences` / `--add-ref`).
   The commit at the head of the PR when it opens has no `[ci skip]`, or no test run starts.
3. **Run the required tests,** iOS and Android side by side, in the background. They're part of the
   implementation, never left for `/merge-pr`:
   - **iOS:** `fastlane cloud_tests` (up to ~60 min). It waits for the PR's Xcode Cloud run of the affected unit
     and UI tests and prints failing tests; when the cloud gives no result (a PR into `skip` or a release branch,
     a usage limit, an outage) it runs the same tests locally.
   - **Android** (PR into `skip`): wait for the PR's "Android" run on GitHub (`gh pr checks --watch`). No run
     starts when the PR changes nothing in the workflow's `paths`. A watch that stops on a network error says
     nothing about the run: check it again.
4. **Fix what they report,** test the fix locally (`test_package`, `ui_test_suite … test:…`,
   `android/scripts/build-packages.sh`), commit, push and run step 3 again. Every push to the open PR can start a
   run, so push a batch of fixes, not each one.
5. **While the PR is open, a commit that changes no tested code** (`backlog/`, docs, `ios/fastlane/`) gets
   `[ci skip]` in its message when it's the last one you push, so the push starts no run (both platforms check
   their file filter against the whole PR). Never put `[ci skip]` on a commit that changes app, package or test
   code, and don't push such a commit together with a `[ci skip]` commit on top: it skips the code's run too.
6. **A PR whose iOS changes are only Markdown** (package READMEs, `ios/doc/`): give every commit you push
   `[ci skip]` and don't run `cloud_tests`. The workflow's file filter matches folders, not file types, so a
   README in `ios/Packages/` or `shared/Packages/` would otherwise start a run that only re-tests unchanged code.
7. **Tell the user the PR is ready to merge** only when nothing is left to run: the iOS tests passed, the Android
   run of the last commit that changed tested code passed, everything is committed and pushed, the PR is
   mergeable and `check_backlog_task.py --require review` passes. `/merge-pr` relies on that and checks nothing.
   Until then, say what is still running.

- Check off an acceptance criterion as soon as it's verified (`acceptanceCriteriaCheck` / `--check-ac N`).
- Record deviations, decisions and findings with notes (`notesAppend` / `--append-notes`).
- Work outside the ACs: ask whether to widen this task or create a follow-up; don't do it silently.
- Task-file changes travel with the branch. Once a task is In Progress, only its branch edits it.

## The `skip` branch

What it is, what may go there and when it ends: root `AGENTS.md` → The `skip` branch (ADR
`ios/doc/decisions/0075`).

**Sync** (`main` into `skip`): only when the user asks, or in KEEP-141. There's no regular sync, and starting a
task doesn't run one. After a sync while you're on a `skip` task, `git merge origin/skip` into your branch.

```bash
python3 -I scripts/sync_skip.py            # from any checkout; builds the iOS app, so in the background
```

It merges `origin/main` into `origin/skip` in its own worktree, builds the app and pushes `skip` only when the
build passes. Once a sync is asked for, its push to `skip` needs no further go-ahead. On a conflict or a failed build it
keeps the worktree and names it: tell the user what conflicts or fails, resolve it with them there, commit
(the merge commit, or a fix on top), then run the script again. `--abort` drops the attempt. Never resolve a
conflict on your own and push it, and never rebase or force-push `skip`: task branches are cut from it.

## After a review

After `ios-review-pr` (or any review) on the task's changes:

1. Fix the findings, or record in the notes why one stays.
2. For each Critical/Important finding ask: **could lint or a rule line have caught it?** If yes, add it in
   this task: a SwiftLint custom rule in `ios/.swiftlint.yml` or a check in `ios/scripts/check_swift_style.py`
   (run it on the codebase and handle the existing hits), or a line in `.claude/rules/ios/swift-correctness.md`
   (or the rule the finding was about). If no, say "needs judgment".
3. Append one result line to the notes, in exactly this format, so the trend can be grepped across tasks
   (`grep -h '^Review ' backlog/tasks/*.md`):

   `Review <light|full|focus> <YYYY-MM-DD>: <n> Critical, <n> Important (<n> <category>, …), <n> Advisory; added: <rule/lint changes or none>`

   Categories: concurrency, state, silent-failure, test-gap, a11y, appearance, l10n, money, persistence,
   privacy, comments, project-rule, other. Example:
   `Review full 2026-11-20: 0 Critical, 3 Important (2 concurrency, 1 test-gap), 4 Advisory; added: lint onappear_task, rule line on load cancellation`

## 4. Finish (before the PR is marked ready)

1. Run the local part of the platform's definition of done (`ios/AGENTS.md`), then check the task's Definition of
   Done items (`definitionOfDoneCheck` / `--check-dod N`). An item that doesn't apply: check it and say why in
   the notes. The PR's test runs come after (step Work, 3).
2. All ACs checked; update the plan if the solution changed.
3. Write the final summary: what changed, why, how it was verified, follow-ups. Update it if the test runs lead
   to changes.
4. Set **In Review** and commit `backlog/`; then push and open the PR (step Work, 2).
   `python3 -I scripts/check_backlog_task.py --require review` must pass; Claude Code's hook blocks
   `gh pr ready` (and a non-draft `gh pr create`) on a `KEEP-` branch until it does.
5. Merging is `/merge-pr` (the user runs it, once you've said the PR is ready to merge): it sets Done, merges into
   the PR's base and cleans up the workspace. For a PR into `skip` it also copies the task's `backlog/` changes to
   `main`.

## Committing task files

Agents may commit changes under `backlog/` without being asked: on the task branch, and on `main` from the
planning checkout (task creation and refinement only). On the task branch they also commit code, push and
open the PR without asking (push once the task's local checks pass, not per commit). A requested, clean sync of `skip`
(`sync_skip.py`) needs no go-ahead either. Commits on `main` outside `backlog/`, any other push to another
branch, force-pushes and merging still need the user's go-ahead.
