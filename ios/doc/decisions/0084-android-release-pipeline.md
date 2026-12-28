# 0084. Android releases: Fastlane on the Mac, an upload key outside the repo, version codes reserved from Play (2026-12-28)

Status: Accepted (KEEP-152). Part of the Android plan (ADR 0080, milestone m-8).

**Decision:**
- **Application id** `com.vpogorelskiy.keep`, the iOS release id. It can't change after the first upload to Play.
- **The version is independent of iOS.** `versionName` is `MARKETING_VERSION` in `android/Skip.env`. `fastlane beta`
  reserves the `versionCode`: the highest of every bundle and track in Play, the last reservation on this Mac and
  `CURRENT_PROJECT_VERSION` in `Skip.env`, plus 1, under a file lock (as ADR 0043 does for iOS). Gradle gets it as
  `KEEP_VERSION_CODE`; `Skip.env` doesn't change. When Play can't be read the lane stops and reserves nothing.
- **Signing:** Play App Signing holds the app key. The upload key and the service account's JSON key are in
  `~/.config/keep/android/`, the keystore's password in the login Keychain. The lanes pass them to Gradle through the
  environment of that one command, and never fall back to the debug key.
- **Every bundle is checked before an upload** (`android/scripts/check_bundle.py`): signed with the upload key, package,
  version code, target SDK, 16 KB pages, and the install and download size of each ABI against
  `android/size-budget.json` (the first measured size plus 10%).
- **Uploads go to the internal testing track** from a clean commit, which gets the tag `android/<version>+<code>`.
  Native symbols travel inside the bundle; a copy stays in `~/Library/Application Support/Keep/android-symbols/`.

**Why:** one command that can't ship a debug-signed, oversized or untraceable build. Two worktrees can release
in parallel without picking the same code.

**Rejected alternatives:**
- *An application id of its own for Android:* nothing needs it, and one id is easier to follow in both consoles.
- *Sharing the iOS version:* the apps ship at different times and the Android one starts far behind.
- *Uploads from CI:* the signing secrets would have to live in a public repository's CI.
- *Holding the app key ourselves:* losing it would end updates for every user; Google can reset a lost upload key.
- *The password in `keystore.properties`:* a plain-text secret inside the checkout, copied to every worktree.
- *Uploading the symbols zip separately:* `bundleRelease` already puts the symbols into the bundle.

**Consequence:**
- Google's API can't create an app or upload its first bundle: both are done by hand (`android/README.md`).
- Only a Mac with the two secret files and the Keychain item can release. They need a backup.
- A size over budget stops the release until the size drops or the budget is raised in a commit.
