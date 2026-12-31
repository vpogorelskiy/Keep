---
name: ios-add-localization
description: Workflow for adding or updating localized strings and icons in Keep. Use when asked to add a string, localize text, add an icon constant, update translations, or when a hardcoded string is found in a feature module.
---

# Add Localization

Localization is **per package**: each package owns the strings it introduces — both the `Strings.{Feature}` accessor enum and the translations in its own `Localizable.xcstrings`. Feature modules **must not** contain hardcoded strings or icon names.

Paths (per package that owns the string; `{Packages}` is `shared` or `ios/Packages`, ADR 0087):
- Accessors: `{Packages}/{Layer}/{Package}/Sources/{Target}/Localization/Strings+{Feature}.swift`
- Catalog: `{Packages}/{Layer}/{Package}/Sources/{Target}/Resources/Localizable.xcstrings`

The `Assets` module keeps only:
- The base `public enum Strings` and `Strings.Common` (strings shared across features): `shared/Core/Assets/Sources/Assets/Strings/Strings.swift`
- The shared catalog: `shared/Core/Assets/Sources/Assets/Resources/Localizable.xcstrings`
- All Icons (`Icons+{Feature}.swift`) — icons are still centralized in Assets.

The app target keeps `Keep/Localizable.xcstrings` for **App Intents / App Shortcuts** keys only (`voiceInput.intent.*`, `voiceInput.shortcut.*`, and the `${...}` parameter summaries). Siri phrases live in `Keep/AppShortcuts.xcstrings`: each English phrase in `KeepAppShortcutsProvider` is a key, and every locale has a `stringSet` of phrases, each containing `${applicationName}` (ADR 0035). These are resolved from the main bundle by the AppIntents framework and cannot move into a package.

**Where does a new string go?**
- Used by one feature only: the owning feature package.
- Used by two or more packages (two features, or a feature and AppUI): `Strings.Common` in Assets (neither features nor AppUI may depend on a feature main target).
- AppUI-only: the AppUI package.

---

## Adding a New String

### Step 1 — Choose or create the Strings extension file

File: `{Packages}/{Layer}/{Package}/Sources/{Target}/Localization/Strings+{Feature}.swift`

If the file doesn't exist yet, create it (note the `import Assets` — the base `Strings` enum lives there):
```swift
import Foundation
import Assets

extension Strings {
    public enum FeatureName {
        // strings go here
    }
}
```

Also make sure the package's `Package.swift` has `defaultLocalization: "en"` and the main target declares `resources: [.process("Resources")]`.

### Step 2 — Add the string constant

```swift
public static let myKey = String(
    localized: "featurename.mykey",
    defaultValue: "My Default Text",
    bundle: .module
)
```

A string with plural forms takes its count through interpolation. `String.localizedStringWithFormat` works on iOS only: on Android it shows the catalog's raw plural pattern (`check_xcstrings_locales.py` fails on it in `shared/`):

```swift
public static func rows(_ count: Int) -> String {
    String(localized: "featurename.rows", defaultValue: "\(count) rows", bundle: .module)
}
```

Key naming: `{featurename}.{descriptor}` — all lowercase, dots as separators. `bundle: .module` resolves to the declaring package's own resource bundle.

### Step 3 — Add translations to Localizable.xcstrings

File: the owning package's `Sources/{Target}/Resources/Localizable.xcstrings`

**All 21 supported locales must be present.** The list (also in `ios/AGENTS.md`):

| Code | Language | Code | Language |
|------|----------|------|----------|
| `en` | English (base) | `sv` | Swedish |
| `en-GB` | British English | `nb` | Norwegian Bokmål |
| `pt-BR` | Brazilian Portuguese | `da` | Danish |
| `ru` | Russian | `fi` | Finnish |
| `de` | German | `pl` | Polish |
| `es` | Spanish | `cs` | Czech |
| `fr` | French | `sk` | Slovak |
| `it` | Italian | `uk` | Ukrainian |
| `pt` | Portuguese | `ro` | Romanian |
| `nl` | Dutch | `hu` | Hungarian |
| `sr-Latn` | Serbian (Latin script only) | | |

**The app's name is never typed into a string.** Write `{appName}` where it goes (`AppConstants.nameToken`, Assets) in the catalog values and in `defaultValue`, and end the accessor with `.resolvingAppName()` (for a format function, call it on the localized format before `String(format:)`):

```swift
public static let shareApp = String(
    localized: "about.share_app",
    defaultValue: "Share {appName}",
    bundle: .module
).resolvingAppName()
```

The name itself is `AppConstants.name`. Word the sentence so it reads right with any name: no inflected forms (Finnish `{appName}in` is fine, as the suffix follows a consonant-ending name, but prefer "the {appName} app"), no sentence that starts with the name followed by a verb in English ("Keep" is a verb). Only the strings the system reads without our code hold the name literally: `CFBundleDisplayName`, `NSFaceIDUsageDescription` (`InfoPlist.xcstrings`) and `walletPayment.intent.description`; the app's unit test `AppNameTests` keeps them equal to `AppConstants.name`, and `check_xcstrings_locales.py` fails on the name anywhere else.

**Ordering convention** used throughout the catalog: `en`, `en-GB`, `pt-BR`, `ru`, `de`, `es`, `fr`, `it`, `pt`, `nl`, `sv`, `nb`, `da`, `fi`, `pl`, `cs`, `sk`, `uk`, `ro`, `hu`, `sr-Latn`. Follow it for consistency. Serbian plurals need the categories `one`, `few` and `other`. Run `python3 -I scripts/check_xcstrings_locales.py` to find missing locales, plural categories and placeholder mismatches.

Add an entry following the existing JSON structure (abridged here — include **all 21 locales** in practice):
```json
"featurename.mykey" : {
  "comment" : "Short description of where/how this string is used.",
  "extractionState" : "manual",
  "localizations" : {
    "en"    : { "stringUnit" : { "state" : "translated", "value" : "My Default Text" } },
    "en-GB" : { "stringUnit" : { "state" : "translated", "value" : "My Default Text" } },
    "pt-BR" : { "stringUnit" : { "state" : "translated", "value" : "Meu texto" } },
    "ru"    : { "stringUnit" : { "state" : "translated", "value" : "Мой текст" } },
    "de"    : { "stringUnit" : { "state" : "translated", "value" : "Mein Text" } }
    // ...remaining locales: es, fr, it, pt, nl, sv, nb, da, fi, pl, cs, sk, uk, ro, hu
  }
}
```

For a real reference of a fully-translated key, see `voiceInput.title` in the VoiceInput package's catalog.

**If a translation is genuinely unknown**, still include the locale but mark it as needing review:
```json
"fi" : { "stringUnit" : { "state" : "needs_review", "value" : "<best-effort translation>" } }
```
Do **not** omit locales — missing locales silently fall back to `en`, which masks gaps.

**Placeholders** (`%lld`, `%@`, `%1$@`, …) must be preserved verbatim in every translation. Re-order positional arguments with `%1$@` / `%2$lld` syntax if grammar requires it.

### Step 4 — Use the string in the feature module

```swift
// ✅ Correct
Text(Strings.FeatureName.myKey)

// ❌ Never do this
Text("My Default Text")
```

---

## Adding an Icon Constant

### Step 1 — Choose or create the Icons extension file

File naming: `Icons+{Feature}.swift`

```swift
import Foundation

extension Icons {
    public enum FeatureName {
        public static let `default` = "square.stack"
        public static let iconOptions: [String] = [
            "square.stack", "list.bullet", "chart.bar"
        ]
    }
}
```

### Step 2 — Use in feature module

```swift
// ✅ Correct
Image(systemName: Icons.FeatureName.default)

// ❌ Never do this
Image(systemName: "square.stack")
```

---

## Fixing a Hardcoded String Found in a Feature Module

1. Identify the string and its feature context
2. Create/update the `Strings+{Feature}.swift` extension **in the owning package** (or `Strings.Common` in Assets if shared by multiple features)
3. Add to that package's `Localizable.xcstrings` with translations for **all 21 supported locales** (see Step 3 above)
4. Replace the hardcoded value in the feature module with `Strings.{Feature}.{key}`

---

## Verification

From `ios/`, build the app to catch missing symbols, then run the owning package's tests:

```bash
bundle exec fastlane build
bundle exec fastlane test_package package:<PackageDirectoryName>
```

Fastlane runs package tests from the package root itself; never `cd` into a package and call `xcodebuild`.
