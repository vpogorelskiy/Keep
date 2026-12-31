---
id: KEEP-146
title: >-
  Android screens, batch 3: Settings, Accounts, Categories, Currencies, Tags,
  Recurring, CSV, About, shared space
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-31T07:12:00Z'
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
references:
  - https://github.com/vpogorelskiy/Keep/pull/36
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
- [x] #1 On Android every Settings row that applies to Android opens a working screen; iOS-only rows are hidden and listed in the notes
- [x] #2 CSV export writes a file through the system picker, and CSV import reads one back with the same result as on iOS for the same fixture
- [x] #3 Accounts, categories, tags and recurring rules that create transactions can be created, edited and deleted on Android, and the changes reach iOS through the shared file. Category order, pinned currencies, custom rates, the default currency and rules that create drafts can be changed on Android and stay on the device, as on iOS
- [x] #4 Android light/dark screenshots match the KEEP-143 boards where they exist; iOS screenshots and UI suites are unchanged
- [x] #5 Exchange rates are downloaded at launch on Android, as on iOS, so Home and Overview convert other currencies instead of adding them up 1:1; the TODO(KEEP-146) about rates in FeatureAdapters.swift is gone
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
No approval step: the user handed milestone m-8 to the coordinator on 2026-12-30.

### Phases (one commit or more each; every one builds on both platforms)
1. **MonetizationApi** moves out of Monetization into `shared/Services/MonetizationApi`. It gets the environment values, `SupportKeepEntry` and `.donationSheet`, whose sheet comes from a `DonationViewsFactory` that Monetization implements. Android supplies neither, so tips are unavailable there (KEEP-153).
2. **Move only:** About, Currencies, Export, IconPicker, Recurring and Settings to `shared/Features`. Then their manifests, Skip blocks, umbrella, workspace and scripts.
3. **Currencies:** the package's use cases replace `FeatureAdapters`; default currency, pins and the rate download run at launch as on iOS (AC #5); the currency list, details and picker.
4. **IconPicker, Accounts, Categories, Tags:** forms with their pickers; add, edit, delete, reorder; the Add shortcuts in the transaction form's pickers.
5. **Recurring:** rules, form, the occurrence generator at launch and foreground, Repeat in the transaction form. Reminders stay out (KEEP-150).
6. **Export and Import** behind `PlatformPresenters`: save, open and share (`ACTION_SEND` with a FileProvider URI).
7. **About, Settings and the shell:** Settings as a full screen with a back arrow (design/android.md), theme, language, links.
8. Cross-platform proof, screenshots, docs (ADR, READMEs, ARCHITECTURE, UI_STRUCTURE), review.

### Decisions
- Settings lies over the tabs as one full screen with its own navigation stack and a back arrow, not a destination of every tab's stack: rejected because each tab would register every Settings destination.
- Routers: Android gets its own small ones in `android/Sources/Keep/Presentation` (ADR 0084), not AppUI's.
- Rows hidden on Android, each with its reason in a comment: Apple Pay, Voice input language (KEEP-147), App lock (KEEP-149), Share usage statistics (KEEP-148), Support Keep (KEEP-153), developer section.

### Failure paths
| What fails | What the user sees | Logged / tracked |
|---|---|---|
| Rate download (offline, server) | Last saved rates, as on iOS; Currencies' refresh shows its existing error | as on iOS, in Currencies' use cases |
| Bundled currencies unreadable | Empty list state, as on iOS | Logger |
| Export: picker not shown, write fails | the screen's existing export error | Logger, trackError |
| Import: file unreadable or not CSV | the screen's existing import error | Logger, trackError |
| Share: no app takes the file | nothing is shared, `onComplete(false)` | Logger, trackError |
| Picker or share closed | back on the screen, nothing changes | not an error |
| Delete or reorder can't be saved | the screens' existing alerts and toasts | repositories, view models |
| Link has no app to open it | mail: address copied with the existing toast; web: nothing | Logger |

A failure outside this table that has no UI today goes to the coordinator, not into new UI.

### Tests per AC
| AC | Proof |
|---|---|
| #1 | every visible row opened on the emulator; the list of hidden rows in the notes |
| #2 | CSV parser, serializer and import tests run on Android and iOS on the same fixture; export and import through the system picker on the emulator |
| #3 | create, edit, delete and reorder on the emulator; the space file pulled from the device and read by iOS code. View model and use case tests on iOS |
| #4 | Android light and dark next to the Settings board; iOS: `build_ui_tests`; UI suites left to the nightly (user) |
| #5 | Currencies tests; on the emulator a second currency's rate differs from 1 after launch and Home converts with it; the TODO is gone |
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
**Decisions** (rejected alternatives in ADR 0088)
- Tips: `MonetizationApi` in `shared/`, StoreKit stays on iOS; Android sells nothing and shows no way to it. Rejected: moving Monetization with `#if`.
- Rows Android can't serve are hidden through optional deps (`nil` service), not `#if` in screens. Hidden: Apple Pay (iOS only), Share usage statistics (KEEP-148), App lock (KEEP-149), the reminder in the recurring form (KEEP-150), Support Keep (KEEP-153), the developer section (DevTools is iOS only). Listed in `android/README.md`.
- Settings is a full-screen cover over the tabs with its own stack; its bar stays in the screen's color, bg.grouped, when scrolled (`design/android.md`), because its cards have the raised color that Material would fill the bar with.
- App language is Android's per-app language; the "Restart Required" alert is kept, as on iOS.
- Android's `CategoriesListView` has the UIKit one's initializer. Reordering is one flat list with a long press; nothing of the signature is ignored.
- Share always reports "not completed": `ACTION_SEND` returns no result. So the "Exported" toast shows only after a save.
- "Rate app" opens the Play page: Play has no address for its review form.
- Texts that named the iPhone or Numbers have an Android version with keys ending in `.android` (3 strings, 21 languages). Rejected: neutral wording on both platforms, which would change iOS.
- About lists the libraries the Android app links, with their license texts. Before, the list was empty on Android, and it named Firebase, which Android doesn't link.

**Limits found in Skip** are in `android/README.md` (plurals, `navigationDestination(isPresented:)`, nested lazy stacks, preferences, swipe colors). `scripts/check_xcstrings_locales.py` now fails on a plural string with a format specifier in `shared/`.

- About > Terms of use is hidden on Android until Keep has terms of its own; iOS keeps the row. Decided by the coordinator, not the user. Rejected: keep the link to Apple's EULA, a contract about App Store apps. The one place to change it: `AppLinks.termsOfUse` (Assets).

- Android unit tests of the packages this task moved, run on the emulator for the first time (test process without a JVM): CoreUtilities 86, Export 135, Settings 45, Accounts 117, Categories 128, Currencies 87 (2 skipped: no caches folder there), Tags 51, Recurring 189: 0 failures. About, Assets and Icons can't be built on their own (Skip's "no such module 'SwiftUI'", known since KEEP-196; Assets' tests also need UIKit), so their tests ran on iOS only. CI doesn't run these eight feature packages. Rejected: adding them to CI, a decision about CI time for its own task.
- That run found a bug: rates showed 3 decimals (1.084 instead of 1.0842), because Android's NumberFormatter ignores the maximum next to a minimum above zero. CurrencyRateFormatter uses FormatStyle now, same text on both platforms. The CSV writer has a minimum of 0 and isn't affected (compared on macOS and Android).
- Settings checked against design/android.md on a 411 dp wide emulator, light and dark: pushed full screen, back arrow, centred title, no navigation bar, raised cards. Screenshots: backlog/docs/keep-146/.

- Deleting an account on Android, proven the same way: iOS code read the file before (6 accounts, 0 deleted) and after (5, 1 tombstone; Credit Card gone).

- Review decision: when the import picker can't open, or gives no usable address, the import screen shows its existing "file can't be read" error, as the export screen does for its own picker. Rejected: only logging it, which leaves a button that does nothing.
- Export and import now track their errors on both platforms (error_occurred with the error's type), as the plan's failure table says. Before, neither view model tracked anything.
- Found on the emulator while checking a review fix: Keep crashed when no app could open a link (web link without a browser; Contact us without a mail app goes the same way, so the address was never copied). SkipUI's openURL throws there and native Swift can't catch it. KeepRootView sets an openURL of its own (`OpenURLAction.android`, `LinkOpener`) that logs and reports "not accepted". Rejected: a wrapper around Link, which leaves every direct openURL call crashing.

Review full 2026-12-31: 0 Critical, 13 Important (4 silent-failure, 3 test-gap, 3 comments, 2 state, 1 project-rule), 6 Advisory; added: two lines in android/AGENTS.md (re-read system values on resume, links open through KeepRootView's openURL)

**Criterion 3, what was proven.** iOS code (AutomergeStore's tests on the simulator) read the space file the Android app had written, with no second device: accounts and categories created, edited and deleted (a new category with a subcategory, then both renamed and the subcategory's icon changed: same ids, new values; a deleted category's transactions moved to another); tags renamed and removed; recurring rules that create transactions: one live and then deleted, another created and then edited (name, amount, interval; same id). So every part of the criterion that the file holds is proven. The file never holds these, on iOS either: the order of categories, pinned currencies, custom rates and the default currency (settings of the device), and rules that create drafts (local store). They were checked on Android only and can't reach iOS. So the criterion stays unticked as worded: putting them into the file would change the format.

**Criterion 4, compared with the Penpot boards** (coordinator, from exports of Settings / Android / Light and Dark, 2026-12-31). Cards, rows, dividers, icon circles, text styles, the header card, the back arrow and the missing navigation bar match. One difference was a defect: in dark mode Settings and its screens had the sheet's gray (bg.sheet) where the boards are black (bg.grouped). Fixed; screenshots taken again. Accepted differences:
- the title is centred: the user decided that on 2026-12-29, the board is older;
- Phosphor glyphs instead of Material Symbols;
- rows iOS has and the board lacks (Accounts, First day of week, Transactions, About, Erase data).

The iOS UI suites weren't run: they are left to the nightly on the user's instruction. iOS screenshots weren't taken again: no iOS screen was meant to change its look.

- Merging KEEP-202: the favorite form's account pickers open Add Account on the form's own stack, as in the transaction form. The placeholder screen had no users left and is gone.

- The PR's Android run on 420addea4 passed: build of every shared package (aarch64, armv7) and the emulator tests of CoreDomain, CoreUtilities, SQLiteStore, AutomergeStore and `android`.

- Android tests of the moved features again on the final code (570166468, whose last code commit is 420addea4), every run exit 0: Export 135, Settings 45, Accounts 117, Categories 128, Currencies 87 (2 skipped), Tags 51, Recurring 189: 752 tests, 0 failures.

Review full 2026-12-31 (only the link crash fix and the edits made while merging KEEP-202, which the first review didn't cover): 0 Critical, 0 Important, 1 Advisory; added: none

- The screens Settings pushes are also used in sheets (the account form from Home, categories in the transaction form), so the color comes from where a screen is shown: `fullScreenBackground()` on the Settings cover sets it, `sheetEdgeBackground()` sets it back in every sheet, and `sheetBackground()` reads it. Nothing changes on iOS. Rejected: bg.grouped in each screen, which would turn the sheets black.
- KEEP-147 merged in: Voice input language is a row of Settings on Android too, with its shared picker. Checked on the emulator: German (Austria) was still chosen after a restart, and both the on-device engine and the phone's speech service were asked for de-AT.

Review full 2026-12-31 (only the Settings color, the voice language row and the KEEP-147 merge): 0 Critical, 1 Important (1 project-rule), 5 Advisory; added: a line in android/AGENTS.md (fullScreenBackground)

- Of the 5 Advisory findings 4 are fixed (the account picker's bar in the recurring form, the docs of `sheetEdgeBackground()`, the hidden rows' heading in android/README.md, which also closes comment #7, and a stale line in these notes); the fifth is in the comments.

- CoreUI's own tests can't be built on Android ("no such module 'SwiftUI'" in Icons, KEEP-196), so the color helper was checked there on the emulator only.

Criterion 3 was reworded on 2026-12-31 with the user's approval: it now covers what the shared file holds. The settings of the device and rules that create drafts never were in the file, on iOS either. The proof is in the note above.
<!-- SECTION:NOTES:END -->

## Comments

<!-- COMMENTS:BEGIN -->
author: @claude
created: 2026-12-31T02:18:00Z

---

Advisory (review, test-gap): SettingsViewModelDeps.setAppLanguage's default, which writes AppleLanguages on iOS, has no test; the test deps override it. Add an iOS-only test with a conformer that uses the default.

---

author: @claude
created: 2026-12-31T02:18:00Z

---

Advisory (review, test-gap): RecurringOccurrencesServiceTests' check that day changes are observed before start() returns is compiled out on Android. Testing it by posting NSCalendarDayChanged right after start() would work on both platforms.

---

author: @claude
created: 2026-12-31T02:18:00Z

---

Advisory (review, test-gap): plural_format_errors in scripts/check_xcstrings_locales.py has no test in scripts/tests/.

---

author: @claude
created: 2026-12-31T02:18:00Z

---

Advisory (review, persistence): CollectionPreferenceCoding.text(for:) returns nil for a Set or a collection that isn't Encodable, so Android would drop it without a log. Nothing stores one today.

---

author: @claude
created: 2026-12-31T02:18:00Z

---

Advisory (review, state): SettingsHolder in SettingsFlow.swift builds the Settings screen's view model eagerly on every redraw of the cover, though its comment says once. RecurringRuleFormHolder shows the lazy form.

---

author: @claude
created: 2026-12-31T02:18:00Z

---

Advisory (review, other): KeepApp.swift repeats the key and default of appColorScheme as text; UserDefaultsKey.appColorScheme.rawValue would follow a rename.

---

author: @claude
created: 2026-12-31T03:37:00Z

---

Advisory (review, comments): android/README.md heads its table "Settings rows Android hides" and names Container+Settings.swift as the place, but the last row, Terms of use, is a row of About, hidden through AppLinks.termsOfUse. Name both screens in the heading.

---

author: @claude
created: 2026-12-31T03:37:00Z

---

Advisory for KEEP-150 (review, outside the reviewed code): RepeatSettingsSection.openNotificationSettings() passes SkipUI's intent:// address to openURL. Only SkipUI's UIApplication.open turns such an address into a system screen; OpenURLAction.android sends it as a web address, so Open Settings would only log. Not reachable today, because the reminder is hidden on Android until KEEP-150.

---

author: @claude
created: 2026-12-31T06:44:00Z

---

Advisory (review, a11y): VoiceLanguagePickerView marks the chosen language only with a checkmark, so TalkBack and VoiceOver can't tell which one is selected. Add the .isSelected trait to the row, as SettingsOptionPickerView does.

---
<!-- COMMENTS:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Settings and every screen it opens work on Android: Accounts, Categories (with reordering), Currencies, Tags, Recurring, CSV export and import, About and Shared access. Exchange rates are downloaded at launch.

**How:** the features moved to `shared/` (first commit, move only). `MonetizationApi` is a package of its own, so nothing on Android needs StoreKit or sells anything. A service Android lacks is `nil` and its row is hidden. Settings is a full-screen cover with its own stack. ADR 0088, limits in `android/README.md`.

**Fixed on the way:** Keep crashed on Android when no app could open a link; rates were cut to 3 decimals; a language chosen in Android's settings wasn't shown as chosen; export and import errors weren't tracked.

**Verified on the last code commit (cec9da3b5, with KEEP-147 merged in):** fastlane lint, build, build_ui_tests; test_all: 3184 tests, 3179 passed, 0 failed, 5 skipped; Android app build. Android tests on the emulator: Settings 45, VoiceInput 147, SharedAccess 102, Recurring 189, no failures. The other moved features' Android tests passed on 420addea4 and their code hasn't changed since: Export 135, Accounts 117, Categories 128, Currencies 87 (2 skipped), Tags 51. The PR's Android run on cec9da3b5 passed.
**Not run:** iOS UI suites (left to the nightly on the user's instruction), iOS screenshots, Android tests of About, Assets and Icons (they can't be built on their own).

**Open:** the wording of criterion 3, for the user. It is proven for everything the space file holds; the order of categories, the currency settings and rules that create drafts stay on the device by design.

**Follow-ups:** the advisories in the comments; Undo after deleting a category can show up later on another screen (both platforms); no TalkBack alternative to dragging; Keep's launcher icon on Android is still Skip's; GRDB is missing from iOS's library list; running the feature packages' Android tests in CI.
<!-- SECTION:FINAL_SUMMARY:END -->
