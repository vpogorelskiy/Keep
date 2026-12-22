---
id: KEEP-192
title: >-
  CombineCompat: one package that re-exports Combine or OpenCombine, and the
  shared Publisher helpers
status: To Do
assignee: []
created_date: '2026-12-22T05:44:00Z'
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
- [ ] #1 A Core package CombineCompat, below CoreDomain, re-exports Combine on iOS and OpenCombine (with OpenCombineDispatch and OpenCombineFoundation) on Android
- [ ] #2 No Swift file outside CombineCompat has the canImport(Combine) / OpenCombine import switch; git grep 'import OpenCombine' finds only CombineCompat
- [ ] #3 Only CombineCompat's manifest declares the OpenCombine dependency; the other packages built for Android depend on CombineCompat instead
- [ ] #4 receive(on: DispatchQueue) and updates() exist once, in CombineCompat, with docs and unit tests; the copies in CoreUI, SQLiteStore and Transactions are gone
- [ ] #5 fastlane build, lint and test_package for the changed packages pass, and android/scripts/build.sh builds
- [ ] #6 ARCHITECTURE.md's module table, android/AGENTS.md and the READMEs of the packages touched describe CombineCompat
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
