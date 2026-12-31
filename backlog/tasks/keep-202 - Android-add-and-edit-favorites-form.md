---
id: KEEP-202
title: 'Android: add and edit favorites form'
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-28T18:55:00Z'
updated_date: '2026-12-31T01:05:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-144
  - KEEP-145
type: feature
project: android
ordinal: 142000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Goal: the Add Favorite and Edit Favorite forms work on Android, sharing AddFavoriteScreen and AddFavoriteViewModel with iOS.

Why: split from KEEP-145 (user, 2026-12-28). The form has Add Transaction's keypad, account, category and tag pickers, which KEEP-144 brings to Android. Until then New Favorite and Edit open a placeholder sheet there.

Scope: remove the form's exclusion from the Android block of Features/Favorites/Package.swift, wire the pickers and sheets in android/Sources/Keep, and replace the placeholder.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 On Android a favorite can be added, edited and deleted from Home and All favorites, and is still there after a restart
- [ ] #2 Saving a transaction as a favorite works on Android if KEEP-144 offers it, or the gap is recorded
- [ ] #3 Light and dark Android screenshots of the form follow design/android.md; iOS screenshots and UI tests of the form are unchanged
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Phase 1: build and wire.
- shared/Features/Favorites/Package.swift: drop the Android exclusion of the factory, AddFavoriteViewModel and AddFavoriteScreen.
- android: register favoritesViewsFactory (deps: the use cases Android already has) and build Home's section and All favorites through it, replacing AndroidFavoritesDeps.
- android: new FavoriteFormSheet.swift (navigation stack, title, close, routes AddFavoriteActions to the category and account pickers KEEP-144 has). HomeTab and MainTabView present it in place of the placeholder; "Edit Favorite" is a ShellStrings copy of AppUI's string in all 21 locales.
- TransactionRowAction: offer Favorite on Android too (the TODO(KEEP-202)); MainTabView opens the form from the transaction.
Phase 2: emulator check (keep-140, port 5556) of adding, editing, removing, saving from a transaction and a restart; SkipUI fixes in CoreUI/Compatibility if needed; docs (android/README.md).

Failure paths (all already in AddFavoriteViewModel and AddFavoriteScreen, unchanged; no new error UI):
- loading the form fails: error alert, logged, trackError(favorite, read)
- the edited favorite is gone: "not found" alert
- saving or removing fails: alert, form stays open, logged, trackError
- the source transaction is gone: empty form, logged at info
- reading tags fails: no suggestions, logged

Tests per AC:
- AC1: AddFavoriteViewModelTests and FavoritesViewModelTests (Favorites package); on the emulator add, edit and remove from Home and All favorites, then restart.
- AC2: TransactionRowActionTests (Favorite is offered, never for drafts); on the emulator swipe and long-press a row, save the favorite.
- AC3: light and dark emulator screenshots against design/android.md; the iOS views are untouched, UI suites are left to the nightly (user's instruction).
<!-- SECTION:PLAN:END -->
