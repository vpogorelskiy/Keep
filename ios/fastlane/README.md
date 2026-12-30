fastlane documentation
----

# Installation

Make sure you have the latest version of the Xcode command line tools installed:

```sh
xcode-select --install
```

For _fastlane_ installation instructions, see [Installing _fastlane_](https://docs.fastlane.tools/#installing-fastlane)

# Available Actions

## iOS

### ios build

```sh
[bundle exec] fastlane ios build
```

Incremental debug build for simulator — fast sanity check after changes

Builds for this worktree's simulator (created if missing, not booted). device:<name> overrides it

configuration:<Debug|Beta|Release> builds another configuration (default Debug); for_device:true builds unsigned for a device

### ios build_ui_tests

```sh
[bundle exec] fastlane ios build_ui_tests
```

Compile the app and its test targets without running anything. `build` skips the UI test target

Options as for `build`. Log: fastlane/test_output/logs/build-for-testing.log

### ios test_all

```sh
[bundle exec] fastlane ios test_all
```

Run the unit tests of the app and all SPM packages: UnitTests.xctestplan, one build

Log: fastlane/test_output/logs/unit-tests.log; result bundle: fastlane/test_output/unit/

Test lanes run on this worktree's simulator and shut it down afterwards

(device:<name> uses another simulator, keep_simulator:true leaves it booted)

Build and test lanes wait for each other across worktrees (lock:false skips that)

Test classes run in parallel (default: CPU cores - 2 workers): test_workers:<n> or env ET_TEST_WORKERS (1 = serial)

### ios ui_test_all

```sh
[bundle exec] fastlane ios ui_test_all
```

Run all UI test suites

### ios ui_test_suite

```sh
[bundle exec] fastlane ios ui_test_suite
```

Run UI test suites, or single tests of one suite

suite:<Suite>[,<Suite>...] runs whole suites; test:<testMethod>[,<testMethod>...] (with one suite)

re-runs only those tests. Output: fastlane/test_output/ui/<Suite>[/<tests>]/, with app-logs/

### ios affected_tests

```sh
[bundle exec] fastlane ios affected_tests
```

Show which tests the branch's changes affect since base:<ref> (default: the open PR's base branch, else the task's, else origin/main): unit targets + UI suites

Same selection as Xcode Cloud's PR run (ADR 0054). run:true compiles UI tests, runs affected units and one edited-feature UI suite; ask before more (ADR 0063)

### ios cloud_tests

```sh
[bundle exec] fastlane ios cloud_tests
```

Wait for the Xcode Cloud "PR Tests" run of the pushed HEAD (starts one if the push didn't), print failures

Cancelled by Apple (usage limit), errored, timed out or API down: local fallback compiles UI tests, runs affected units and one edited-feature UI suite; ask before more (ADR 0063)

local:true (or env ET_CLOUD_TESTS=off, or a PR into release/*) skips the cloud; fallback:false never runs locally; start:false only waits

base:<ref> as for affected_tests (default: the open PR's base branch, else the task's, else origin/main)

timeout_minutes:<n> (default 150; a full run takes ~50). Result bundles: fastlane/test_output/cloud/<run>/. ADR 0054

### ios cloud_status

```sh
[bundle exec] fastlane ios cloud_status
```

List Xcode Cloud runs of every workflow and worktree: queued and running first, then recent ones

Each line: run number, status, elapsed time (or duration and age), PR and branch, commit, workflow

limit:<n> runs to read (default 15); active:true shows only queued and running runs. Starts nothing

### ios screen_screenshots

```sh
[bundle exec] fastlane ios screen_screenshots
```

Capture screen screenshots (light + dark) on this worktree's own simulator

Options: screen:<Screen> state:<test method> appearance:light|dark|both device:<simulator name>

keep_simulator:true leaves the simulator booted afterwards (it is shut down by default)

Output: <worktree>/screenshots/<Screen>/<State> — <Light|Dark>.png (git-ignored)

### ios cleanup_worktree

```sh
[bundle exec] fastlane ios cleanup_worktree
```

Remove what this worktree leaves outside git: its simulator, its DerivedData, build and test output

Run before deleting the worktree. dry_run:true only lists what would be removed

### ios lint

```sh
[bundle exec] fastlane ios lint
```

Check the module graph, raw colors and glyph catalog, then Swift changed since the merge-base with the branch's base

(layout rules + SwiftLint, changed lines only). base:<ref> as for affected_tests

Rules: .claude/rules/ios/swift-style.md

### ios validate_icons

```sh
[bundle exec] fastlane ios validate_icons
```

Check category icon data: names/keywords in all 21 locales, default icons in the catalogue, golden queries

Runs scripts/validate_icon_metadata.py; also part of test_all and test_package for Icons/SQLiteStore

### ios test_package

```sh
[bundle exec] fastlane ios test_package
```

Run the unit tests of one or more SPM packages: their targets of UnitTests.xctestplan, one xcodebuild run,

in the worktree's DerivedData. package:<Dir> or packages:<DirA>,<DirB> (directory names; both may be given)

Log: fastlane/test_output/logs/<Dir>-tests.log, or packages-tests.log for several

Test classes run in parallel like test_all: test_workers:<n> or env ET_TEST_WORKERS (1 = serial)

Options: configuration:Release builds optimized (benchmarks), with testability kept on, in each package's folder

### ios store_screenshots

```sh
[bundle exec] fastlane ios store_screenshots
```

App Store screenshots of every store language, composed and checked; uploads nothing (KEEP-037)

Captures AppStoreScreenshotTests per language on this worktree's iPhone 17 with generated data

(scripts/store_screenshots/make_fixtures.py), then composes the Penpot layout at 6.9" and 6.3"

(compose.swift) into fastlane/screenshots/<locale>/ and checks count, sizes and alpha. About 4 min a language

languages:<a,b> (default: all of scripts/store_screenshots/languages.json); capture:false recomposes from

the last captures (fastlane/test_output/store_screenshots/captures); keep_simulator:true leaves it booted

### ios build_number

```sh
[bundle exec] fastlane ios build_number
```

Reserve and print the next build number of app:beta (default) or app:release, without building or uploading

beta and release reserve theirs the same way: machine-wide lock, max(App Store Connect, this Mac, project) + 1

An unused number leaves a gap, which App Store Connect accepts. Fails when App Store Connect can't be read

### ios archive

```sh
[bundle exec] fastlane ios archive
```

Signed App Store archive and .ipa of app:beta (default) or app:release in fastlane/build, without uploading

Checks signing and the project after build changes. Keeps the committed build number; reserves none

### ios beta

```sh
[bundle exec] fastlane ios beta
```

Run all UI tests, then build and upload to TestFlight

A UI test failure stops the lane before a build number is reserved (skip_ui_tests:true skips the run)

Build number: reserved like build_number app:beta, passed to xcodebuild; the Xcode project doesn't change

Waits for processing (5-20 min); skip_distribution:true returns once "What to Test" is set instead

The internal group "Close circle" gets every build through its automatic distribution ("Automatic for Xcode builds" covers fastlane uploads); no lane assigns it

TestFlight "What to Test": changelog:"text" or changelog_file:<path relative to ios/fastlane>

### ios nightly_beta

```sh
[bundle exec] fastlane ios nightly_beta
```

Nightly TestFlight upload of this worktree's HEAD, only when the app changed since the last nightly/* tag

Runs from ios/scripts/nightly/nightly_beta.sh (launchd) in a dedicated worktree on origin/skip (until KEEP-141); runbook doc/NIGHTLY_BETA.md

Changes = non-merge commits touching ios/ (except ios/doc/) or shared/. None: exits successfully before any test or build

Otherwise the full suites locally (test_all, ui_test_all; not the affected selection or Xcode Cloud), then like beta with generated "What to Test"; then tags HEAD nightly/keep-<version>-<build> and pushes the tag

UI tests still run after a unit failure. Either failure creates/updates a nightly-fix task on main, to be fixed on skip, and starts a plan-only Orca workspace

Any failure tags nothing, so the next run covers all pending changes. dry_run:true prints the notes and stops before the tests

bootstrap:true creates the first tag (latest TestFlight build number) on HEAD, or on commit:<ref>, without building

### ios check_release_links

```sh
[bundle exec] fastlane ios check_release_links
```

Fails while the KEEP_APP_STORE_ID build setting still holds its placeholder. `release` runs it first

### ios check_metadata

```sh
[bundle exec] fastlane ios check_metadata
```

Check the tracked App Store listing offline: every store language, Apple's length limits, age rating, tips

Files: fastlane/metadata/, fastlane/age_rating.json, fastlane/in_app_purchases.yml

### ios upload_metadata

```sh
[bundle exec] fastlane ios upload_metadata
```

Upload the Release app's listing from fastlane/metadata/: texts, categories, age rating, App Review information

Never uploads a build or screenshots and never submits for review. dry_run:true only lists the differences

Review contact: env KEEP_REVIEW_FIRST_NAME, KEEP_REVIEW_LAST_NAME, KEEP_REVIEW_PHONE, KEEP_REVIEW_EMAIL

### ios upload_tips

```sh
[bundle exec] fastlane ios upload_tips
```

Create or update the tip purchases from fastlane/in_app_purchases.yml in the Release and Beta apps

app:release or app:beta for one of them. dry_run:true only lists what would change

A product ID can't be used again once created, even after deleting the purchase

### ios verify_metadata

```sh
[bundle exec] fastlane ios verify_metadata
```

Read App Store Connect back and fail on any difference from the tracked listing and tips

tips:false checks only the listing; app:release or app:beta limits the tips to one app

### ios upload_screenshots

```sh
[bundle exec] fastlane ios upload_screenshots
```

Upload the App Store screenshots in fastlane/screenshots/<locale>/ to the Release app's editable version

Checks the local set first (14 per store language, store sizes, no alpha) and replaces each language's

screenshots. Never uploads a build or metadata, never submits. dry_run:true only lists what App Store Connect

holds. Afterwards reads it back and fails unless every language has 7 screenshots in each of the 2 sizes

### ios release

```sh
[bundle exec] fastlane ios release
```

App Store upload of a release/ios-<x.y.z> branch (ADR 0068): checks, all unit and UI tests, build, upload, tag

Refuses a dirty tree, another branch, a branch version other than MARKETING_VERSION, a HEAD that isn't the

branch's head on origin, and the KEEP_APP_STORE_ID placeholder. Then test_all + ui_test_all (skip_tests:true skips)

Build number reserved like build_number app:release (ADR 0043). pilot uploads and waits for processing, then the lane

tags the built commit ios/<x.y.z>+<build> and pushes the tag. Never submits: App Review is submitted by hand

dry_run:true runs the checks only

### ios tag_approved_release

```sh
[bundle exec] fastlane ios tag_approved_release
```

After App Review approves version:<x.y.z>: tag the approved build's commit ios/v<x.y.z> and push the tag (ADR 0068)

Reads the version's build from App Store Connect and finds its commit through ios/<x.y.z>+<build>; stops when

that tag is missing or ios/v<x.y.z> marks another commit (tags are never moved). dry_run:true tags nothing

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).
