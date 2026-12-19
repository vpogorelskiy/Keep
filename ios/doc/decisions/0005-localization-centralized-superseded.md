# 0005. Localization: Centralized in Assets module (not per-feature .xcstrings)

Status: Superseded by [0008](0008-per-package-localization.md)

**Decision:** All user-facing strings live in `ios/Packages/Core/Assets` in a single `Localizable.xcstrings`. Access via `Strings.{Feature}.{key}`.

**Why:** Avoids translator having to work across 9+ feature packages; single file for translation tooling; consistent namespace.

**Rejected alternative:** Per-feature `Localizable.xcstrings` — harder to audit, harder to translate, inconsistent key naming.

**Supported languages (MVP):** English (`en`) + Russian (`ru`) + 20 additional locales (added `a056d8f`, base codes fixed in `36d42ce`).
