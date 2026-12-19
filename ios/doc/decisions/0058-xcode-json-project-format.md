# 0058. The Xcode project uses the JSON format; fastlane doesn't read the project file (2026-12-04)

Status: Accepted (KEEP-155)

**Decision:**
- `Keep.xcodeproj` holds `project.xcproj` (JSON, introduced with Xcode 27.2) instead of `project.pbxproj`.
  The project needs Xcode 27.2 or later.
- No script reads the project file. The Fastfile gets build settings (build number, marketing version,
  `KEEP_APP_STORE_ID`) from `xcodebuild -showBuildSettings -json`, which works with either format.
- `beta`, `nightly_beta`, `release` and `archive` archive from the workspace, with the export profile named in the
  Fastfile (`STORE_APPS`). gym would otherwise open the project through the `xcodeproj` gem, which only reads
  `project.pbxproj` (1.28.1): with `project:` the lane fails, and profile detection finds nothing.

**Why:** A file or package change used to touch several places with hex IDs, and every build setting was repeated per
configuration. In the JSON file a setting is written once, with `[config=…]` only where configurations differ. Diffs
are smaller, and parallel worktrees conflict less. The conversion made 460 lines out of 1100.

**Rejected:**
- *Staying on the property list:* works with every tool, but keeps the diffs and conflicts.
- *Generating the project (XcodeGen, Tuist):* one more tool and a generate step in every worktree and in Xcode Cloud,
  for a project with one app target whose code is all in packages.
- *Waiting until fastlane supports the format:* upstream support is open (CocoaPods/Xcodeproj#1057, fastlane#30323),
  and a maintainer advises against the format until then. Only archiving was affected here, and the workspace
  avoids it.
- *Pinning the gem to that pull request's branch:* unreleased code in the release path.
- *Parsing `project.xcproj` in the Fastfile:* it has trailing commas and per-configuration keys, and would tie the
  lanes to a file format again.

**Consequences:**
- fastlane actions that edit or read the project (`increment_build_number`, `get_version_number`,
  `update_code_signing_settings`, …) and `agvtool` don't work. `agvtool new-version` even leaves an empty
  `project.pbxproj` behind, which makes the project invalid. Build numbers are passed to xcodebuild anyway (ADR 0043).
- A new App Store profile name goes into `STORE_APPS` as well as into the build settings.
- Going back: `xcodebuild -convert-project` (or File inspector → Project Format) writes the property list again. The
  Fastfile needs no change.
