---
id: KEEP-203
title: 'Swift packages by app: shared/, ios/ and android/ folders'
status: Done
assignee:
  - '@claude'
created_date: '2026-12-29T10:10:00Z'
updated_date: '2026-12-30T21:40:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-142
  - KEEP-144
  - KEEP-145
references:
  - ios/doc/decisions/0083-shared-packages-android-ci.md
  - ios/doc/decisions/0084-android-composition-root-and-local-space.md
  - https://github.com/vpogorelskiy/Keep/pull/33
type: chore
project: shared
ordinal: 145000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
**Base branch:** `skip` (label `skip-branch`).

### Why
Skip put Swift code in three places by accident of history: shared packages stayed in `ios/Packages`, two packages only Android ships (`LocalFileStorage`, KEEP-142's `SharedFileStorage`) joined them there, and `android/` has Swift in both `Sources/` and `SharedPackages/`. The folder should say which app ships a package.

### Goal
```
shared/Packages/   Core, *Api, SQLiteStore, AutomergeStore, features both apps use, TestSupport, PreviewMocks
ios/Packages/      AppUI, Integration, AppleFileStorage, AppleSystemUI, AppLock, WalletPayments, DevTools,
                   and the features not ported yet
android/
  Package.swift    one manifest for all Android modules
  Sources/         Keep (the app), the Android-only storage modules, the build check
  Tests/
  Android/         the Gradle project (it expects Package.swift one level up)
```

### Rules (checked by `check_module_graph.py`)
- `shared/` depends on neither `ios/` nor `android/`; those two never depend on each other.
- Everything in `shared/` builds for Android (TestSupport and PreviewMocks: only what they need to). A feature moves there, in a move-only commit, when its Android screen is ported.
- Location replaces the name lists in the script (`SHARED_SERVICES`) where it can.

### Scope
1. **Move** the packages with `git mv`. Keep the `Packages` level, so links between shared packages stay the same.
2. **Android modules:** `LocalFileStorage` and KEEP-142's document storage become targets of `android/Package.swift`, tests in `android/Tests`, run by `android/scripts/test.sh` and CI. Integration's `SharedDocumentStoreTests` moves with them. Name without "Shared": `DocumentFileStorage` (unless KEEP-142 already renamed it).
3. **Umbrella** (`android/SharedPackages`, ADR 0083): try it as a target and product of `android/Package.swift`, which drops the second `Package.resolved`. If that doesn't build on CI's Linux runner, keep a package of its own and record why.
4. **AppLock:** split `AppLockApi` into a package in `shared/`; Face ID and the window cover stay in iOS.
5. **Paths:** about 45 files outside the packages name `ios/Packages` (see Risk).
6. **Docs:** an ADR with the rejected alternatives, amendments to 0083 and 0084, root/ios/android `AGENTS.md`, ARCHITECTURE, READMEs, the `ios-add-feature-module` skill.

### Risk: checks that silently look at less
These look in `ios/Packages` and would still pass after a move while skipping `shared/`: SwiftLint, the unit test discovery and cleanup in the Fastfile, `test_selection.py`, `check_module_graph.py`, `check_raw_colors.py`, `scripts/xcstrings_io.py` and the other scripts, the path filter in `android.yml`, `env.sh` (it restores `Package.resolved`), `.gitignore` (catalogue icons), the `paths:` of `.claude/rules/`. The files filter of Xcode Cloud's "PR Tests" (ADR 0054) is set by hand and needs `shared/` before KEEP-141.

### Notes
- Start when KEEP-142, 144 and 145 are merged and no other branch that touches packages is open. Two commits: the pure move, then the path fixes.
- Simulated on 2026-12-29 (33 packages, 1,002 files): no new content conflicts with the open branches, only file-location prompts for added files. Edits to the manifests' relative paths weren't simulated.
- `android/.gitignore` ignores `Packages/`, so a folder `android/Packages` would never be committed.
- Unknown until tried: Xcode workspace and test plans referring to packages outside `ios/`.
- Out of scope: About and Settings depend on Monetization (StoreKit). They can't move to `shared/` until it has an Api package; KEEP-146 needs that.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Packages both apps ship are in shared/Packages, iOS-only ones and features not ported yet in ios/Packages, and all Swift code of android/ is under one Package.swift in Sources/ and Tests/
- [x] #2 Lint fails when shared/ depends on ios/ or android/, when ios/ and android/ depend on each other, and when a package in shared/ doesn't build for Android; each rule has a test
- [x] #3 Before and after the move, the numbers of unit tests run, Swift files linted, string catalogs checked and Android tests run are the same, apart from tests that moved platform; both sets of numbers are in the notes
- [x] #4 fastlane build, test_all, lint and build_ui_tests pass, the Android app builds and starts, and the Android CI run passes
- [x] #5 Every paths: glob in .claude/rules matches files again, and the Xcode Cloud files filter that KEEP-141 needs is written down in ADR 0054 and in KEEP-141
- [x] #6 An ADR records the folders, the rules and the rejected alternatives; AGENTS.md files, ARCHITECTURE and the feature-module skill use the new paths
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [x] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [x] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [x] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
### Where packages go
- `shared/Packages` (40): Core (Analytics, Assets, CoreDomain, CoreUI, CoreUtilities, Icons); all 18 feature `*Api`; Accounts, Budgets, Categories, Favorites, Overview, SharedAccess, Tags, Transactions; Services AppLockApi (new), AppReview, AutomergeStore, AutomergeStoreApi, SQLiteStore, StorageApi; Support TestSupport, PreviewMocks.
- `ios/Packages` (17): AppUI, Integration; About, Currencies, Export, Help, IconPicker, IntroGuide, Recurring, Settings, VoiceInput, WalletPayments; AppleFileStorage, AppleSystemUI, AppLock, Monetization; DevTools.
- `android/Sources`: LocalFileStorage, DocumentFileStorage. `android/Tests`: LocalFileStorageTests, DocumentFileStorageTests, SharedDocumentStoreTests (a target of its own: it imports Automerge, which the storage rule forbids in DocumentFileStorage's tests). Integration drops its dependency on the two packages (only that test imports them).

### Phases
0. **Baseline** (before any move), written to the notes: unit tests run (`test_all`), Swift files linted (SwiftLint and `check_swift_style`), files scanned by `check_raw_colors`, string catalogs checked, packages discovered by `test_selection`, Android tests per target (CI run on `skip`).
1. **Move** (commit 1, `git mv` only; does not build on its own, pushed together with commit 2).
2. **iOS paths** (commit 2): manifests' relative paths, AppLockApi split (Package.swift, imports unchanged), workspace, project.xcproj path strings (no IDs), UnitTests/CI test plans, Integration manifest.
3. **Android**: `android/Package.swift` gets the two storage targets and three test targets; `test.sh`, `android.yml`, `env.sh`, `record-roundtrip-fixture.sh`, `material_symbols.py`.
   Umbrella: try a `SharedPackages` target and product in `android/Package.swift`; `build-packages.sh` builds only that target. If it fails locally or on CI's Linux, keep `android/SharedPackages` and record why (AC #1 then has this one exception).
4. **Checks that would silently look at less**, each with a test where the script has tests:
   - `check_module_graph.py`: repo root; folder rules; location replaces SHARED_SERVICES; storage and Apple-only rules also cover `android/Sources`.
   - `.swiftlint.yml`, `check_swift_style.py` (SOURCE_DIRS, the `ios/` filter of changed files, the edit hook's IOS_ROOT check), `check_raw_colors.py`.
   - `test_selection.py` (skips everything outside `ios/`), Fastfile (package discovery, cleanup, lint file list) and `NIGHTLY_PATHSPEC` (not in the task's list: a change in `shared/` alone would ship no nightly).
   - `xcstrings_io.py`, `check_xcstrings_locales.py`, `merge_icons.py`, `validate_icon_metadata.py`, `fetch_currencies.py`, `scripts/icons/generate_ios.py`, `check_glyph_catalog.py`, `migrate_regional_to_base.py`, `update_xcstrings.py`, `.gitignore`.
   - Tests that climb to repo files (ColorTokenTests, AboutTests): `shared/Packages` has the same depth; fix comments, confirm they run and are not skipped.
   - SwiftLint covers the two moved storage targets only. `android/Sources/Keep` is not linted today; linting it is a follow-up.
5. **Docs**: ADR 0087 (folders, rules, rejected alternatives), amend 0083 and 0084; Xcode Cloud files filter in ADR 0054 and KEEP-141; AGENTS.md files, ARCHITECTURE, READMEs, `.claude/rules` globs, `ios-add-feature-module` and the other skills naming the paths, docs/contracts, design docs.

### Failure paths
No app behaviour changes, so no new user-facing errors or logging. What can fail is the build and tooling:
- A check passes while looking at fewer files → baseline vs after counts (AC #3).
- Xcode doesn't accept package references outside `ios/` (workspace, test plans, project) → stop and ask before choosing another layout.
- `skip android test` of the whole `android` package fails (it also compiles the app target) → stop and ask.
- Skip keeps stale copies of moved packages → delete `android/.build`.

### Tests per AC
1. `fastlane build` + Android build; `git ls-files` shows no Swift in `android/` outside `Sources/`, `Tests/` (and the umbrella, if kept).
2. New cases in `test_check_module_graph.py`: shared→ios, shared→android, ios→android, android→ios, shared package without an Android part.
3. Phase 0 counts compared with the same commands after; both in the notes.
4. `fastlane build`, `test_all`, `lint`, `build_ui_tests`; `android/scripts/build.sh` and `run.sh` on the emulator; the PR's Android run; script tests (`ios/scripts/tests`, fastlane ruby tests).
5. A script run over every `paths:` glob asserting at least one match; ADR 0054 and KEEP-141 text.
6. `git grep 'ios/Packages'` leaves only real iOS packages and history (old ADRs, archive, backlog).

### Open
- KEEP-152 (draft PR #27, into `skip`) is still open and touches `android/`; the task says to start when no such branch is open. Proposal: go ahead; KEEP-152 rebases onto the move.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Implemented 2026-12-30. Two code commits: the pure move (1305 renames; doesn't build on its own), then manifests, checks and docs.

**Numbers, before → after the move**

| Check | Before | After | Difference |
|---|---|---|---|
| iOS unit tests (`test_all`) | 3219 (3215 passed, 4 skipped) | 3131 (3127 passed, 4 skipped) | 88 moved to Android: DocumentFileStorage 63, LocalFileStorage 9, Integration's SharedDocumentStoreTests 16. Compared by test name: nothing else is gone or new |
| Android tests: CoreDomain / CoreUtilities / SQLiteStore / AutomergeStore | 135 / 67 / 376 / 143 | 135 / 67 / 376 / 143 | none |
| Android tests: storage modules | 9 + 63 | 88 in `AndroidTests` | the 16 SharedDocumentStoreTests joined |
| Files SwiftLint reads | 957 (337 violations, 17 serious) | 956 (same 337 and 17) | manifests of the two storage packages gone, AppLockApi's new |
| Raw color check | 776 | 775 | manifests, as above |
| Style check, identifier sources | 1455 | 1436 | the storage packages' sources and tests, SharedDocumentStoreTests, manifests |
| Packages in `test_selection` (with tests) | 58 (36) | 57 (34) | two storage packages gone, AppLockApi new |
| String catalogs | 27 | 27 | same set |

The "before" Android numbers are from the CI run on `skip` (52768680500), the "after" ones from the local emulator (arm64).

**Differences from the plan**
- One Android test target, `AndroidTests`, with a folder per module, instead of three: SwiftPM builds a runner per test target and `skip android test` runs only one of them and still passes (9 of 88 tests ran). Lint now fails on a second test target.
- The umbrella works as a target of `android/Package.swift`; `android/SharedPackages` and its `Package.resolved` are gone. Its build also compiles the app module.
- More scripts named the old paths than the task lists: `DesignTokens/generate_colorsets.py`, `generate_split_symbol.py`, `store_screenshots/make_fixtures.py`, `mockup_texts.py`, and the Ruby test `app_store_metadata_test.rb`.
- The nightly's path filter (`NIGHTLY_PATHSPEC`) now includes `shared/`.
- The PR opens as a draft, because AC #4 needs its Android run; it's marked ready once that passes.

**Checked locally:** `fastlane build`, `test_all`, `build_ui_tests`, `lint`; script tests (139 + 49) and the fastlane Ruby tests; `build-packages.sh aarch64`; the Android tests above; `run.sh`: the app builds, starts on the emulator and shows Home. All 42 `paths:` globs in `.claude/rules` match files.

DoD #2: no screen changes, so no screenshots; the UI tests compile.

**Follow-up to decide:** SwiftLint for `android/Sources/Keep`, which isn't linted (it wasn't before either).

PR #33, Android run 52778738411 (2026-12-30) green: build for arm64, armv7 and x86_64 on Linux, so the umbrella target works there too; tests CoreDomain 135, CoreUtilities 67, SQLiteStore 376 (1 skipped), AutomergeStore 143 (2 skipped), `android` 88.

`affected_tests run:true` for the PR: all unit tests again, 3131 run, 0 failed, 4 skipped; UI tests compile. The lane selects every UI suite (all feature packages moved) and leaves the choice to the user (ADR 0063): no UI test has been run.

Review full 2026-12-30: 0 Critical, 10 Important (5 comments, 3 silent-failure, 1 test-gap, 1 project-rule), 7 Advisory; added: lint for Android modules without a rule, Android test files outside `AndroidTests`' folders and committed lock files that pin Skip; tests that every folder is read (style and color checks, SwiftLint config, string catalogs, nightly path filter, pin scripts)

All 17 fixed. The Important ones that weren't docs:
- `CoreDomain/Package.resolved`, written by an Android build, was committed by accident; removed.
- `build-automerge.sh` and `prepare-grdb.sh` compared pins only in `ios/`, so the lock files of AutomergeStore and SQLiteStore weren't read any more. Both scripts are part of their cache key, so Automerge and GRDB are prepared once more on each machine and in CI.
- `check_module_graph.py` treated an unknown folder in `android/Sources` as the app and didn't read test files outside a module's folder.

Checked: `fastlane lint`, script tests (151 + 53), the nightly and release Ruby tests. Not run after the fixes, on the user's request: iOS tests, UI tests and local Android tests. The only app or package change is one comment in a CoreUI test.

**Flattened, 2026-12-30 (user's decision):** `shared/Packages/<Group>/<Package>` is now `shared/<Group>/<Package>`; where the description, AC #1, the plan and the notes above say `shared/Packages`, read `shared/`. `ios/Packages` stays, because `ios/` also holds the app and its tests. One commit only renames (1284 files), the next fixes the paths.
- The check counts are the same before and after: raw colors 775, identifier sources 1436, `test_selection` 57 (34 with tests), catalogs 27, SwiftLint 956 files (337 violations).
- SwiftLint's custom rules matched `/Packages/`, so they'd have skipped `shared/`; a temporary file with violations in `shared/` confirms that they still apply.
- Found on the way: SwiftLint's `**/.build` exclusion only works inside `ios/`, so a whole-codebase run read the build folders in `shared/` (5067 files). Excluded now.
- Checked: `fastlane build`, `lint`, script tests (151 + 53), `build-packages.sh aarch64`. The iOS unit and UI tests run later, when the user asks.

iOS unit tests on the last code commit (b3a65cf45), 2026-12-30: `test_all` three times. Run 3 is clean: 3127 passed, 4 skipped, 0 failed. Run 1 crashed in OverviewViewModelTests.testWeekLoadsTheWeekOfTheFirstWeekdaySetting (data race in the test helper MockTransactionAggregates; fix goes into KEEP-201). Run 2 failed DocumentOpenFailureTests.testCancelOpening_WhileWaitingForTheFile_LeavesTheStoreUnavailable with timedOut, most likely a gap in AutomergeStoreImpl.runCancellableOpen: a Cancel before cancelCurrentOpen is set is lost. Both are in code this task only moved or did not touch. UI: AppLaunchUITests 7 passed; the other suites are left to the nightly (user).
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
A Swift package's folder now says which app ships it: `shared/` both, `ios/Packages` only iOS, `android/Package.swift` only Android. No app behaviour changes.

**What changed**
- 40 packages moved to `shared/`; 17 stay in `ios/Packages`. `AppLockApi` is a package of its own in `shared/`.
- `android/Package.swift` is one manifest for the app, `LocalFileStorage`, `DocumentFileStorage` and the umbrella `SharedPackages`, with one test target.
- `check_module_graph.py` checks the folder rules, in manifests and imports: `shared/` depends on neither app folder, `ios/` and `android/` not on each other, and everything in `shared/` builds for Android.
- SwiftLint, the other checks, test selection, Fastfile, Android CI and scripts look in the new folders.
- ADR 0087; ADRs 0054, 0080, 0083 and 0084, AGENTS.md files, ARCHITECTURE, rules and skills updated.

**Why:** shared and Android-only packages were in `ios/Packages`, and only a name list in a script said which was which.

**Verified:** the same tests run as before, compared by name; 88 storage tests moved from iOS to Android. Numbers are in the notes. After the review fixes and the flattening of `shared/Packages`: iOS and Android builds, lint and script tests; the iOS unit and UI tests are still to run.

**To know**
- The storage modules' tests run only on Android now.
- Xcode Cloud's files filter needs `shared/` before KEEP-141 merges `skip` (ADR 0054, noted in KEEP-141).
- Open branches on `skip` (KEEP-152) have to take the move in.
<!-- SECTION:FINAL_SUMMARY:END -->
