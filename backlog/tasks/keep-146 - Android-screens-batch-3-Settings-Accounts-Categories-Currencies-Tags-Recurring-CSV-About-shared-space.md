---
id: KEEP-146
title: >-
  Android screens, batch 3: Settings, Accounts, Categories, Currencies, Tags,
  Recurring, CSV, About, shared space
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-30T21:43:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-136
  - KEEP-138
  - KEEP-142
  - KEEP-143
  - KEEP-203
type: feature
project: android
ordinal: 23000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
Everything reachable from Settings works on Android, sharing views and view models with iOS.

### Scope
- **Make these build under Skip:** Settings, Accounts, Categories, Currencies, Tags, IconPicker, Recurring (rules screens), Export, About, SharedAccess. View models are Combine-free after KEEP-135/KEEP-136; UIKit wrappers are replaced after KEEP-138.
- **CSV export and import:** files through the Storage Access Framework (`ACTION_CREATE_DOCUMENT` / `ACTION_OPEN_DOCUMENT`) behind CoreUI's `PlatformPresenters` seam (ADR 0082), with an Android implementation set at the root as `KeepRootView` does on iOS. The seam's `openPicker` and `documentBrowser` take `UTType`, which Android lacks, so they're iOS-only for now. Add Android variants that take a type identifier or a file extension instead.
- **Sharing a file:** an `ACTION_SEND` intent with a FileProvider URI.
- **Shared space screens:** KEEP-142's flows, plus the parts of SharedAccess that make sense on Android (invite = share the file through the cloud app; no iCloud participant UI).
- **Categories list and reorder:** iOS keeps its UIKit `CategoriesListView` under `#if os(iOS)`, because SwiftUI can't reorder whole sections (ADR 0082). Android gets its own `CategoriesListView` under `#if !os(iOS)`: a SwiftUI `List` with `onMove` for sections and children, with the same initializer as the iOS one if possible. `CategoriesScreen` then calls `CategoriesListView(...)` without `#if`: remove its `#if os(iOS)` / `#else` and the `TODO(KEEP-146)`. If a parameter can't work on Android, keep the signature and record in the notes what the Android list ignores.
- **iOS-only rows** are hidden on Android with the reason in a comment: Siri, Apple Pay automation (WalletPayments), iCloud-only actions.
- **Links:** About's privacy policy, terms and contact open correctly.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 On Android every Settings row that applies to Android opens a working screen; iOS-only rows are hidden and listed in the notes
- [ ] #2 CSV export writes a file through the system picker, and CSV import reads one back with the same result as on iOS for the same fixture
- [ ] #3 Accounts, categories (including reorder), currencies, tags and recurring rules can be created, edited and deleted on Android, and the changes reach iOS through the shared file
- [ ] #4 Android light/dark screenshots match the KEEP-143 boards where they exist; iOS screenshots and UI suites are unchanged
- [ ] #5 Exchange rates are downloaded at launch on Android, as on iOS, so Home and Overview convert other currencies instead of adding them up 1:1; the TODO(KEEP-146) about rates in FeatureAdapters.swift is gone
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
