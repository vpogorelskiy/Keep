# 0007. UI Language Selection: `AppleLanguages` + restart (Option A)

Status: Accepted

**Decision:** Use `UserDefaults.standard.set(["<locale>"], forKey: "AppleLanguages")` to override the UI language; prompt the user to restart the app for the change to take effect.

**How it works:**
- New `AppLanguage` struct in `CoreUtilities` holds a curated European locale list; `AppLanguage.available` filters against `Bundle.main.localizations` at runtime.
- `SettingsViewModel.selectUILanguage(_:)` writes the chosen locale to `AppleLanguages` (or removes the key for "System"), persists the identifier to `UserDefaults.appUILanguage`, and sets `showLanguageRestartAlert = true`.
- `SettingsScreen` observes `showLanguageRestartAlert` and presents an alert telling the user to restart.
- `SettingsRouterModifier` navigates to `UILanguagePickerView`, which passes the selection back via a callback.

**Rejected alternative (Option B):** Custom `LocalizedBundle` wrapper + `.environment(\.locale, ...)` + refactoring all `Strings.*` static lets to computed vars. Chosen not to use because it requires deep refactoring of the Assets module and is fragile (string caching).

**Consequence:** Language change requires an app restart. `Assets/Strings+Settings.swift` has 5 new string keys; `Localizable.xcstrings` has their translations for all 20 supported locales.
