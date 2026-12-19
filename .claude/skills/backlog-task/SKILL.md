---
name: backlog-task
description: Lifecycle of a Backlog.md task in Keep (KEEP-<n>): pick or create it, start it, keep the plan and notes in the task, check acceptance criteria, write the final summary, open the PR. Use whenever you start, plan, work on, finish or open a PR for any change in this repo, when the user names a KEEP- id, or when you would otherwise write a plan file.
---

# Backlog task lifecycle

The backlog lives in `backlog/` (Backlog.md, ADR `ios/doc/decisions/0023`). Every change belongs to one task:
**one task = one Orca workspace = one branch `KEEP-<n>-<Short-Topic>` = one PR.**
A fix for an iOS version in App Review is the exception to "off `main`": its branch starts from
`release/ios-<x.y.z>` and its PR targets that branch (ADR `ios/doc/decisions/0068`, step Work 2).

Use the `backlog` MCP server (`task_view`, `task_edit`, `task_create`, `task_list`, `task_search`, …). Without
MCP (Codex without the server, scripts), use the CLI: `backlog task view KEEP-12 --plain`,
`backlog task edit KEEP-12 …` (`--help` lists every flag). Never edit files in `backlog/` by hand. The MCP
resources `backlog://workflow/task-execution` and `backlog://workflow/task-finalization` (CLI:
`backlog instructions task-execution`) are the general rules; this skill adds the repo's own.

## Statuses

| Status | Meaning | Set by |
|---|---|---|
| To Do | Ready to pick up | Planning session on `main` |
| In Progress | A workspace is working on it (its PR may be open as a draft) | The agent, when work starts |
| In Review | Its PR is ready for review | The agent, when it marks the PR ready |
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

1. Read the task, its dependencies (all Done?) and linked docs (`backlog/docs/`, ADRs).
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

Phase by phase, then the PR and the cloud tests (iOS, ADR 0054):

1. **After each phase:** build, run the unit tests of the packages the phase changed (and of those that import
   an API it changed), then commit. Locally, under the xcodebuild lock (`ios/AGENTS.md` → Definition of done).
2. **When every phase is implemented:** lint, push the branch and open a **draft** PR without asking:
   `gh pr create --draft` (the hook allows it once the task is In Progress and has a plan). A branch that
   started from `release/ios-<x.y.z>` (a review fix) opens it with `--base release/ios-<x.y.z>`; after it's merged,
   the user runs `/ios-release merge-back`. `cloud_tests` and `affected_tests` diff against the PR's base. Add the PR URL to
   the task (`addReferences` / `--add-ref`). Opening the PR starts its Xcode Cloud run (not for a PR into a release
   branch: `cloud_tests` runs its tests locally, ADR 0068).
3. **Run `fastlane cloud_tests`** (in the background, up to ~60 min). It waits for the PR's run of the affected
   unit and UI tests and prints failing tests; when the cloud gives no result (usage limit, outage) it runs the
   same tests locally.
4. **Fix what it reports**, test the fix locally (`test_package`, `ui_test_suite … test:…`), commit, push and run
   `cloud_tests` again. Every push to the open PR starts a cloud run (Xcode Cloud checks its file filter against
   the whole PR), so push a batch of fixes, not each one.
5. **While the PR is open, a commit that changes no tested code** (`backlog/`, docs, `ios/fastlane/`) gets
   `[ci skip]` in its message when it's the last one you push, so the push starts no cloud run. `cloud_tests` then
   reuses the run of the last tested commit. Never put `[ci skip]` on a commit that changes app, package or
   test code.
6. **A PR whose iOS changes are only Markdown** (package READMEs, `ios/doc/`): give every commit you push
   `[ci skip]` and don't run `cloud_tests`. The workflow's file filter matches folders, not file types, so a
   README in `ios/Packages/` would otherwise start a run that only re-tests unchanged code.

- Check off an acceptance criterion as soon as it's verified (`acceptanceCriteriaCheck` / `--check-ac N`).
- Record deviations, decisions and findings with notes (`notesAppend` / `--append-notes`).
- Work outside the ACs: ask whether to widen this task or create a follow-up; don't do it silently.
- Task-file changes travel with the branch. Once a task is In Progress, only its branch edits it.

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

## 4. Finish (mark the PR ready for review)

1. Run the platform's definition of done (`ios/AGENTS.md`; for iOS it includes a passing `cloud_tests`), then
   check the task's Definition of Done items (`definitionOfDoneCheck` / `--check-dod N`). An item that doesn't
   apply: check it and say why in the notes.
2. All ACs checked; update the plan if the solution changed.
3. Write the final summary: what changed, why, how it was verified, follow-ups.
4. Set **In Review**, commit `backlog/` and push, then mark the PR ready: `gh pr ready` (no need to wait for the
   user to ask). `python3 -I scripts/check_backlog_task.py --require review` must pass; Claude Code's hook blocks
   `gh pr ready` (and a non-draft `gh pr create`) on a `KEEP-` branch until it does. A task without iOS changes
   may skip the draft and open the PR here directly. The In Review commit changes only `backlog/`: give it
   `[ci skip]` (step Work, 5).
5. Merging is `/merge-pr` (the user runs it): it sets Done, merges and cleans up the workspace.

## Committing task files

Agents may commit changes under `backlog/` without being asked: on the task branch, and on `main` from the
planning checkout (task creation and refinement only). On the task branch they also commit code, push and
open the PR without asking (push once the task's local checks pass, not per commit). Commits on `main`
outside `backlog/`, pushes to other branches, force-pushes and merging still need the user's go-ahead.
