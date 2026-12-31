---
id: KEEP-202
title: 'Android: add and edit favorites form'
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-28T18:55:00Z'
updated_date: '2026-12-31T02:27:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-144
  - KEEP-145
references:
  - https://github.com/vpogorelskiy/Keep/pull/35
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
- [x] #1 On Android a favorite can be added, edited and deleted from Home and All favorites, and is still there after a restart
- [x] #2 Saving a transaction as a favorite works on Android if KEEP-144 offers it, or the gap is recorded
- [x] #3 Light and dark Android screenshots of the form follow design/android.md; iOS screenshots and UI tests of the form are unchanged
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

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-31, implementation.

**Decisions** (chosen / rejected)
- The favorites views factory now builds for Android and Home, All favorites and the form all come from it / keep building the list screens by hand and add a second factory path for the form.
- MainTabView presents the form, so the recovery screen and an incoming file close it as they do the transaction form / a sheet owned by HomeTab.
- "Edit Favorite" is a ShellStrings copy of AppUI's string, like the Home title / move it to Strings.Common.
- The Favorite swipe and menu item are on for Android too (TransactionRowAction's platform switch removed).
- While the system keyboard is up Android leaves the keypad out (`hiddenBehindKeyboard()`): SkipUI ignores `ignoresSafeArea(.keyboard)` and the form was squeezed and overlapped / hide it on field focus (focus stays after Back closes the keyboard).

**Checked on emulator keep-140**: added from Home (expense) and All favorites (income), edited from All favorites in edit mode, removed through the form's dialog, saved from a transaction by long press; the swipe shows the same action and opens the form. Edits and the saved-from-transaction favorite were there after restarts. Light and dark shots of New and Edit. Tags sheet and the Transfer layout open; a transfer favorite couldn't be saved there (one account, and accounts can't be added on Android until KEEP-146), AddFavoriteViewModelTests cover it.

**AC1 note**: Home offers New Favorite only, as on iOS; edit and delete are on All favorites (Home has no edit mode on either platform).

**Found, not changed**
- The AVD had a leftover per-app language ja-JP, so SkipUI's own Cancel showed in Japanese; reset to en-US.
- android/scripts/build.sh fails at random with `'coreui': the package at …/swift/Core/CoreUI cannot be accessed` after a shared source changes; running it again passes (a clean build can fail too). Its run.sh installs on every connected device (Gradle installDebug), which matters with two emulators.

**Definition of Done notes**: the UI suites are left to the nightly run, on the user's instruction (2026-12-30); the iOS app and UI tests compile (`build_ui_tests`). No iOS screenshots were taken: the three modifiers added to AddFavoriteScreen return the view unchanged on iOS. design/android.md lists no Android board for the favorite form, so the shots were checked against its rules. Docs: android/README.md.

Review light 2026-12-31: 0 Critical, 3 Important (1 silent-failure, 1 appearance, 1 comments), 1 Advisory; added: none
Fixed: (1) after a failed or not-found load in edit mode, Save created a new favorite; Save now stays off (both platforms, also in create modes when reading favorites fails), two tests. (2) The tags sheet lacked sheetEdgeBackground; checked in dark mode. (3) android/README.md still listed the favorite form as missing.
Lint or rule: needs judgment for all three.
<!-- SECTION:NOTES:END -->

## Comments

<!-- COMMENTS:BEGIN -->
author: @claude
created: 2026-12-31T02:19:00Z

---

Review advisory (not fixed): the catch of AddFavoriteViewModel.loadTagSuggestions() logs Logger.shared.error with no trackError or 'not tracked' comment, and without the [AddFavorite] prefix. The code predates this task.

---
<!-- COMMENTS:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Favorites can be added, edited and removed on Android, with AddFavoriteScreen and AddFavoriteViewModel shared with iOS, and a transaction can be saved as a favorite from its swipe or long-press menu.

**What changed**
- Favorites builds its form and views factory for Android; Home and All favorites use the factory.
- New FavoriteFormSheet routes the form to the category and account pickers; MainTabView presents it.
- TransactionRowAction offers Favorite on both platforms.
- CoreUI: `hiddenBehindKeyboard()`, so the system keyboard takes the keypad's place on Android; the form's name field and "Any amount" use the existing Android helpers. These don't change iOS.
- Review fix, both platforms: when the form failed to load, Save stays off, so an edit can't create a new favorite.

**Verified** on the review-fix commit: fastlane build, lint, build_ui_tests, test_all (3142 passed, 0 failed, 4 skipped), android/scripts/build.sh (failed once in buildAndroidSwiftPackageDebug, passed on retry). On the emulator: add, edit, remove, save from a transaction and restarts, light and dark. UI suites are left to the nightly.

**Follow-ups**: the flaky Android app build; run.sh installs on every connected device.
<!-- SECTION:FINAL_SUMMARY:END -->
