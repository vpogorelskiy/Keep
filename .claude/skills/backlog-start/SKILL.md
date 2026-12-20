---
name: backlog-start
description: Start one or more Backlog.md tasks (KEEP-<n>) in new Orca workspaces - each gets a KEEP-<n>-<Short-Topic> branch off main (off skip for a task labelled skip-branch) and an agent that picks the task up. Use when the user says "start KEEP-12", "start KEEP-12 and KEEP-15 in parallel", or asks to spin up a workspace for a task.
argument-hint: "KEEP-<n> [KEEP-<m> …] [agent:codex] [base:release/ios-<x.y.z>]"
---

# Start tasks in Orca workspaces

Run from the **planning checkout** (the main repo folder, on `main`). It doesn't change the task: the agent in
the new workspace sets In Progress on its own branch (`backlog-task` skill).

For each task ID:

1. **Check it.** `backlog task view KEEP-<n> --plain` (or MCP `task_view`). Stop and ask if it's not To Do, a
   dependency isn't Done, or it has no acceptance criteria.
2. **Make sure `main` has it.** The task file must be committed on `main`:
   `git log -1 --format=%h -- "backlog/tasks/keep-<n> - *.md"`. If it isn't, commit `backlog/` on `main`
   first (task files may be committed without asking). Pull first if `origin/main` is ahead:
   `git pull --ff-only`.
3. **Name the branch** `KEEP-<n>-<Short-Topic>`: two to four title words in Title-Case joined by `-`, without
   the plan code (`B06 Accounts` → `KEEP-007-Accounts`, `Fix dark theme colors` → `KEEP-023-Dark-Theme-Colors`).
4. **Find the base:** `python3 -I scripts/task_base_branch.py KEEP-<n>` prints `main`, or `skip` for a task
   labelled `skip-branch` (root `AGENTS.md` → The `skip` branch). For a `skip` task, first bring `skip` up to
   date (once when starting several):
   - The task file and the finished dependencies must be on `origin/main`, because the sync merges that. If
     `git log --oneline origin/main..main` lists commits, ask the user before pushing `main`.
   - `python3 -I scripts/sync_skip.py`, in the background with a long timeout (it builds the iOS app). If it
     stops on a conflict or a failed build, create no `skip` workspace: report it and resolve it with the user.
5. **Create the workspace with its agent** (default `claude`; `agent:codex` when asked). `--base-branch` is
   `main`, `origin/skip` for a `skip` task, or `release/ios-<x.y.z>` with `base:release/ios-<x.y.z>` (a fix for
   a version in App Review, ADR `ios/doc/decisions/0068`). For a `skip` base, add to the prompt: "This is a skip
   task: the branch starts from origin/skip, and its PR takes `--base skip`." For a release base, add to the prompt: "This is a review fix: the branch starts
   from release/ios-<x.y.z>, which was cut before the task existed. First take the task file from main
   (`git checkout origin/main -- 'backlog/tasks/keep-<n> - *.md'`) and commit it with the start; open the PR
   with `--base release/ios-<x.y.z>`."

   ```bash
   orca worktree create --repo path:"$(git rev-parse --show-toplevel)" \
     --name KEEP-<n>-<Short-Topic> --branch KEEP-<n>-<Short-Topic> --base-branch <main, origin/skip or release/ios-<x.y.z>> \
     --agent claude --comment "KEEP-<n>" \
     --prompt "Work on KEEP-<n> with the backlog-task skill: start it, record the plan in the task and ask me to approve it before implementing." \
     --json
   orca worktree set --worktree branch:KEEP-<n>-<Short-Topic> --display-name "KEEP-<n> <Title>"
   ```

Report one line per task: ID, branch, workspace name. Several tasks: create them one after another; they run
in parallel once created.
