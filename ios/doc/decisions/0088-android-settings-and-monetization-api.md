# 0088. Settings on Android: the shared screens with optional services, over the tabs (2026-12-30)

Status: Accepted (KEEP-146). Part of the Android plan (ADR 0080, milestone m-8).

**Decision:**
- **`MonetizationApi` is a package in `shared/`** with `DonationService`, `DonationOption`, `SupportKeepEntry`,
  `.donationSheet(isPresented:source:)` and the protocol `DonationViewsFactory`. The sheet's screen, the support card and
  StoreKit stay in `ios/Packages/Services/Monetization`. AppUI's root puts the service and the factory into the
  environment. Without them tips are unavailable, so Android shows no way to them and sells nothing (tips there:
  KEEP-153).
- **A service a platform lacks is `nil` in the feature's deps, and its row is hidden.** `appLockSettings` (Settings),
  `recurringReminders` (Recurring) and `usageStatistics` (About) are optional. Settings' and Recurring's view models expose it
  as `showsAppLock` and `showsReminder`, with tests of the hidden state; About has no view model, its screen checks the
  optional. So screens have no `#if`. The rows Android hides are listed in `android/README.md`.
- **Settings is a full-screen cover over the tab bar,** with its own `NavigationStack` and a back arrow on the root
  (`design/android.md`). iOS keeps its sheet. The same screens draw the color of a full screen there, through
  `fullScreenBackground()` (CoreUI) on the cover; a sheet opened from them has the sheet color again.
- **The app language on Android is the per-app language** of `LocaleManager` (Android 13 and later), and the list offers
  the languages the app is translated into. iOS writes `AppleLanguages`. Both go through `setAppLanguage` in Settings' deps.
- **Files leave and enter through `PlatformPresenters`** (ADR 0082). Saving a CSV and picking one use the system's document
  picker. Sharing sends a copy from the cache with `ACTION_SEND` and a `FileProvider` URI. A picked CSV is copied to the
  cache first, so the import reads a plain file.
- **Android has a category list of its own** with the initializer of the UIKit one. Reordering is one flat `ForEach` with
  `onMove`: SkipUI moves rows only within one `ForEach`. `CategoryRowMove` turns a drop into the move of a section or of a
  child. A child dropped outside its section stops at the section's edge, and a section lands between sections.
- **Arrays and dictionaries in preferences are JSON text on Android.** Skip backs `UserDefaults` with SharedPreferences,
  which drops them without an error (category order, pinned currencies). `UserDefaultsStorage` encodes them there; iOS
  keeps its format.
- **Each app lists the libraries it links** under About: `Resources/Licenses` and `Resources/LicensesAndroid`.

**Why:** Settings and About import only the donation entry points, not StoreKit. Everything else in them is the same on both
platforms, and an absent service says "not on this platform" where it is wired, not in each screen.

**Rejected alternatives:**
- *`#if os(Android)` around the rows:* the condition would be repeated in screens and view models, and a later task would
  have to find each place. Now it passes a service.
- *Stand-in services that do nothing:* a switch that changes nothing is worse than no switch.
- *Settings as a destination of each tab's stack:* the bottom bar stays visible, and every tab needs the whole tree of
  Settings destinations.
- *Settings as a layer in a `ZStack`:* TalkBack still reaches the tabs behind it, and Back needs handling of its own.
- *A `Section` per category with its own `onMove`:* sections themselves couldn't be moved.
- *AppUI's routers on Android:* AppUI builds only for iOS (ADR 0084).

**Consequence:**
- A task that brings a missing service to Android (KEEP-148 to KEEP-150, KEEP-153) registers it in
  `android/Sources/Keep/Composition` and the row appears.
- A new `SettingsActions`, `AccountsActions` or `CategoriesActions` case needs a destination in AppUI's router and in the one
  in `android/Sources/Keep/Presentation`.
