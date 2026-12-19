---
id: KEEP-126
title: Phosphor glyphs across the iOS app through an Image(icon:) helper
status: To Do
assignee: []
created_date: '2026-12-01T12:25:00Z'
updated_date: '2026-12-01T14:00:00Z'
labels:
  - design
  - icons
  - android
  - skip
milestone: m-8
dependencies:
  - KEEP-115
references:
  - >-
    backlog/tasks/keep-115 -
    Phosphor-icons-as-the-shared-glyph-set-for-iOS-and-Android-replacing-SF-Symbols.md
  - ios/Packages/Core/Assets/Sources/Assets/Icons/Icons.swift
  - ios/doc/decisions/0051-phosphor-glyphs-for-app-chrome.md
  - design/icons/README.md
  - design/icons/icons.json
  - scripts/icons/generate_ios.py
type: enhancement
project: ios
ordinal: 3000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 0. **Base branch:** `main`.

### Goal
Apply KEEP-115's outcome to the whole app. Every `Icons.*` constant and literal `Image(systemName:)` / `Label(systemImage:)` draws a Phosphor glyph from the generated asset catalog through one helper. The 3 biometric glyphs (faceid, touchid, opticid) keep their SF Symbols on iOS by decision.

### Why
With Skip the SwiftUI views are shared with Android, and SF Symbols can't ship there. One helper (`Image(icon:)`, `Label(_:icon:)`) gives Android one place to resolve glyphs, from the vectors KEEP-115's generator produces.

### Scope
- Helper API in Assets (or CoreUI) that keeps the `Icons.*` API and takes the weight from the manifest.
- Replace all call sites (88 names in scope; tab bar selected states use the fill weight; bold where the mapping says so).
- A lint check (SwiftLint custom rule or `check_swift_style.py`) that fails on a new `systemName:`/`systemImage:` outside the allowed list (biometrics).
- Screenshots of the main screens, light and dark, plus the largest accessibility Dynamic Type size.
- Penpot screens use the Phosphor components (KEEP-115 built them).

Depends on KEEP-115 (manifest, generator, ADR). If its ADR decides against Phosphor everywhere, rescope or archive this task.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Every Icons.* constant and literal SF Symbol name in ios/Packages draws through the helper, except the biometric glyphs the ADR keeps
- [ ] #2 Lint fails on a new Image(systemName:) or Label(systemImage:) outside the allowed list
- [ ] #3 Light/dark screenshots of the tab bar, Transactions, Add Transaction, Budgets, Overview and Settings, and one at the largest accessibility Dynamic Type size, are in the notes and match Penpot
- [ ] #4 UI tests compile and the affected suites pass
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Comments

<!-- COMMENTS:BEGIN -->
created: 2026-12-01T13:55:00Z

---

Reuse from KEEP-115 (2026-12-01):

- **Decision:** ADR 0051. Phosphor for all app chrome as generated custom symbols, SF Symbols kept only for faceid / touchid / opticid, split stays `custom.arrow.split` (`Image(customSymbol:)`), colorful catalogue unchanged for user data.
- **Generated catalog:** `python3 -I scripts/icons/generate_ios.py --format symbolset --out ios/Packages/Core/Assets/Sources/Assets/Resources/Glyphs.xcassets` (assets `glyph.<id>`, `.bold`, `.fill`; manifest `design/icons/icons.json`, docs `design/icons/README.md`). Symbolsets follow Dynamic Type and the text baseline but not the font weight, so the weight is chosen per call site. The manifest only lists which weights exist, so "takes the weight from the manifest" in the Scope should read "bold at the call sites the mapping lists".
- **Mapping and bold call sites:** KEEP-115 notes, "AC #1 mapping" tables (Weight column lists the 34 semibold/bold sites by constant).
- **Mechanical swap already done on the local branch `KEEP-115-Phosphor-Spike`** (not merged, based on main before Projects removal and Home tab): commit 8990c03e swaps all 117 `Image(systemName:)` sites, 9 `Label(_:systemImage:)`, one `ContentUnavailableView`, one context-menu `Button` and 189 `Icons.*` values; `Image(icon:bold:)` / `UIImage(icon:)` in `Assets/Icons/Image+Glyph.swift`. It built first time and passed the screenshot lane. Commit 51d1723a adds the script and data (`scripts/icons/spike_swap.py`, `spike_sf_to_glyph.json`) to rerun the swap on current main (re-check its BOLD line list).
- **Screenshot suite:** `GlyphsScreenshotTests` on that branch (Transactions + tab bar, Add Transaction, Settings, each also at AX5); add Budgets and Overview for AC #3. SF baseline composites are in the spike worktree under `screenshots/Glyphs-SF-vs-Phosphor/`.
- **Spike gaps to close here:** a semantic weight API (`Image(icon:weight:)`) instead of `bold: Bool`; cache the bold lookup (the spike calls `UIImage(named:)` per render); `Label(_:icon:)`; an Assets unit test that every `Icons.*` glyph name resolves; `accessibilityLabel` on the icon-only tab items; `CatalogOrSystemIcon` without the SF lookup, its code-side fallbacks (transaction type, Siri draft, recurring type) as glyph ids (`docs/contracts/sync-document.md` → Icons); update `ios/AGENTS.md` / swift rules ("SF Symbols for app chrome") and ADR 0022.
- **Tab bar:** Home `house-simple`, Transactions `list-bullets`, Budget `notepad` (`target` bold/fill are in Penpot as a candidate, not in the manifest yet), Overview `chart-pie-slice`; fill for the selected tab; `plus` is drawn regular. The Transactions empty state moves to `list-bullets`; `Favorites.layoutList` then shares it (revisit with the Home tab).
- **Penpot:** components `Phosphor / <weight> / <name>` and `Keep / regular / split` on page "Phosphor"; sync steps in `design/icons/README.md` → Penpot.
- **Found along the way:** `Icons.Accounts.default = "wallet"` isn't an SF Symbol (draws nothing today); Phosphor `wallet` fixes it.

---

created: 2026-12-01T14:00:00Z

---

`KEEP-115-Phosphor-Spike` is now on origin (head 51d1723a), so it can be fetched from any machine. It's still not for merging: start from main and rerun `scripts/icons/spike_swap.py`.

---
<!-- COMMENTS:END -->
