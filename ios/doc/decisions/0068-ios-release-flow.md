# 0068. iOS releases: short-lived `release/ios-<x.y.z>` branches off `main`, a git tag per App Store upload, the version set only on `main` (2026-12-14)

Status: Accepted (KEEP-180)

**Decision:**
- **Branches:** `main` plus one short-lived branch per App Store version, `release/ios-<x.y.z>`. There's no
  `develop` branch. Task branches keep starting from `main`. The exceptions are review fixes (below) and a
  few release-only branches.
- **Version:** `MARKETING_VERSION` is one line in `ios/Config/Shared.xcconfig` (ADR 0060's pattern), always
  three parts (`1.0.0`), so it matches the branch name exactly. It changes **only on `main`**, through a small PR
  from a `version/ios-<x.y.z>` branch. Hotfix branches are the one exception (below).
- **Cut** (`/ios-release cut <x.y.z>`): when `main` says `x.y.z` and is ready, push `release/ios-<x.y.z>` from
  `origin/main`'s head. Right afterwards, open the PR that bumps `main` to the next version (by default the next
  minor). That way nightly builds and their `nightly/keep-<version>-<build>` tags (ADR 0055) stop claiming the
  version in review.
- **Upload** (`fastlane release`, `/ios-release`): only from a `release/ios-*` branch whose version matches
  `MARKETING_VERSION`, with a clean tree, and with HEAD equal to `origin/<branch>`. The lane runs `test_all` and
  `ui_test_all` (`skip_tests:true` skips them). It then reserves a build number (ADR 0043), archives the Release
  configuration, and uploads with `pilot`. `pilot` waits for processing, distributes to no group and submits
  nothing. After processing, it tags the built commit with the annotated tag **`ios/<x.y.z>+<build>`** and pushes
  the tag. A failure anywhere before that leaves no tag.
- **Submitting for App Review stays manual** in App Store Connect: choose the build on the version page, then
  Add for Review. No lane submits. `pilot` can't submit for App Store review at all, and TestFlight beta review
  is turned off. The listing, screenshots and tips have their own lanes (ADR 0061, 0065).
- **Review fixes** are ordinary KEEP tasks whose branch starts from `release/ios-<x.y.z>` and whose PR targets
  that branch. Their tests run **locally**: Xcode Cloud's PR Tests run only on PRs into `main`, and
  `cloud_tests` switches to its local run for a PR into `release/*` (ADR 0054, 0063). After each merged fix, the
  release branch goes back into `main`: a branch `merge/ios-<x.y.z>-<sha>` starts at the release head (`<sha>`,
  short), and a PR from it into `main` is merged **with a merge commit, never a squash**. Only when that merge
  would conflict does the side branch merge `origin/main` first, which keeps `main`'s commits out of the release
  branch. On the version line (only after a hotfix) `main`'s value wins; on the task files of review fixes
  (created on `main`, finished on the release branch) the release branch's wins. Then upload again; each upload has its own build tag.
- **Metadata-only rejections** (texts, screenshots, review notes) are fixed in App Store Connect or with the
  listing lanes. There's no new build and no tag.
- **Approval** (`/ios-release finish`, lane `tag_approved_release version:<x.y.z>`): App Store Connect says
  which build the approved version carries. The lane tags **that build's commit**, found through its
  `ios/<x.y.z>+<build>` tag, with `ios/v<x.y.z>`, not the branch head (a fix may have landed after that upload).
  Then comes a last merge-back into `main`, as above, and the release branch is deleted once that PR is merged.
  An existing `ios/v` tag on another commit is an error, and tags are never moved.
- **Hotfix:** `release/ios-<x.y.z+1>` starts from the `ios/v<x.y.z>` tag, not from `main`. Its first commit sets
  its own version line, which is the one version change outside `main`. Fixes, uploads, tags and merge-backs
  then work as above.
- **Exceptions to "one task = one branch off `main`"** (root `AGENTS.md`): fix branches based on `release/ios-*`
  with PRs into it, `merge/ios-*` merge-back PRs, and `version/ios-*` bump PRs. The last two belong to no
  task: `/merge-pr` skips its task steps for them.

**Why:** Apple approves a binary, not a commit. The only reliable record of what shipped is a tag on the exact
commit each uploaded build came from, made by the lane that built it. Parallel agents keep merging into `main`
during the days a version is in review, so the version under review needs a branch of its own that only its
fixes reach. Merging back with merge commits puts every fix and every `ios/*` tag into `main`'s history, so
`git describe`, `git tag --merged main` and the next release's changes all work from `main`. Keeping the version
change on `main` means the release branch never edits the version line, so the merge-backs of a normal
release have no conflicts.

**Rejected alternatives:**
- *Xcode Cloud PR Tests on PRs into `release/*`:* review fixes are few and small, and the tests run on the
  Mac before each upload anyway. A cloud run would cost compute hours and a hand-made workflow change for little
  gain. The merge-back PR into `main` still gets its cloud run.
- *Git Flow with a `develop` branch:* an extra merge layer with no benefit here. The web site deploys to
  production from `main`, Android will ship on its own schedule from the same repo, and the tooling
  (`backlog-start`, `merge-pr`, the nightly lane, Xcode Cloud PR tests) is built around `main`. Every task
  would target `develop`, and `main` would only follow releases.
- *Releasing straight from `main`, branching only when a fix is needed:* the upload would come from a commit
  that other agents keep building on. A fix found in review would then have to be cut from the uploaded commit
  after the fact, and in the meantime the nightly, still on `main`, would claim the version in review.
- *Fixing on `main` and cherry-picking onto the release branch:* every fix becomes two commits with different
  SHAs. The tags on the release branch are then never in `main`'s history, and a forgotten cherry-pick goes
  unnoticed.
- *Squash merge-backs:* a squash loses the release commits and their tags from `main`'s history, and the next
  merge-back conflicts with the squashed copy.
- *Merging the release branch into `main` directly from a PR of the release branch:* this works until a hotfix
  changes the version line. Then the conflict could only be resolved by merging `main` into the release branch,
  which would carry `main`'s unreleased work into the next build. The `merge/ios-*` branch takes that merge
  instead, and only when needed.
- *Setting the version on the release branch when it's cut:* every merge-back would conflict on that line.
- *`deliver` for the binary* (what `release` used before): it uploads `fastlane/metadata/` too unless told
  otherwise, and it returns before Apple has processed the build, so a build that fails processing would
  already be tagged.
- *Tagging the release branch's head on approval:* the head can hold a fix that was merged after the approved
  upload, so the tag would mark code Apple never saw.
- *Version in the project file* (where it was, `0.9`): each cut and bump would edit the JSON project
  (ADR 0058) instead of one xcconfig line.

**Consequence:**
- `git tag -l 'ios/*'` lists every App Store upload and every approved version. `git log ios/v1.0.0..main`
  is what changed since the release.
- Review-fix tasks start in a workspace based on the release branch (`backlog-start` with a base branch).
  Their PRs are merged with `/merge-pr` like any other.
- `release` runs `check_release_links` first, which refuses the `KEEP_APP_STORE_ID` placeholder (the real id
  is set since KEEP-161).
- Skill: `.claude/skills/ios-release/SKILL.md` (`cut`, upload, `merge-back`, `finish`).
