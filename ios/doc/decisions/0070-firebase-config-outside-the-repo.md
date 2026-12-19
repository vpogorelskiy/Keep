# 0070. The Firebase config lives outside the repo (2026-12-16)

Status: Accepted (KEEP-158). Changes 0054 (the stand-in plist in `ci_post_clone.sh` is gone). Builds on 0050
(Firebase is configured only after consent).

**Decision:**
- The three `GoogleService-Info.plist` files (Debug, Beta, Release) aren't in git. `ios/Keep/Firebase/` is
  git-ignored.
- The build phase "Copy Analytics plist" takes the configuration's file from the first of:
  1. `ios/Keep/Firebase/<Configuration>/GoogleService-Info.plist` in the checkout: a local override, never
     committed;
  2. `~/.config/keep/firebase/<Configuration>/GoogleService-Info.plist`: the private copy, one per Mac, that
     every checkout and worktree reads.

  Both are declared as the phase's inputs, so user script sandboxing lets it read them.
- Beta and Release without a file fail the build with an error that names both paths: a TestFlight or App Store
  build never ships without analytics by accident. Debug without one builds with a warning.
- `FirebaseAnalyticsService` takes the config file's URL (the copy in the app bundle by default) and configures
  Firebase from it (`FirebaseOptions(contentsOfFile:)`). With no file, or one it can't read, Share changes
  nothing: Firebase stays unconfigured, events and errors are dropped, and the service logs why.
- Xcode Cloud test runs have no config, so they never configure Firebase.

**Why:** The repository goes public (KEEP-158). The plists hold the Firebase project's keys and IDs: anyone could
send events into the project's Analytics and Crashlytics with them. A fresh clone, a contributor or a fork must
still build and run Debug without asking for a file. A folder outside the repo, rather than a copy per checkout,
lets every Orca worktree, the nightly beta and the release lanes find the files without a setup step.

**Rejected alternatives:**
- *Keep the plists in git:* they'd be public with the repo. Firebase's iOS API keys can be restricted, but the
  project IDs would still invite junk data.
- *Only `.gitignore` the repo path:* ignored files don't come with `git worktree add`, so each new worktree would
  need a copy before a Beta or Release build, and copies go stale when the config changes.
- *Copy or symlink into each worktree from `backlog-start` or a `post-checkout` hook:* one more step per
  workspace, and a git hook lives outside the repo, so it's set up again on every Mac.
- *An encrypted file in the repo:* a key to manage and share for a file that no build in the cloud needs.
- *The plist's contents in environment variables:* builds started from Xcode don't see the shell's environment.
- *Turning off user script sandboxing for the app target:* the phase can read its two declared inputs with
  sandboxing on.

**Consequence:**
- A new Mac needs the three files in `~/.config/keep/firebase/<Configuration>/` before a Beta or Release build
  (README, Private files). Debug runs without them.
- A Debug build from a fresh clone shows one warning about the missing config.
- If Beta or Release ever build in Xcode Cloud, the plist comes in as a secret environment variable that
  `ci_post_clone.sh` writes to the checkout path.
