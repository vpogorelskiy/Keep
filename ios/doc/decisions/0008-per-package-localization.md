# 0008. Per-package localization (split of central Localizable.xcstrings)

Status: Accepted

**Decision:** Each SPM package owns the strings it introduces: accessor enum in `Sources/{Target}/Localization/Strings+{Feature}.swift` (extends `Strings` from Assets, `bundle: .module`) and translations in its own `Sources/{Target}/Resources/Localizable.xcstrings`. Assets retains only the base `Strings` enum, `Strings.Common` for strings used by 2+ feature packages, and all Icons.

**Why:** The central Assets catalog grew to ~975KB / 318 keys and every string change touched a shared module. Per-package catalogs keep translations next to the code that uses them and shrink rebuild scope.

**Rejected alternatives:**
- Moving App Intents / App Shortcuts strings (`voiceInput.intent.*`, `voiceInput.shortcut.*`, `${...}` phrases) into the VoiceInput package — not possible: the AppIntents framework resolves them from the main bundle (`LocalizedStringResource`, shortcut phrase extraction), so they stay in `Keep/Localizable.xcstrings`.
- Duplicating shared strings per feature — rejected in favor of `Strings.Common` in Assets, because features may not depend on sibling feature main targets and duplication drifts.

**Consequence:** New strings go in the owning package (see the `ios-add-localization` skill). Packages with strings need `defaultLocalization: "en"` + `resources: [.process("Resources")]`. A string needed by a second feature must be moved to `Strings.Common` (Assets), not imported across features. VoiceInput resolves raw-key lookups (parser keywords, VoiceInputManagerError) via its own `Bundle.module` now, not `AssetsBundle.bundle`.
