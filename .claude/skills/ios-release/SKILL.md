---
name: ios-release
description: App Store release flow for the iOS app (ADR 0068) - cut a release/ios-<x.y.z> branch and bump main, upload the release branch to App Store Connect with an ios/<x.y.z>+<build> tag, merge the release branch back into main, and tag the approved build ios/v<x.y.z>. Run only when the user asks.
argument-hint: "cut <x.y.z> | [upload] [skip-tests] | merge-back | finish"
disable-model-invocation: true
---

# /ios-release

The release flow is ADR `ios/doc/decisions/0068-ios-release-flow.md`; read it first. `$ARGUMENTS` picks the mode:

| Arguments | Mode | Run on |
|---|---|---|
| `cut <x.y.z>` | Push `release/ios-<x.y.z>` from `origin/main`, open the PR that bumps `main` to the next version | `main` (planning checkout) |
| *(none)*, `upload`, `skip-tests` | Test, build, upload to App Store Connect, tag `ios/<x.y.z>+<build>` | a `release/ios-*` checkout |
| `merge-back` | PR that merges the release branch back into `main` (after each merged review fix) | anywhere in the repo |
| `finish` | Tag the approved build `ios/v<x.y.z>`, then `merge-back` | anywhere in the repo |

**Rules for every mode:**
- Before each push, show what goes where (branch or tag, commit, subject) and push only after the user
  confirms. Push only the refs named here.
- Never merge a PR, never force-push, never move or delete a tag. Branches are deleted only by the user, or after
  they ask.
- **Never submit for App Review.** The user does that in App Store Connect. No lane can submit.
- If a lane or git step fails, stop and report the step and the error. Don't retry with other options.
- `<x.y.z>` is always three numbers. `MARKETING_VERSION` lives in `ios/Config/Shared.xcconfig`:
  `grep '^MARKETING_VERSION' ios/Config/Shared.xcconfig`.

## cut <x.y.z>

1. **Checks** (nothing changes yet). Stop and say why if any fails:
   ```bash
   git rev-parse --abbrev-ref HEAD                      # main
   git status --porcelain                               # empty
   git fetch origin --tags --quiet && git status -sb    # not behind origin/main (else: git pull --ff-only)
   grep '^MARKETING_VERSION' ios/Config/Shared.xcconfig # = <x.y.z>
   git ls-remote --heads origin release/ios-<x.y.z>     # empty: not cut yet
   ```
   If `main`'s version isn't `<x.y.z>`, don't cut. Offer a version PR first (step 3 with `<x.y.z>` as the
   version), and cut once it's merged. The version changes only on `main`.
2. **Push the release branch** from `origin/main`'s head. Show `git log -1 --format='%h %s' origin/main`, then:
   ```bash
   git push origin origin/main:refs/heads/release/ios-<x.y.z>
   ```
3. **Bump `main`.** Ask for the next version (default: next minor, `1.0.0` → `1.1.0`). Work in a temporary
   worktree, so the planning checkout stays on `main`:
   ```bash
   git worktree add -b version/ios-<next> .claude/worktrees/version-ios-<next> origin/main
   cd .claude/worktrees/version-ios-<next>
   sed -i '' 's/^MARKETING_VERSION = .*/MARKETING_VERSION = <next>/' ios/Config/Shared.xcconfig
   git diff                                             # exactly one line
   git commit -am "Version <next> on main; <x.y.z> is on release/ios-<x.y.z> (ADR 0068)"
   ```
   Show the commit, then push it and open the PR (not a draft; it belongs to no task):
   ```bash
   git push -u origin version/ios-<next>
   gh pr create --base main --head version/ios-<next> --title "Version <next> on main" \
     --body "release/ios-<x.y.z> is cut. main moves on to <next>, so nightly builds stop claiming <x.y.z> (ADR 0068)."
   cd - && git worktree remove .claude/worktrees/version-ios-<next> && git branch -d version/ios-<next>
   ```
   Until KEEP-141 the nightly builds `skip` (ADR 0055), which keeps the old version until `main` is synced into
   it (ADR 0075): tell the user.
4. **Report:** the release branch and its commit, the PR URL. Tell the user to merge the version PR soon, with
   a merge commit (`/merge-pr` skips the task steps for `version/ios-*`). Next steps: review fixes go into the
   release branch (`backlog-start` with `base:release/ios-<x.y.z>`), then `/ios-release` from a checkout of the
   release branch to upload.

## upload (default)

Needs a checkout of `release/ios-<x.y.z>` (a worktree is fine: `git worktree add .claude/worktrees/release-ios-<x.y.z>
release/ios-<x.y.z>` after `git fetch origin`). Run commands from its root. The first real upload also needs
the real App Store id (`KEEP_APP_STORE_ID`, KEEP-161).

1. **Checks** (nothing is built or pushed):
   ```bash
   cd ios && bundle exec fastlane release dry_run:true
   ```
   It refuses a dirty tree, another branch, a version mismatch, an unpushed HEAD or one behind origin, and the
   App Store id placeholder, listing every problem. Report them and stop. Don't fix them on your own.
2. **Confirm with the user:** branch, `git log -1 --format='%h %s'`, version, whether the tests run (they do unless
   `$ARGUMENTS` has `skip-tests`: `test_all` + `ui_test_all`, about 1.5 h), and that the lane pushes the tag
   `ios/<x.y.z>+<build>` after Apple has processed the upload.
3. **Upload**, in the background with the maximum timeout (tests, archive, upload, then 5–20 min of
   processing):
   ```bash
   cd ios && bundle exec fastlane release            # skip_tests:true with skip-tests
   ```
   A failure before the tag leaves no tag. A failure after "Reserved build <n>" leaves a gap in the build
   numbers, which is fine. If the tag step fails, the error names the `git` commands to finish by hand; show
   them to the user.
4. **Report:** the build number, commit and tag (the lane's last line). Remind the user of the manual step:
   App Store Connect → the version `<x.y.z>` → Build → choose `<build>` → Add for Review → Submit to App Review.
   The store version's name must be `<x.y.z>` exactly, or the build can't be chosen.

## merge-back

After each review fix is merged into the release branch, and as the end of `finish`. `<x.y.z>` comes from the
current branch (`release/ios-<x.y.z>`), or ask for it.

1. **Checks:**
   ```bash
   git fetch origin --quiet
   git merge-base --is-ancestor origin/release/ios-<x.y.z> origin/main && echo "nothing to merge back"
   gh pr list --base main --state open --json headRefName,url \
     --jq '.[] | select(.headRefName | startswith("merge/ios-<x.y.z>-")) | .url'  # an open merge-back PR?
   ```
   Nothing to merge back: say so and stop. If a merge-back PR is still open, tell the user to merge it first;
   the new one would contain it.
2. **Branch** `merge/ios-<x.y.z>-<short sha of origin/release/ios-<x.y.z>>` in a temporary worktree:
   ```bash
   sha=$(git rev-parse --short origin/release/ios-<x.y.z>)
   git worktree add -b merge/ios-<x.y.z>-$sha .claude/worktrees/merge-ios-<x.y.z> origin/release/ios-<x.y.z>
   cd .claude/worktrees/merge-ios-<x.y.z>
   git merge-tree --write-tree origin/main HEAD > /dev/null || echo conflicts
   ```
   Only if `merge-tree` reports conflicts, merge `main` into this branch (never into the release branch):
   `git merge --no-ff origin/main -m "Merge main into merge/ios-<x.y.z>-$sha"`, then resolve:
   - `ios/Config/Shared.xcconfig`, the `MARKETING_VERSION` line (after a hotfix): keep `main`'s
     (`git checkout --theirs`, then check the file).
   - `backlog/tasks/*` of review-fix tasks (created on `main`, finished on the release branch): keep the
     release branch's (`git checkout --ours`).
   - Anything else: `git merge --abort`, remove the worktree, and report the files to the user. Don't resolve
     code conflicts on your own.
3. **Show** `git log --oneline --no-merges origin/main..HEAD`, then push and open the PR:
   ```bash
   git push -u origin merge/ios-<x.y.z>-$sha
   gh pr create --base main --head merge/ios-<x.y.z>-$sha --title "Merge release/ios-<x.y.z> back into main" \
     --body "Brings the release branch's fixes and ios/* tags into main (ADR 0068). Merge with a merge commit, never squash."
   cd - && git worktree remove .claude/worktrees/merge-ios-<x.y.z> && git branch -d merge/ios-<x.y.z>-$sha
   ```
4. **Report** the PR URL. The user merges it **with a merge commit** (`/merge-pr` from a checkout of the branch
   skips the task steps for `merge/ios-*`; on GitHub: "Create a merge commit"). Its Xcode Cloud run only
   re-tests release commits that ran in their own PRs: it can be ignored if it's cancelled.

## finish

After App Review has approved version `<x.y.z>`.

1. **Find the approved build** (read-only):
   ```bash
   cd ios && bundle exec fastlane tag_approved_release version:<x.y.z> dry_run:true
   ```
   It names the build, its commit and the tag it would create, or stops: the version isn't approved yet (the
   state is named), there's no `ios/<x.y.z>+<build>` tag for the approved build, or `ios/v<x.y.z>` already marks
   another commit. Report and stop on any of these.
2. **Confirm** the commit and the tag `ios/v<x.y.z>` with the user, then:
   ```bash
   cd ios && bundle exec fastlane tag_approved_release version:<x.y.z>
   ```
3. **Merge back** as in `merge-back`.
4. **Report:** the tag and commit, the merge-back PR. Once that PR is merged, the release branch can be deleted
   (`git push origin --delete release/ios-<x.y.z>`; ask first). A hotfix starts a new branch from the tag:
   `git push origin refs/tags/ios/v<x.y.z>^{commit}:refs/heads/release/ios-<x.y.z+1>`, whose first commit sets its
   own `MARKETING_VERSION`. That's the one version change outside `main`.
