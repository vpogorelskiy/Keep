---
id: KEEP-192
title: >-
  CombineCompat: one package that re-exports Combine or OpenCombine, and the
  shared Publisher helpers
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-22T05:44:00Z'
updated_date: '2026-12-22T07:28:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-132
references:
  - ios/doc/decisions/0074-observable-view-models-and-asyncstream.md
  - ios/doc/decisions/0076-android-build-is-opt-in.md
  - >-
    ios/Packages/Core/CoreUI/Sources/CoreUI/Compatibility/Publisher+MainQueue.swift
  - >-
    ios/Packages/Services/SQLiteStore/Sources/SQLiteStore/Database/Publisher+MainQueue.swift
  - >-
    ios/Packages/Features/Transactions/Sources/Transactions/UI/List/Publisher+Updates.swift
  - https://github.com/vpogorelskiy/Keep/pull/11
type: chore
project: android
ordinal: 136000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
## Goal

On Android, the packages that are built for it get Combine from OpenCombine. Every file in those packages that uses Combine starts with the same switch:

```swift
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
```

On `skip` this is 66 files in 13 packages: SQLiteStore (27), CoreDomain (9), CoreUI, CoreUtilities, Transactions, AutomergeStore, the `*Api` packages, StorageApi, Analytics. Each of those packages also declares OpenCombine in its own `KEEP_ANDROID` manifest block (ADR 0076). Small `Publisher` helpers are copied between packages as well.

A Core package `CombineCompat`, below CoreDomain, re-exports the right framework: `@_exported import Combine` on iOS; `@_exported import OpenCombine`, OpenCombineDispatch and OpenCombineFoundation on Android. Files then write `import CombineCompat`, and OpenCombine is declared once.

## What moves into CombineCompat

- `Publisher.receive(on: DispatchQueue)` for Android. It is now two identical copies: `CoreUI/Compatibility/Publisher+MainQueue.swift` and `SQLiteStore/Database/Publisher+MainQueue.swift`.
- `Publisher.updates()`, which turns a publisher into an `AsyncStream` (now in `Transactions/UI/List/Publisher+Updates.swift`). The view model migrations (KEEP-134 to 136, ADR 0074) need the same thing.

What stays where it is: `SQLiteStore/Database/ValueObservation+OpenCombine.swift` depends on GRDB, so it stays in SQLiteStore.

## Scope

- In scope: only the files that have the switch. The plain `import Combine` files in iOS-only packages (features, AppUI, Integration; about 136 files) are left as they are. A package that joins the Android build later writes `import CombineCompat` instead of adding the switch.
- Out of scope: removing Combine. KEEP-133 and KEEP-134 to 136 do that. Once nothing imports `CombineCompat`, deleting the package is the last step.

## Notes

- KEEP-133 moves the repository streams in CoreDomain, StorageApi and SQLiteStore to `AsyncSequence`. That removes many of these imports. Whichever task lands second deals with fewer files.
- Start after KEEP-132 is merged into `skip`: it changes several of the same files.
- `@_exported` is an underscored attribute, but it is stable and widely used. The new package also goes through skipstone on Android, which adds a little build time.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 A Core package CombineCompat, below CoreDomain, re-exports Combine on iOS and OpenCombine (with OpenCombineDispatch and OpenCombineFoundation) on Android
- [x] #2 No Swift file outside CombineCompat has the canImport(Combine) / OpenCombine import switch; git grep 'import OpenCombine' finds only CombineCompat
- [x] #3 Only CombineCompat's manifest declares the OpenCombine dependency; the other packages built for Android depend on CombineCompat instead
- [x] #4 receive(on: DispatchQueue) and updates() exist once, in CombineCompat, with docs and unit tests; the copies in CoreUI, SQLiteStore and Transactions are gone
- [x] #5 fastlane build, lint and test_package for the changed packages pass, and android/scripts/build.sh builds
- [x] #6 ARCHITECTURE.md's module table, android/AGENTS.md and the READMEs of the packages touched describe CombineCompat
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
## Plan

**Package.** New `ios/Packages/Core/CombineCompat` (library + test target, same manifest shape as CoreUtilities, no dependencies on iOS). One source file `Exports.swift`:
`#if canImport(Combine) @_exported import Combine #else @_exported import OpenCombine/OpenCombineDispatch/OpenCombineFoundation #endif`. Its `KEEP_ANDROID` block holds the only OpenCombine dependency (plus skip, skip-fuse, skipstone plugin).

**Helpers moved in.** `Publisher+MainQueue.swift` (Android-only `receive(on: DispatchQueue)`, now two identical copies in CoreUI and SQLiteStore) and `Publisher+Updates.swift` (`updates()`), both made `public` with doc comments. `ValueObservation+OpenCombine.swift` stays in SQLiteStore (GRDB).

**Migration (phases, each: build + unit tests of touched packages, then commit).**
1. Create CombineCompat with the exports, helpers and unit tests; wire it into the Core group of the workspace/app project if packages are listed there.
2. CoreDomain, CoreUtilities, Analytics, CoreUI: replace the 4-line switch with `import CombineCompat`; add the dependency to each manifest (all builds), drop `OpenCombine*` products from the `KEEP_ANDROID` blocks; delete the CoreUI copy of `Publisher+MainQueue`.
3. Services (SQLiteStore 27 files, AutomergeStore, StorageApi): same; delete the SQLiteStore copy of `Publisher+MainQueue`. `ValueObservation+OpenCombine.swift` imports `CombineCompat`.
4. Features (the `*Api` packages, Transactions): same; delete `Transactions/.../Publisher+Updates.swift` and use the shared `updates()`.
5. Docs: `ios/doc/ARCHITECTURE.md` module table, `android/AGENTS.md` (OpenCombine line), READMEs of the touched packages and a README for CombineCompat. A short ADR is not needed (implements ADR 0076/0074), noted in the task.

Dependency direction: CombineCompat sits below CoreDomain; it imports nothing from the repo, so no cycles. Packages that previously had no dependency on it gain one on iOS too (needed because the file imports are unconditional); the iOS-only packages with plain `import Combine` stay untouched.

**Risks / checks.** `@_exported` must reach dependents on both platforms (checked by the builds). Files that also use `OpenCombineDispatch` directly must still compile (the helper covers `queue.ocombine`). Because the `import OpenCombine` in `Publisher+MainQueue` was `#if !canImport(Combine)` only, it keeps that guard. `git grep 'import OpenCombine'` must find only CombineCompat; `git grep 'canImport(Combine)'` only in CombineCompat.

**Failure paths:** n/a. This is an import and packaging refactor with no I/O, decoding, permissions, network or sync; `updates()` keeps its behaviour (finishes on completion, cancels the subscription when the stream ends), so no new UI, logging or tracking.

**Tests per AC:**
- AC1: CombineCompat unit test imports only `CombineCompat` and uses `PassthroughSubject`, `AnyPublisher` (iOS test run); the Android build (`android/scripts/build.sh`) proves the OpenCombine side.
- AC2: `git grep -n 'canImport(Combine)'` and `git grep -n 'import OpenCombine'` outside `CombineCompat` return nothing (checked after phase 4).
- AC3: `git grep -n OpenCombine -- '*Package.swift'` lists only CombineCompat's manifest (and the swift-package pins).
- AC4: unit tests in `CombineCompatTests`: `updates()` delivers values in order, keeps only the newest unread one, finishes when the publisher completes, and cancels the upstream subscription when the reading task is cancelled; `receive(on:)` is exercised on Android only (`#if !canImport(Combine)`), on iOS it is Combine's own. Existing Transactions tests keep covering the call site.
- AC5: `fastlane build`, `fastlane lint`, `fastlane test_package` for CombineCompat, CoreDomain, CoreUtilities, CoreUI, Analytics, SQLiteStore, AutomergeStore, StorageApi, the touched `*Api` packages and Transactions; `android/scripts/build.sh`. `fastlane affected_tests` locally (no CI on `skip`).
- AC6: docs diff reviewed by hand.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Deviations: (1) `AnyPublisher.following` (Integration, ADR 0074) moved into CombineCompat too, at the user's request, with its tests; Integration's Container+Settings imports CombineCompat. (2) The Android shell (android/Package.swift, DemoRepositories.swift) used OpenCombine directly: it now depends on CombineCompat. (3) CombineCompat needs a Skip/skip.yml like the other native modules. (4) The two remaining `canImport(Combine)` hits are real code switches in SQLiteStore (ValueObservation+OpenCombine, hydration wait), not import switches. Checks: test_package of CombineCompat, CoreDomain, CoreUtilities, CoreUI, Analytics, SQLiteStore, AutomergeStore, StorageApi, Transactions, Integration: 1265 passed, 0 failed; lint clean; android/scripts/build.sh: BUILD SUCCESSFUL. DoD 2 n/a (no screen changes).

Removed CoreUtilities/Extensions/Combine+Extensions.swift (async(), weakAssign, values and an internal AsyncPublisher): nothing called them. Tests of CoreUtilities, Analytics, SQLiteStore, WalletPayments, Transactions, Integration: 1063 passed, 0 failed. affected_tests ran the affected unit tests; UI suites not run (import-only change, user decision pending).

DoD 2 n/a: no screen changes; UI suites skipped by the user's decision (import-only change).
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Added the Core package CombineCompat: it re-exports Combine on iOS and OpenCombine (with Dispatch and Foundation) on Android, and its manifest is the only one that names OpenCombine. 62 files replaced the canImport(Combine) switch with import CombineCompat; 13 manifests and the Android shell depend on the package instead of OpenCombine. receive(on: DispatchQueue), updates() and AnyPublisher.following now exist once in CombineCompat, with unit tests; the copies in CoreUI, SQLiteStore, Transactions and Integration are gone. The unused CoreUtilities/Combine+Extensions.swift was deleted. Docs: ARCHITECTURE module table, android/AGENTS.md, SQLiteStore README, CombineCompat README, ADR 0074 reference. Verified: test_package of 10 touched packages (1265 passed), then 1063 passed after the deletion, 0 failed; lint clean; android/scripts/build.sh BUILD SUCCESSFUL; affected unit tests passed; UI suites skipped by decision (import-only change). Follow-ups: delete CombineCompat once KEEP-133 and KEEP-134 to 136 remove the last Combine imports.
<!-- SECTION:FINAL_SUMMARY:END -->
