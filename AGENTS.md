# Keep workspace

Monorepo for Keep, a family expense tracker: offline-first, synced through the user's own cloud
drive, fast entry including voice. **Current focus: polishing the iOS app for its first App Store release.**

## Product principles

Weigh every product and architecture decision against these.

- **Privacy first: the user owns the data.** A space (the data file) lives on the device or in the user's own
  cloud storage. There is no Keep server and no app-run database, and using the app needs no Keep account.
- **Free, and the data outlives the app.** Every feature is free; people can leave a tip (consumable
  IAP, ADR `ios/doc/decisions/0045`), which unlocks nothing. The data stays readable without the app:
  the file format is open and documented (`docs/contracts/`).
- **Cross-platform by design.** iOS and the planned Android app read and write the same file. Sync and
  sharing go through storage both platforms can reach; a group of Android-only users must not need
  Apple services, and the other way round.
- **Provider-agnostic sync.** iCloud Drive is one storage provider among others (Google Drive next).
  Core features don't depend on one vendor's service (e.g. CloudKit); a provider-specific extra is
  optional and never the only way to do something. Background: ADR `ios/doc/decisions/0013`.

## Layout

| Path | Contents |
|---|---|
| `shared/` | The Swift packages both apps ship, by layer: `Core`, `Features`, `Services`, `Support` (ADR `ios/doc/decisions/0087`). They depend on neither `ios/` nor `android/`, and all build for Android. The rules for Swift code are in `ios/AGENTS.md` and `.claude/rules/ios/`: **read `ios/AGENTS.md` before working there** |
| `ios/` | The iOS app and the packages only it ships. **Before working there, read `ios/AGENTS.md`.** Claude Code loads it on its own once it touches a file in `ios/` |
| `android/` | The Android app built with Skip Fuse (on the `skip` branch) and its storage modules, one `Package.swift`. **Before working there, read `android/AGENTS.md`** |
| `web/` | The public site (landing page, privacy policy, support), plain HTML on Cloudflare Pages. **Before working there, read `web/AGENTS.md`** |
| `design/` | Shared design: Penpot token export, token mapping, Penpot conventions. Penpot is the source of truth |
| `docs/contracts/` | Formats every platform must match: the synced document, analytics events |
| `docs/legal/` | The privacy policy, one file per language (`privacy-policy.<tag>.md`). Update every language when an app collects, sends or stores something new |
| `backlog/` | Tasks, drafts, milestones and specs ([Backlog.md](https://github.com/MrLesk/Backlog.md)). Edit only through its MCP server or CLI |
| `scripts/` | Repo tooling (xcstrings translation, currency data, backlog checks) |
| `.claude/skills/` | Skills (the single source; Claude Code loads them, other agents read `SKILL.md` directly) |
| `.claude/rules/` | Path-scoped rules. Claude Code loads them automatically; each platform's AGENTS.md lists them for other agents |

Skip is being tried for the Android app (KEEP-113 decides go or no-go against Flutter).

## Working here

- Sessions usually start at the repo root, often in a git worktree (Orca workspace or
  `.claude/worktrees/`). Run platform commands from the platform folder (`ios/` for Fastlane).
- Write docs, code comments and commit messages in English.
- Changing something described in `docs/contracts/` or `design/` → update that doc in the same change.
- Architectural decisions become ADRs (`ios/doc/decisions/`), including the rejected alternatives.
- There is no session log in the repo. A task's state lives in its backlog task and PR; lasting decisions in
  ADRs; conventions in AGENTS.md files and rules.

## Tasks (Backlog.md)

- All work is a task in `backlog/` (`KEEP-<n>`): **one task = one Orca workspace = one branch = one PR.**
  Follow the `backlog-task` skill to start, track and finish it. Use the `backlog` MCP server (CLI fallback:
  `backlog task list --plain`, `backlog task view KEEP-12 --plain`; install with `brew install backlog-md`).
- Plans, notes and the final summary go **into the task**, never into plan files (`doc/plans/`,
  `.claude/plans/`, `.claude/PRPs/`), also when using `/plan` or `/prp-plan`. Unscheduled ideas are drafts.
- Branches: `KEEP-<n>-<Short-Topic>` off `main` (a `skip-branch` task: off `skip`, below). Start tasks with the `backlog-start` skill; finish with
  `/merge-pr` (user-run: sets Done, merges, cleans up the workspace).
- iOS releases (ADR `ios/doc/decisions/0068`, `/ios-release`) are the exceptions: a fix for a version in App Review
  is a task whose branch starts from `release/ios-<x.y.z>` and whose PR targets it. `merge/ios-*` (release branch
  back into `main`) and `version/ios-*` (version bump on `main`) PRs belong to no task. Release branches come
  back into `main` with merge commits only.
- The repo root checkout stays on `main` and is the planning desk: tasks are created and refined there.
- Commit `backlog/` changes without asking (on the task branch, and new or refined tasks on `main`).
- On the task's own branch, commit, push and open its PR without asking. Commit after each phase once its build
  and unit tests pass; after the last phase, push and open the PR ready for review, then run the iOS and Android
  tests and fix what they report. Say it's ready to merge only when they've passed: `/merge-pr` runs no tests or
  checks (`backlog-task` skill, step Work). Each push to an open PR can start a CI run, so don't push per
  commit. A requested, clean sync of `skip` needs no go-ahead either (below). Ask first for anything else:
  commits on `main` outside `backlog/`, pushes to `main` or another branch, force-pushes, merging
  (`/merge-pr`).

## The `skip` branch

Integration branch for the Android app built with Skip, until the app is ready (milestone m-8, ADR
`ios/doc/decisions/0075`).

- **Work done for Android goes there:** Skip-specific changes (skipstone plugin, `skip.yml`, Android builds of
  dependencies, `android/`) and the refactors of the shared code that Android needs (Combine removal, seams,
  view models, icons). Those tasks carry the label `skip-branch`, branch off `skip` and open their PR into it.
  Only work the iOS app needs on its own goes to `main`; it reaches `skip` only through a sync.
- **Sync** only when the user asks, or in KEEP-141: `python3 -I scripts/sync_skip.py` merges `main` into
  `skip`, builds the iOS app and pushes when it passes. Merge, never rebase: task branches are cut from `skip`.
  Conflicts are resolved with the user, in the merge commit (`backlog-task` skill → The `skip` branch).
- **Finished tasks:** `/merge-pr` merges into `skip` and copies the PR's `backlog/` changes to `main`, where the
  planning checkout looks.
- **CI:** Android only: GitHub Actions builds the shared packages and runs their Android tests on PRs into `skip`
  (ADR 0083). "PR Tests" doesn't run there (ADR 0054), so run the iOS tests locally (`fastlane affected_tests`); a
  sync only builds the app. Wait for the Android run together with the iOS tests, before `/merge-pr`.
- **Nightly:** until KEEP-141 the nightly TestFlight build comes from `skip` (`ios/doc/NIGHTLY_BETA.md`), so work
  merged into `main` isn't in it until a sync.
- **Lifetime:** KEEP-141, the milestone's last task, merges `skip` into `main`; until then every m-8 task starts
  from `skip` and merges into it. A no-go in KEEP-113 deletes it.

## Maintaining the agent setup

- New skill: `.claude/skills/<name>/SKILL.md`. Prefix platform skills (`ios-`, later `android-`, `web-`).
  Repo-wide skills: `backlog-task`, `backlog-start`, `merge-pr`, `cleanup-worktree`.
- New path-scoped rule: `.claude/rules/<platform>/<topic>.md` with `paths:` globs relative to the repo
  root, and add it to the platform AGENTS.md's rules table (Codex has no rules loader).
- Keep AGENTS.md files short (under ~150 lines): commands, rules that apply to every task, pointers.
  Topic detail goes in rules, skills or `doc/`.
