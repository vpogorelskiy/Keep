---
id: KEEP-203
title: 'Swift packages by app: shared/, ios/ and android/ folders'
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-29T10:10:00Z'
updated_date: '2026-12-30T14:26:00Z'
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
- [ ] #1 Packages both apps ship are in shared/Packages, iOS-only ones and features not ported yet in ios/Packages, and all Swift code of android/ is under one Package.swift in Sources/ and Tests/
- [ ] #2 Lint fails when shared/ depends on ios/ or android/, when ios/ and android/ depend on each other, and when a package in shared/ doesn't build for Android; each rule has a test
- [ ] #3 Before and after the move, the numbers of unit tests run, Swift files linted, string catalogs checked and Android tests run are the same, apart from tests that moved platform; both sets of numbers are in the notes
- [ ] #4 fastlane build, test_all, lint and build_ui_tests pass, the Android app builds and starts, and the Android CI run passes
- [ ] #5 Every paths: glob in .claude/rules matches files again, and the Xcode Cloud files filter that KEEP-141 needs is written down in ADR 0054 and in KEEP-141
- [ ] #6 An ADR records the folders, the rules and the rejected alternatives; AGENTS.md files, ARCHITECTURE and the feature-module skill use the new paths
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
