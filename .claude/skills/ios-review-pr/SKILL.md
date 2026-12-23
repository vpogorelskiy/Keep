---
name: ios-review-pr
description: Multi-agent review of a Keep iOS pull request (or the current branch when there is no PR) using ecc agents (swift-reviewer, silent-failure-hunter, pr-test-analyzer, type-design-analyzer, comment-analyzer), each run only when the diff calls for it, against the repo's own rules (.claude/rules/, swift-correctness.md). Use when asked to review a PR or branch, to run /ios-review-pr or /review-pr-swift, or before opening a PR on a task that changed storage, sync, concurrency or money. Supports --light for routine PRs.
---

# iOS PR review

A read-only, multi-perspective review of a Swift/iOS change. The checklist is **not** in this skill: the
agents review against the repo's rules, the same ones the code was written under
(`.claude/rules/ios/swift-correctness.md` + the rules whose `paths:` match the diff).

## Usage

`/ios-review-pr [PR-number-or-URL] [--light | --focus=swift|errors|tests|types|comments] [--advisory]`

- No PR: use the current branch's PR; if there is none, review the local branch against its base.
- `--light`: swift-reviewer + silent-failure-hunter only.
- `--focus`: only that agent.
- `--advisory`: list Advisory findings too (otherwise only their count).

### How much review

| The diff touches | Run |
|---|---|
| Only docs, `backlog/`, `.claude/`, scripts | Skip; read it yourself |
| Only views, strings, assets, colors (no ViewModel or service logic) | `--focus=swift` |
| Routine feature logic (ViewModels, use cases) with tests | `--light` |
| Storage, sync, Automerge, migrations, concurrency or actors, money/currency, AppLock, privacy, purchases | Full (default) |

Pick the bigger row when in doubt. Say in the report header which row applied.

## 1. Collect the diff once

Every agent reviews the same diff, fetched here. Agents don't run `git diff` themselves.

- **PR mode:** `gh pr view <pr> --json number,title,body,baseRefName,headRefName,headRefOid,files`, then
  `gh pr diff <pr>`.
- **Local mode:** base = `origin/skip` when `python3 -I scripts/task_base_branch.py` prints `skip`, otherwise
  `origin/HEAD`, falling back to `main`; `mb=$(git merge-base <base> HEAD)`, then
  `git diff $mb` and `git diff --name-only $mb` (includes uncommitted work), plus untracked files from
  `git ls-files --others --exclude-standard`.
- **Big diffs** (over ~1500 lines): save the diff to the scratchpad directory and give agents its path.
- **Stale checkout:** in PR mode compare `git rev-parse HEAD` with `headRefOid`. If they differ, say that
  file context may not match the PR and ask before `gh pr checkout`. Never check out on your own.
- **Task:** the branch name starts with the task ID (`KEEP-<n>-…`). Read the task
  (`backlog task view KEEP-<n> --plain`): its plan's **Failure paths** and the decisions in its notes are
  what "a decided failure path" means below.

## 2. Collect the project rules

1. `python3 -I scripts/rules_for_files.py --why <changed files…>` (from the repo root) lists the
   `.claude/rules/` files that apply. Every agent gets **the full text** of these rules; don't condense
   them. `swift-correctness.md` is the checklist for swift-reviewer and silent-failure-hunter.
2. Also: `AGENTS.md` (root and `ios/`), the README of each touched package that has one, and for
   pr-test-analyzer the test lanes in `ios/AGENTS.md` → Commands.

## 3. Choose the agents

Classify the changed files, then launch the chosen agents in parallel.

| Agent | Runs when | Owns |
|---|---|---|
| `ecc:swift-reviewer` | any `.swift` file changed | correctness, concurrency, memory, SwiftUI, accessibility, appearance, localization, money, persistence, privacy, project rules |
| `ecc:silent-failure-hunter` | non-test Swift logic changed | error handling and failure propagation |
| `ecc:pr-test-analyzer` | non-view logic or tests changed | test coverage and quality |
| `ecc:type-design-analyzer` | the diff adds or reshapes a `struct`/`class`/`enum`/`protocol`/`actor` | type design and invariants |
| `ecc:comment-analyzer` | the diff adds or changes comments, `///` docs, READMEs or `doc/` | comment and doc accuracy, incl. text the change made stale |

`--light` and `--focus` override the table.

### Shared prompt (prepend to every agent)

- **Inputs:** PR title and body, the task's Failure paths and decisions, the file list, the diff (or its
  path), and the full text of the applicable rules.
- **Read-only:** don't build, test, lint or run git; don't edit files. Read the full changed files and
  their call sites for context.
- **Scope:** only issues introduced or exposed by this diff, within your area in the table; name the
  areas you skip.
- **Findings:** only those you are ≥80% confident in; zero findings is a valid result. A violation of an
  applicable rule is a finding; quote the rule line.
- **Fixes don't invent UI:** never propose a new alert, banner or error screen. If a failure path has no
  decision in the task, the finding is "decision missing: ask the user how to handle <failure>" (options:
  log, `trackError`, inline message, alert, retry, fallback). The minimum fix without a decision is a
  `Logger` entry (+ `trackError` where analytics.md asks for it).
- **Format per finding:** severity (as in step 4), `file:line`, the issue, why it matters, a concrete fix,
  and a category: concurrency, state, silent-failure, test-gap, a11y, appearance, l10n, money,
  persistence, privacy, comments, project-rule, other.

### Extra for `ecc:swift-reviewer`

- Ignore your "When invoked" steps 1–2 and the Diagnostic Commands: don't run `swift build`, `swift test`,
  `swiftlint` or `swift-format`. The packages are iOS-only; use the diff you were given.
- Skip "CRITICAL - Error Handling" when silent-failure-hunter runs and "Protocol-Oriented Design" when
  type-design-analyzer runs.
- Project specifics that override your generic checklist: new ViewModels are `@Observable`, existing ones
  stay `ObservableObject` + `@Published` until KEEP-135 and 136 (ADR 0074); money is `Amount`; layout rules are `swift-style.md`.

### Extra for `ecc:silent-failure-hunter`

Your checklist's examples are JavaScript. The Swift version is the "Failures are never silent" section of
`swift-correctness.md`; apply it.

## 4. Aggregate

**Severity:**
- **Critical:** crash; data loss or corruption; security or privacy leak; data race; wrong financial result.
- **Important:** a real bug in an edge case; a swallowed error; a failure path with no decision; a
  critical or important test gap for changed behavior; an accessibility blocker; a violation of an
  applicable rule; an inaccurate or stale comment or doc.
- **Advisory:** style or idiom suggestions; nice-to-have tests; incomplete comments; type-design ideas
  without a concrete bug.

Map each agent's labels to this scale by the definitions, not one-to-one.

**Merge and verify:** merge findings with the same root cause at the same `file:line` (keep the highest
severity, list the agents). Before reporting a Critical or Important finding, open the code and confirm
it; drop what you can't confirm.

## 5. Report

1. **Header:** PR or branch, task, the "how much review" row, agents run and skipped (why), the rules
   from step 2.
2. **Findings:** Critical, then Important: `file:line — issue — fix (category; agents)`.
3. **Advisory:** the count, or the list with `--advisory`.
4. **Verdict:** **Block** with any Critical, **Warning** with only Important, **Approve** otherwise.
5. **Result line** for the task notes (format in the `backlog-task` skill → After a review):
   `Review <light|full|focus> <YYYY-MM-DD>: <n> Critical, <n> Important (<n> <category>, …), <n> Advisory; added: <pending>`
6. **Could lint or a rule have caught it?** For each Critical/Important finding, one line: a SwiftLint
   regex, a line for `swift-correctness.md` (or another rule), or "no: needs judgment".

Don't post to GitHub unless asked. The fixes, the rule/lint additions and the notes entry are the
author's next step (`backlog-task` skill), not part of the review.
