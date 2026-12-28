---
name: merge-pr
description: Finish the current workspace's PR - set its Backlog.md task to Done and commit it on the branch, merge the PR, clean up the worktree (simulator, DerivedData, build output) and remove the Orca workspace. Runs no tests or checks. Run only when the user asks.
argument-hint: "[keep]"
disable-model-invocation: true
---

# /merge-pr

Finishes the PR of the workspace you're in. It only merges and cleans up: **no tests, no checks, no waiting for
CI**. The agent that implemented the task ran them all before it said the PR is ready to merge (`backlog-task`
skill, step Work, 7), and running `/merge-pr` is the user's go-ahead. Run every command from this worktree's root
(`git rev-parse --show-toplevel`). **Stop at the first failing step**: report the step, the error and what's
left. Don't retry the merge, don't force anything, don't fix the task's content on your own.

## 1. Find the PR and the task

```bash
gh pr view --json number,url,headRefName,baseRefName
```

The task ID is the `KEEP-<n>` at the start of the branch name; for a branch without it, the task whose references
contain the PR URL.

**Release-flow PRs** (`headRefName` `merge/ios-*` or `version/ios-*`, ADR `ios/doc/decisions/0068`) belong to no
task: skip step 2, merge as in step 3, then delete the branch. Skip steps 4–5 unless this is an Orca workspace of
its own.

## 2. Close the task on the branch

1. Set the task's status to **Done** and make sure the PR URL is in its references (MCP `task_edit`:
   `status: "Done"`, `addReferences`; CLI: `backlog task edit KEEP-<n> -s Done --add-ref <url>`).
   The status hook moves the Orca workspace to "completed".
2. Commit only the task file and push. `[ci skip]` keeps the push from starting test runs:

   ```bash
   git commit -m "KEEP-<n>: done [ci skip]" -- backlog/
   git push
   ```

## 3. Merge

```bash
gh pr merge <number> --merge            # merge commits, like the rest of the history
gh pr view <number> --json state        # must be MERGED
git push origin --delete <headRefName>  # the repo doesn't delete merged branches
```

The PR merges into its base branch. **Never delete `skip`** here: when it's the head (KEEP-141 merges it into
`main`), leave out the last command; that task deletes the branch after asking.

Don't pass `--delete-branch` to `gh pr merge`: it tries to switch branches, which fails in a worktree.

Then update the planning checkout (first entry of `git worktree list`), depending on the PR's base:

- **`main`:** `git -C <main checkout> pull --ff-only`, if it's on `main` and clean. Skip with a note otherwise.
- **`skip`:** `main` doesn't see the task as Done (ADR `ios/doc/decisions/0075`), so copy the PR's `backlog/`
  changes there. This commits on `main` in the planning checkout and pushes it (running `/merge-pr` is the
  go-ahead):

  ```bash
  python3 -I scripts/backlog_to_main.py "$(gh pr view <number> --json mergeCommit --jq .mergeCommit.oid)" --task KEEP-<n>
  ```

  If it stops, the PR stays merged: report its message and that the command is still to be run, then go on.
- **`release/ios-*`** (a review fix): no pull; tell the user to run `/ios-release merge-back`.

## 4. Clean up

```bash
cd "$(git rev-parse --show-toplevel)/ios" && rbenv exec bundle exec fastlane cleanup_worktree
```

## 5. Report, then remove the workspace

Report in a few lines: PR number and merge commit, task ID now Done, what the cleanup removed.

Then, unless the user passed `keep`, remove the workspace. Removing it deletes its files, so if
`git status --porcelain` lists uncommitted work, leave the workspace and name the files instead. `orca worktree rm` refuses `--worktree current`
(it needs an explicit selector), so resolve this workspace's id first:

```bash
orca worktree current --json | python3 -I -c 'import json,sys; w=json.load(sys.stdin)["result"]["worktree"]; print(w["id"], w["path"], w["isMainWorktree"], sep="\n")'
```

It prints the id (`<repo-id>::<path>`), the path and whether it's the main checkout. Remove the workspace only
if the path equals `git rev-parse --show-toplevel` and it isn't the main checkout; otherwise (or if the command
fails, e.g. a worktree Orca doesn't manage) skip removal and say so. The path can contain spaces
(`~/Library/Application Support/...`), so keep the selector in quotes. Run this as the **very last command**
(it ends this session):

```bash
orca worktree rm --worktree "id:<id>" --delete-branch
```

If it's refused, show its error and the exact command so the user can run it.
