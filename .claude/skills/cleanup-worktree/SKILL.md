---
name: cleanup-worktree
description: Clean up the current Keep worktree’s simulator, DerivedData, and build/test output using its Fastlane cleanup_worktree lane, before deleting the worktree. Supports dry-run.
argument-hint: "[dry-run]"
disable-model-invocation: true
allowed-tools: Bash(git rev-parse:*), Bash(rbenv exec bundle exec fastlane cleanup_worktree:*)
---

Clean up what this worktree leaves outside git, using the `cleanup_worktree` Fastlane lane. Run all commands from the current workspace’s `ios/` folder containing `Gemfile` and `fastlane/Fastfile`, never from the skill directory or another checkout:

```bash
cd "$(git rev-parse --show-toplevel)/ios"
```

For every shell invocation, set the tool’s working directory to the absolute `<workspace-root>/ios` path. A `cd` in a previous shell invocation does not persist. Verify `Gemfile` and `fastlane/Fastfile` exist there before invoking Fastlane.

Use `rbenv exec` so Bundler and Fastlane run under the same rbenv Ruby installation.

1. List what would be removed:

   ```bash
   rbenv exec bundle exec fastlane cleanup_worktree dry_run:true
   ```

2. If the user supplied `dry-run` with the skill invocation, stop here and report the list.

3. Otherwise remove it:

   ```bash
   rbenv exec bundle exec fastlane cleanup_worktree
   ```

Report in a few lines what was removed: the simulator and any leftover clones of it (`Clone <n> of ET-…`, from a killed parallel test run), each DerivedData folder, and the build/test output folders. If the lane fails, show its error and stop; don't delete anything by hand, and don't touch git, source files, other worktrees' simulators or shared caches.
