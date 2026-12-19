# 0043. Build numbers are reserved machine-wide from App Store Connect, not bumped in the project (2026-11-19)

Status: Accepted (KEEP-102); `release` uploads and tags per ADR 0068 (KEEP-180)

**Decision:**
- `beta` and `release` no longer run `increment_build_number`. Before archiving, each reserves the next
  build number for its App Store Connect app (`reserve_build_number` in the Fastfile) and passes it to
  xcodebuild as `CURRENT_PROJECT_VERSION=<n>`. `project.pbxproj` keeps its committed value and never changes.
- Next number = `max(latest App Store Connect upload, last number reserved on this Mac, highest
  CURRENT_PROJECT_VERSION in the project) + 1`, computed under a `flock` on
  `~/Library/Caches/Keep-fastlane/build-number-<bundle id>.lock`, then written to
  `build-number-<bundle id>.txt` next to it. The lock is held for the reservation only (seconds).
- The Beta app (`com.vpogorelskiy.keep.beta`) and the Release app (`com.vpogorelskiy.keep`) are separate App
  Store Connect records with separate sequences, so each has its own lock and reservation file.
- App Store Connect is required: if the latest upload can't be read (no API key or Apple ID session,
  network, auth), the lane stops before building and reserves nothing. It never guesses.
- A reserved number that's never uploaded (failed build, `fastlane build_number` dry run) leaves a gap,
  which App Store Connect accepts.
- The gym export sets `manageAppVersionAndBuildNumber: false`, so Xcode's export keeps the reserved number.

**Why:** Each worktree bumped `CURRENT_PROJECT_VERSION` in its own `project.pbxproj`. Two worktrees
uploading in parallel picked the same number and the second upload was rejected, and the bumps became
"Bumped build number" changes that conflicted between branches. App Store Connect sees a build only once
its upload has started, so a run that's still archiving is invisible to it: the reservation file covers
that window on this Mac.

**Rejected alternatives:**
- *App Store Connect alone (latest + 1):* two worktrees both read N while one is still archiving and both
  build N + 1.
- *Local counter alone:* doesn't see uploads from another Mac or a future CI.
- *Timestamp build numbers (`yyMMddHHmm`):* stateless, but unreadable, and the sequence can't go back to
  small numbers once used.
- *Git commit count:* not unique across branches.
- *A `build-number` file committed to the repo:* still races between worktrees, and conflicts in merges.

**Consequence:**
- Remaining window: another Mac (or CI) uploading the same number while this Mac archives. App Store
  Connect then rejects the second upload; rerunning reserves above it.
- If macOS clears `~/Library/Caches`, the reservation falls back to App Store Connect and the project
  value; a clash is then possible only with an archive in flight at that moment.
- `fastlane build_number app:<beta|release>` reserves and prints a number without building. The nightly
  lane (KEEP-083) reuses `reserve_build_number`.
- The pbxproj value only matters as a floor; it doesn't need bumping for releases.
