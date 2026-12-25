---
id: KEEP-139
title: Foundation packages build under Skip, with Android build and tests in CI
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:27:00Z'
updated_date: '2026-12-25T16:15:00Z'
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
- [ ] #1 Core, StorageApi, SQLiteStore, the sync-document core and every *Api package have skip.yml and the skipstone plugin and build with skip android build; the iOS-only packages are listed in android/README.md with the reason
- [ ] #2 skip android test passes for CoreDomain, SQLiteStore and the sync-document core; exclusions are listed with a reason
- [ ] #3 CI runs the Android build and those tests on PRs into skip
- [ ] #4 fastlane build, test_all and lint stay green and Package.resolved for iOS is unchanged apart from the Skip packages
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22 (KEEP-113 go, ADR 0080): Also: CI build of the Automerge core cached under build-automerge.sh --key (KEEP-130); CoreUtilities tests and CurrencyFormatter on Android; record the iOS-only gaps of x86_64 and armeabi-v7a (build-checked only).
<!-- SECTION:NOTES:END -->
