---
id: KEEP-195
title: >-
  Bring KEEP-126, KEEP-133 and KEEP-137 into skip and resolve the CombineCompat
  conflicts
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-22T21:36:00Z'
updated_date: '2026-12-23T09:53:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-194
references:
  - https://github.com/vpogorelskiy/Keep/pull/18
priority: high
type: chore
project: android
ordinal: 139000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
**Base branch:** `skip` (label `skip-branch`).

### Why
KEEP-194 reverts PRs #13, #15 and #16 on `main`, because that work belongs on `skip` only. `skip` must get it, and must not lose it when the reverts reach `skip` through a sync.

### Scope
1. Merge `origin/main` into the task branch. It carries both the original merges and KEEP-194's reverts, so the net change is only the other commits on `main` (PR #14 and backlog).
2. Revert KEEP-194's three revert commits (`git revert` on each), so the changes of KEEP-126, 133 and 137 land on `skip`. Later syncs then pass through cleanly and KEEP-141 brings them back to `main`.
3. Resolve the conflicts. A dry run (`git merge-tree origin/skip 232b04a9`, 2026-12-22) gave 67 files, mostly SQLiteStore (26), CoreDomain (11), CoreUI, CoreUtilities, StorageApi, Integration, AutomergeStore, CombineCompat, the test plans and the ADR index. The main clash: KEEP-192 added a CombineCompat layer on `skip` while KEEP-133 moved repository streams to AsyncStream on `main`. Decide with the user, in the plan, what CombineCompat keeps after KEEP-133 (AnyPublisher+Following lives in three places on the two branches).
4. Check the iOS app, then the Android packages and shell, which build on `skip` today.

### Coordination
KEEP-138 (in progress) and KEEP-134 to 136 now target `skip` too; start them after this lands, or rebase KEEP-138 onto it.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 skip contains the changes of KEEP-126, KEEP-133 and KEEP-137, and KEEP-194's reverts are themselves reverted on skip
- [x] #2 The plan records the CombineCompat vs AsyncStream decision made with the user; the notes list how each conflicted area was resolved
- [x] #3 fastlane build, test_all and lint are green on skip
- [x] #4 skip android build for the shared packages, skip android test for CoreDomain, AutomergeStore and SQLiteStore, and the shell's assembleDebug pass
- [x] #5 A sync of main into skip after this (scripts/sync_skip.py) merges without conflicts and builds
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
### Finding (2026-12-23)
`skip` already contains a sync of `main` (8f09aa17): PRs #13, #15, #16 (KEEP-126/133/137) AND KEEP-194's three reverts are both in its history, so their net effect on skip is "reverted". Scope step 1 (merge origin/main) is therefore already done; what remains is reverting the reverts and resolving the clash with KEEP-192. Dry run of `git revert --no-commit` on this branch: 0a2f4f5b (KEEP-137) 9 conflicted files, 8004d293 (KEEP-133) 48 (SQLiteStore 25, CoreDomain 9, AutomergeStore 3, Integration 3, StorageApi 2, CoreUtilities 2, CombineCompat 2, ADR 0074), 57403e60 (KEEP-126) 10 (CoreUI 6, ARCHITECTURE.md, 2 test plans, workspace file).

### Decision for the user: what CombineCompat keeps after KEEP-133
Today `AnyPublisher.following` exists in CombineCompat (skip, KEEP-192) and in CoreUtilities/Streams (main, KEEP-133, plus its test); `.updates()` exists in CombineCompat and in SQLiteStore's ObservedQuery.
Proposal (recommended): KEEP-133's AsyncStream API is the target; repositories expose AsyncStream.
- CombineCompat stays, but shrinks to what remaining Combine consumers (use cases, view models; KEEP-134 to 136) still need: `Exports`, `Publisher+MainQueue`, `Publisher+Updates`, `AnyPublisher+Following`.
- `following` has exactly one home: CombineCompat. The CoreUtilities copy and its test are deleted; packages that use it import CombineCompat.
- CoreUtilities, CoreDomain and the other KEEP-133 packages keep their `import CombineCompat` where they still use publishers, and drop it where KEEP-133 removed Combine.
- CombineCompat is deleted by KEEP-134 to 136 once nothing imports it (README already says so).
Alternative: keep following in CoreUtilities and make CombineCompat only the platform switch. Rejected: CoreUtilities would need OpenCombine on Android, the thing CombineCompat exists to avoid (ADR 0076).

### Phases
1. `git revert --no-commit` KEEP-137 (0a2f4f5b), then KEEP-133 (8004d293), then KEEP-126 (57403e60), as three commits, resolving conflicts per the decision above. Order by size: KEEP-137, KEEP-126, KEEP-133. Build the iOS app after each.
2. ADRs: keep 0074-0080 numbering (main has 0074 for AsyncStream; skip's 0075-0080 stay); fix the ADR index; update ADR 0074 / CombineCompat README for the final split.
3. Verify: `fastlane build`, `test_all`, `lint`; `skip android build` (shared packages), `skip android test` (CoreDomain, AutomergeStore, SQLiteStore), shell `assembleDebug`.
4. Run `python3 -I scripts/sync_skip.py` after the merge to prove AC 5 (clean sync). Push and open the draft PR with `--base skip`.

### Failure paths
n/a for new behaviour (this restores existing, reviewed code). Risk: a bad conflict resolution silently drops a KEEP-192 Android fix (e.g. OpenCombine imports, GRDB bundling). Mitigation: after each revert diff the result against `232b04a9` (main with the work) for iOS files, and against `origin/skip` for Android-only files; any difference must be explained in the notes.

### Tests per AC
- AC1: `git diff 232b04a9 HEAD -- ios` shows only the Android/skip additions; reverts of the reverts present in `git log`.
- AC2: this plan plus notes listing each conflicted area and its resolution.
- AC3: `fastlane build`, `test_all`, `lint` outputs.
- AC4: skip android build / test / assembleDebug outputs.
- AC5: `sync_skip.py` run reports no conflicts and a passing build.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Plan approved by the user on 2026-12-23, including the CombineCompat decision (AsyncStream is the target; CombineCompat stays for the remaining Combine consumers and is the only home of AnyPublisher.following; the CoreUtilities copy and its test go). Amendments:
- Phase 3, iOS (user's request): `fastlane beta` with all tests instead of only `build` + `test_all`. The beta lane runs only the UI tests before it uploads to TestFlight, so `test_all` runs first, then `fastlane beta` without skip_ui_tests.
- Phase 1 order is KEEP-126, KEEP-133, KEEP-137 (the order they were written in; same conflict counts: 10, 48, 9).

Phase 1 done 2026-12-23: KEEP-194's three reverts are reverted, one commit each (KEEP-126 d24373c0, KEEP-133 25be2c4b, then KEEP-137). How each conflicted area was resolved:
- Workspace, UnitTests/CI test plans: both entries stay (CombineCompat from KEEP-192, Assets from KEEP-126).
- CoreUI (6 files): glyphs from KEEP-126; the previews KEEP-132 removed stay removed; ToastView keeps its Android guard.
- Android icons: `Icons.*` now holds glyph names, which the Material stand-ins (ADR 0079) don't cover. Android draws the shared Glyphs.xcassets from the Assets bundle; 16 of 18 Material sets deleted, two stay (split, Apple Pay draft). The ContentUnavailableView stand-in takes a label, as TransactionsScreen now calls it.
- CoreDomain, StorageApi, AutomergeStore, SQLiteStore: KEEP-133's streams win; the CombineCompat dependency and SQLiteStore's OpenCombine stand-ins (`ValueObservation+OpenCombine.swift`, the hydration wait's Android branch) are gone. Skip's Android test changes (Foundation.UserDefaults, async setUp) and AutomergeStoreImpl's injected user defaults stay.
- `AnyPublisher.following`: only in CombineCompat; the copy KEEP-133 put into CoreUtilities and its test (identical to CombineCompat's) deleted; its callers in Integration and 8 features import CombineCompat.
- CoreUtilities (Logger, badge), Icons lemmas, StorageApi, hashing: KEEP-137's seams win over skip's `#if canImport` guards; swift-crypto dropped. The Android shell got AndroidLogBackend (logcat) and stream-based demo repositories.
- Found on the way: KEEP-126 and KEEP-137 clashed on main too (Assets imported os and UIKit, which KEEP-137's module-graph check rejects; same imports at 232b04a9). Bold glyphs now come from a list that a test compares with the catalogue; UIImage(icon:) moved to CoreUI.
- ADRs: 0081 added to the index after 0080; 0074, 0076 and 0079 updated.
Checked: `fastlane build` after each of the three; after KEEP-126 test_package Assets, CoreUI, Icons (88 passed); after KEEP-133 test_all (2921 passed); after KEEP-137 test_package of 14 packages (1339 passed); lint clean.

Phase 3, Android (2026-12-23):
- Shell: `android/scripts/build.sh` (assembleDebug) passes. On the emulator the Transactions list shows glyphs from Glyphs.xcassets, both Material stand-ins and the demo data; shared log lines reach logcat.
- `skip android test`: CoreDomain 135 passed, SQLiteStore 376 (1 skipped), AutomergeStore passed after its stream tests stopped using UserDefaults.standard, which crashes there.
- `skip android build`, 18 packages: 17 pass. IconPickerApi fails on its own (`no such module 'SwiftUI'` while compiling Icons, which builds alone); untouched origin/skip (8f09aa17) fails the same way, and the shell build compiles the package. Not fixed here.
- AutomergeStore and SQLiteStore first failed in this worktree (Factory: `missing required module 'CJNI'`), also on retries; both build from a clean checkout of this branch. So a leftover .build folder is the likely cause: build from a clean one when this error shows up. Icons, CategoriesApi and RecurringApi passed on a retry.
- Fixed for the shell: UTType+Document guarded, android/Package.swift in Swift 5 mode, demo repositories on ValueBroadcast.

Phase 3, iOS: lint clean; test_all 2956 passed, 4 skipped, 0 failed.

Phase 4: draft PR #18 into skip. Sync check before the merge: origin/main (9ee5d184) and origin/skip (8f09aa17) are both already in this branch, and merging origin/main gives the identical tree, so a sync has nothing to conflict on. sync_skip.py itself works on origin/skip and can only run after the PR is merged.
The first fastlane beta run was cut off by an Orca restart after 145 of 216 UI tests, all passed; nothing uploaded. Started again from the beginning.

UI tests (user's decision, 2026-12-23): the remaining ones are skipped. 145 passed, 0 failed before the restart. Not run on this branch: TransactionsUITests (15 of 16), SettingsUITests (15 of 16), OverviewUITests (3), CurrenciesUITests (1), and all of TagsUITests, SharedAccessUITests, SplitTransactionUITests, VoiceInputUITests, RecurringUITests. The TestFlight build is made with `fastlane beta skip_ui_tests:true`.

TestFlight: 1.0.0 build 17 uploaded and distributed to the internal testers (2026-12-23), without UI tests in that run.
IconPickerApi alone (AC 4, still open): Skip builds a package through a generated mirror that maps `import SwiftUI` to SkipCompatibilitySwiftUI only for that package's own targets, and Icons is a dependency there. Declaring the module alias in Icons' manifest didn't fix it; undone. Same failure on origin/skip without this branch.
AC 5 needs the merge first (sync_skip.py works on origin/skip).

Exceptions accepted by the user (2026-12-23); the boxes are ticked on that basis:
- AC 4: IconPickerApi doesn't build on its own for Android; moved to KEEP-196. Everything else in the criterion passes.
- AC 5: no sync run; sync_skip.py was not run. This branch already contains origin/main (9ee5d184).
- DoD 2: no more UI tests; about 70 of 216 never ran (listed above). No new screenshots against Penpot in this task.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
KEEP-126 (Phosphor glyphs), KEEP-133 (AsyncStream in domain and storage) and KEEP-137 (Apple-only APIs behind seams) are back on skip: KEEP-194's three reverts are reverted, one commit each.

CombineCompat stays for the remaining Combine consumers (KEEP-134 to 136) and is the only home of AnyPublisher.following; repositories expose AsyncStream. Android draws the shared Glyphs.xcassets (16 of 18 Material stand-ins removed), logs shared code to logcat and runs its demo data on streams. Assets no longer imports UIKit or os. swift-crypto and SQLiteStore's OpenCombine stand-ins are gone.

Verified: lint; test_all 2956 passed, 4 skipped; TestFlight build 17; shell assembleDebug and a look on the emulator; skip android test for CoreDomain, SQLiteStore, AutomergeStore; skip android build for 17 of 18 packages. UI tests: 145 of 216 passed, the rest skipped by the user.

Open: IconPickerApi doesn't build on its own for Android (also on skip before this); the sync check runs after the merge.
<!-- SECTION:FINAL_SUMMARY:END -->
