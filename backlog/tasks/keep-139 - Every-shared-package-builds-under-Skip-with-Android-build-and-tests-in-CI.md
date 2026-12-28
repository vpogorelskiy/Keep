---
id: KEEP-139
title: Foundation packages build under Skip, with Android build and tests in CI
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:27:00Z'
updated_date: '2026-12-28T12:01:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-113
  - KEEP-119
  - KEEP-130
  - KEEP-131
  - KEEP-133
  - KEEP-137
references:
  - https://skip.dev/docs/dependencies/
  - https://skip.dev/docs/platformcustomization/
  - https://github.com/vpogorelskiy/Keep/pull/26
type: chore
project: android
ordinal: 17000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3, after a go. **Base branch:** `skip` (label `skip-branch`).

### Goal
The foundation packages have the skipstone plugin and `Skip/skip.yml` (Fuse) and build for Android. Their unit tests run on an emulator in CI. iOS is unaffected.

### Scope
1. **Packages:** Core (CoreDomain, CoreUtilities, CoreUI, Palette, Assets, Icons, Analytics facade), StorageApi, SQLiteStore, the sync-document core and every `*Api` package.
   - Feature implementation packages are made to build under Skip in their screen tasks, once their view models are Combine-free (KEEP-134 to KEEP-136).
   - iOS-only packages stay out: WalletPayments, the iCloud provider, and the StoreKit and LocalAuthentication implementations. Android gets its own implementations through Integration.
2. **Dependencies:** Android-only ones (Automerge core from KEEP-130, bundled SQLite from KEEP-131, SkipFuseUI) are gated so iOS resolves exactly what it does today.
3. **Tests:** `skip android test` for CoreDomain, SQLiteStore and the sync-document core. Exclude anything iOS-only explicitly, with a reason.
4. **CI:** an Android job (build plus those tests) on PRs into `skip`, later `main`. Record its duration and cost; decide in the plan whether it runs on every PR or only on paths that affect Android.
5. **Lint:** a package that Android uses can't add an iOS-only dependency without failing the graph check (extends KEEP-119 and KEEP-137).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Core, StorageApi, SQLiteStore, the sync-document core and every *Api package have skip.yml and the skipstone plugin and build with skip android build; the iOS-only packages are listed in android/README.md with the reason
- [x] #2 skip android test passes for CoreDomain, SQLiteStore and the sync-document core; exclusions are listed with a reason
- [x] #3 CI runs the Android build and those tests on PRs into skip
- [x] #4 fastlane build, test_all and lint stay green and Package.resolved for iOS is unchanged apart from the Skip packages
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
One PR into `skip`, one commit per phase. KEEP-136 merges first; the phases before the merge touch none of its files.

### State today
- With the Android block already: every Core package, StorageApi, SQLiteStore, AutomergeStore, 6 `*Api` packages (Accounts, Categories, Currencies, IconPicker, Recurring, Transactions) and the Transactions feature.
- Missing: AutomergeStoreApi and 12 `*Api` packages (About, Budgets, Export, Favorites, Help, IntroGuide, Overview, Settings, SharedAccess, Tags, VoiceInput, WalletPayments), plus the `AppLockApi` target inside AppLock, which SettingsApi uses.
- IntroGuideApi and SharedAccessApi still import Combine; KEEP-136 removes it.
- The repository is public, so GitHub's standard runners are free. It has no GitHub workflow yet.
- GitHub's arm64 Macs can't run an Android emulator (no nested virtualization), so the tests need a Linux runner (x86_64, KVM). Skip publishes a Linux tool and its own CI runs this way. Keep has never been built on Linux.

### Decisions to approve
1. **One umbrella package builds everything:** `android/SharedPackages/`, a package that depends on every package with the Android block. `android/scripts/build-packages.sh` runs `skip android build` on it, locally and in CI. Building Icons alone fails with "no such module 'SwiftUI'" (0 of 12 clean builds in KEEP-196, a Skip module-alias problem), and CategoriesApi fails at random. Probe on 2026-12-25 with 15 packages, both of those included: 4 of 4 clean arm64 builds pass, about 35 s of compiling and 77 s in all for the one timed in full. AC #1 is therefore proven through the umbrella, not by a separate build of each package. Rejected: a build per package (compiles the same dependencies again each time, and flaky).
2. **CI is GitHub Actions on `ubuntu-24.04`,** `.github/workflows/android.yml`, on PRs into `skip` and on pushes to `skip` (added 2026-12-28 after the review: a PR can only restore caches of its own or of its base branch, and it catches PRs that break only together). Rejected: Xcode Cloud (no emulator, uses the iOS hours); a self-hosted Mac (a public repository would run strangers' PR code on it).
3. **It runs on paths, not on every PR:** `ios/Packages/**`, `ios/**/Package.resolved` (the scripts read the workspace's pins), `android/**`, `scripts/merge_icons.py` and the workflow, without Markdown. A list of only the Android packages would save free minutes and could go stale.
4. **Two parallel jobs:** *build* compiles the umbrella for arm64-v8a and armeabi-v7a; *test* builds x86_64 and runs the tests on an API 34 emulator. This closes the "x86_64 never run" gap; armeabi-v7a stays build-checked.
5. **Tests in CI:** CoreDomain, SQLiteStore, AutomergeStore, and CoreUtilities (from the KEEP-113 note).
6. **The app's APK is not built in CI yet.** The umbrella includes Transactions, so only the shell's own sources in `android/Sources` stay uncovered. KEEP-140 adds the APK when the shell is a real app.
7. **The branch is pushed before the PR,** with a temporary `push` trigger, because a workflow can only be tried on GitHub. The trigger is removed before the draft PR opens.

### Phases
- **Phase 1, Linux proof (before KEEP-136 merges):** the umbrella with today's packages and `build-packages.sh`; make `env.sh`, `build-automerge.sh` and `prepare-grdb.sh` find the SDK and NDK on Linux; the workflow. Actions pinned by commit, `contents: read`, no secrets, a job timeout, superseded runs cancelled. Skip, Swift and SDK versions pinned to `android/README.md`. The Automerge core is cached under `build-automerge.sh --key`, GRDB under the same kind of key (`prepare-grdb.sh` gets `--key`).
  If the packages can't be built on Linux, stop and ask. The likely fallback is compiling on a macOS runner and running the tests on Linux.
- **Phase 2, Api packages without Combine:** the gated block and `Skip/skip.yml` for AutomergeStoreApi, the `AppLockApi` target only, and 10 `*Api` packages; add them to the umbrella. Compile fixes stay behind the existing patterns (`android/AGENTS.md`), so the Apple branch doesn't change. SkipFuseUI is declared only where no dependency brings it.
- **Phase 3, merge `origin/skip` once KEEP-136 is merged:** `git merge origin/skip`, no rebase. Its manifest changes win; CombineCompat leaves the umbrella. Then IntroGuideApi and SharedAccessApi. If KEEP-136 isn't merged by then, the task waits here.
- **Phase 4, CoreUtilities on Android:** its tests compile (`Foundation.UserDefaults`, async set-up) and run in CI. Changed while working: Foundation there already formats JPY and KWD correctly and only HUF differs, so `CurrencyFormatter` takes the digits from `Amount.fractionDigits` on Android only. CoreUtilities depends on CoreDomain for that. The unused `parse` is removed. The iOS output doesn't change.
- **Phase 5, lint:** `check_module_graph.py` learns the Android set. It fails when
  - a Core, `*Api` or shared storage package lacks the block or `skip.yml`;
  - an Android package's sources depend on a package outside the set, or on an external package that isn't on a short allow-list (Factory, GRDB, automerge-swift);
  - a Skip dependency sits outside the gated block;
  - the umbrella and the set differ (`TestSupport` has a block without skipstone, so it isn't in the set).
- **Phase 6, docs:** ADR 0083 (decisions 1 to 4, 6), an amendment to ADR 0075 (`skip` has Android CI now), the root `AGENTS.md` (The `skip` branch → CI), `android/AGENTS.md`, `android/README.md` (iOS-only packages with reasons, test exclusions, ABI gaps, CI), the module-rules text in ARCHITECTURE. CI duration and cost go into the notes.

**iOS-only, listed in the README:** AppleFileStorage, AppleSystemUI, WalletPayments, AppLock's implementation, Monetization, AppReview, Integration, AppUI, DevTools. The other feature implementations follow in their screen tasks.

## Failure paths
No app behaviour or error UI changes. The failures are in the build and CI:
- **Downloads fail** (SDK, sqlite.org, crates): the job fails with the script's message; the caches make this rarer. SQLite's hash check stays.
- **A patch no longer applies** after a GRDB or Automerge update: the script stops and names the patch; CI shows it on the PR.
- **The emulator doesn't start or hangs:** the job times out and fails. No automatic retry of tests, so a flaky test stays visible.
- **No tests ran:** the test step fails when a package reports 0 tests.
- **No private icons on the runner:** cards only with placeholders, as in a fresh clone.
- **Unknown currency code on Android:** whatever `Amount.fractionDigits` returns for it.

## Tests per AC
- **#1:** `build-packages.sh` passes from a clean build folder, locally (arm64) and in CI (arm64, armv7, x86_64); the phase 5 lint proves that no package is missing; the README list is reviewed against it.
- **#2:** `test.sh` for CoreDomain, SQLiteStore, AutomergeStore and CoreUtilities on the local arm64 emulator and the CI x86_64 one. Exclusions today: 2 opt-in benchmarks, the fixture recorder, the CryptoKit comparison and an Apple-only currency check in AmountTests.
- **#3:** the workflow is green on this task's own PR into `skip`; a deliberately broken test turns it red once, on the branch, and is then removed.
- **#4:** `fastlane build`, `lint` and one `test_all` at the end; `git diff origin/skip -- '*Package.resolved'` is empty.
- **Lint:** new cases in `test_check_module_graph.py`, one per rule, plus a passing one.
- **CurrencyFormatter:** literal tests for JPY (0), USD (2) and KWD (3), on both platforms.
- **DoD #2:** n/a, no screen changes. PRs into `skip` get no Xcode Cloud run.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22 (KEEP-113 go, ADR 0080): Also: CI build of the Automerge core cached under build-automerge.sh --key (KEEP-130); CoreUtilities tests and CurrencyFormatter on Android; record the iOS-only gaps of x86_64 and armeabi-v7a (build-checked only).

2026-12-25: plan approved by the user, including pushing the branch before the PR to try the workflow.

Phase 1 (2026-12-25): umbrella android/SharedPackages (17 packages), build-packages.sh, Linux support in the scripts, .github/workflows/android.yml (temporary push trigger). Local: aarch64, armv7, x86_64 build; CoreDomain 135, SQLiteStore 376 (1 skipped), AutomergeStore 123 (2 skipped) on the arm64 emulator, 0 failures. CI run 51816547450 green on the first try with the same counts on x86_64: 13.5 min wall (build job 8.7, test job 13.5; SDK setup 73 s, build 5-7 min, emulator tests 6.8 min), no build cache yet besides Automerge and GRDB; free (public repo). The umbrella's Package.resolved is seeded from android/Package.resolved, otherwise it resolves newer Skip releases than the app.

Phase 2 (2026-12-25): gated block and skip.yml for AutomergeStoreApi, AppLockApi and the 10 Combine-free Api packages; umbrella now 29 packages. No compile fixes were needed. Only ExportApi declares SkipFuseUI itself. Android aarch64 build passes; fastlane build and lint pass; test_package AppLock,HelpApi 54 passed; no iOS Package.resolved change.

Phase 2 CI run 51819309856 green (10.5 min): all 29 packages build for arm64, armv7 and x86_64 on Linux; same test counts as phase 1. Waiting for KEEP-136 to merge into skip before phase 3 (2026-12-26).

Review light 2026-12-28: 0 Critical, 3 Important (2 other, 1 comments), 3 Advisory; added: none

All three fixed: android.yml also watches ios/**/Package.resolved and runs on pushes to skip (approved by the user), and the umbrella's comment names TestSupport as the exception. The first two need judgment; the third becomes part of the phase 5 umbrella check. Still to prove with the broken-test check: skip android test returns an error code when a test fails, which test.sh relies on.

Phase 3 (2026-12-28): origin/skip with KEEP-136 merged in, no conflicts; CombineCompat left the umbrella, IntroGuideApi and SharedAccessApi joined it (30 packages). Both declare SkipFuseUI themselves: nothing they depend on brings it. Umbrella pins seeded from android/Package.resolved again (OpenCombine gone). Android aarch64 build, fastlane build, lint and test_package IntroGuide,SharedAccess,CoreUtilities pass.

Phase 4 (2026-12-28): CoreUtilities' tests run on Android (67, 0 failures) and are in CI. The expected cause was wrong: Android's Foundation already formats JPY and KWD with the right digits; of the 63 currencies checked (every special one in Amount's table plus 8 common) only HUF differed (2 digits, iOS 0). CurrencyFormatter takes the digits from Amount.fractionDigits on Android only. CurrencyFormatter.parse removed: no caller, and it always returned nil on Android. Excluded there: two NotificationCenter tests (removeObserver can't be overridden) and the comparison with the iOS 17 compact fallback.

Phase 5 (2026-12-28): the Android rules in check_module_graph.py with one test per rule; it reads 30 packages. TestSupport needs no exception: its block doesn't add skipstone.

Phase 6 (2026-12-28): ADR 0083, amendment to ADR 0075, AGENTS.md, android/AGENTS.md, android/README.md (iOS-only packages, test exclusions, CI), ARCHITECTURE. iOS: fastlane build, lint and test_all pass; no iOS Package.resolved change against origin/skip.

skip android test returns an error code when a test fails (seen locally with a failing CoreUtilities test), so test.sh catches it.

Broken-test check (2026-12-28): CI run 52285355714 red because of one deliberately failing CoreDomain test (136 run, 1 failed); the other packages still ran and passed (CoreUtilities 67, SQLiteStore 376, AutomergeStore 123). Reverted, and the temporary branch trigger removed. The debug APK builds locally (android/scripts/build.sh).

CI run 52287559203, the first one triggered by the PR (2026-12-28): green in 19 min without caches; CoreDomain 135, CoreUtilities 67, SQLiteStore 376 (1 skipped), AutomergeStore 123 (2 skipped), 0 failures. DoD #2 n/a: no screen changes. No cloud_tests: PRs into skip get no Xcode Cloud run; test_all ran locally.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Every shared package builds for Android, and CI checks it on PRs into `skip`.

**What:** the last 14 targets (12 `*Api` packages, AutomergeStoreApi, AppLockApi) got the gated Android block and skip.yml. The umbrella `android/SharedPackages` builds all 30 Android packages in one graph, because some fail on their own (KEEP-196). GitHub Actions (`.github/workflows/android.yml`, Linux) builds them for three ABIs and runs the tests of CoreDomain, CoreUtilities, SQLiteStore and AutomergeStore on an emulator, on PRs into `skip` and on pushes to it. `check_module_graph.py` keeps the set complete and free of iOS-only dependencies. On Android HUF now shows no decimals, as on iOS; the unused `CurrencyFormatter.parse` is gone.

**Why:** Android broke unnoticed when shared code changed on iOS. Decisions and rejected alternatives: ADR 0083; ADR 0075 amended.

**Verified:** fastlane build, lint and test_all; no iOS Package.resolved change. Android: the umbrella and the debug APK locally, green CI on the PR, and a deliberately broken test that turned CI red. A light review of phases 1 and 2 found 3 Important issues, all fixed; phases 3 to 6 had no separate review.

**Limits:** `skip` has no required checks, so a red run doesn't block a merge. armeabi-v7a is only compiled. Nothing checks that the Skip versions in the two Android Package.resolved files and ci-setup.sh agree. The APK joins CI in KEEP-140.
<!-- SECTION:FINAL_SUMMARY:END -->
