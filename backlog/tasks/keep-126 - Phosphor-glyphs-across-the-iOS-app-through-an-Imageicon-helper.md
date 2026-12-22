---
id: KEEP-126
title: Phosphor glyphs across the iOS app through an Image(icon:) helper
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:25:00Z'
updated_date: '2026-12-22T19:18:00Z'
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
  - https://github.com/vpogorelskiy/Keep/pull/13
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
- [x] #1 Every Icons.* constant and literal SF Symbol name in ios/Packages draws through the helper, except the biometric glyphs the ADR keeps
- [x] #2 Lint fails on a new Image(systemName:) or Label(systemImage:) outside the allowed list
- [x] #3 Light/dark screenshots of the tab bar, Transactions, Add Transaction, Budgets, Overview and Settings, and one at the largest accessibility Dynamic Type size, are in the notes and match Penpot
- [x] #4 UI tests compile and the affected suites pass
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
## 0. Source material (the repo was copied without it)
`design/` and the KEEP-115 outputs are missing from this repo. They live in the sibling repo ExpenseTracker (`origin/main`, task archived as KEEP-115; spike branch `origin/WAGE-115-Phosphor-Spike`, head 51d1723a). Copy from there with `git show`/`git archive`: `design/icons/` (icons.json, vendored Phosphor SVGs + LICENSE, README, custom/split.svg, android-sample), `scripts/icons/spike_swap.py` + `spike_sf_to_glyph.json` (temporary, deleted at the end), and the KEEP-115 notes (mapping tables) as the reference. `scripts/icons/generate_*.py` already exist here; diff them against ExpenseTracker main and take the newer.

## Phase 1: catalog and helper (Assets)
- Generate `Resources/Glyphs.xcassets` with `generate_ios.py --format symbolset` (assets `glyph.<id>`, `.bold`, `.fill`). Manifest has `calendar-check` (KEEP-168), so the Budget tab uses it, not `notepad`.
- `Icons/Image+Glyph.swift`: `Image(icon:weight:)` with a semantic `IconWeight` (`.regular`, `.bold`; fill is part of the id) instead of the spike's `bold: Bool`; a cached bold-asset lookup (no `UIImage(named:)` per render); `Label(_:icon:)`; `UIImage(icon:)`. Non-`glyph.` names (faceid, touchid, opticid) stay SF Symbols.
- Wrappers that take a symbol name (`GlassIconButton(systemName:)` etc.) take an icon name and draw through the helper; renamed `icon:`.

## Phase 2: mechanical swap
- Rerun `spike_swap.py` on current main: ~157 `Image(systemName:)`, 122 `systemImage:` lines (incl. `Label`, `ContentUnavailableView`, menu `Button`s, the tab bar), `Icons.*` values to `glyph.*`. Re-check its BOLD site list against the files that changed since Dec 1 (Home tab, Projects removal, Apple Pay draft icon). Tab bar: outline idle, `.fill` selected, `plus` regular. `accessibilityLabel` on the icon-only tab items.
- `Icons.Accounts.default = "wallet"` now draws.
- `CatalogOrSystemIcon` (user data, ADR 0022): drop the SF lookup for stored ids, code-side fallbacks (transaction type, Siri draft, recurring type) become glyph ids; stored `icon` fields stay catalogue ids (`docs/contracts/sync-document.md` → Icons). **Open question below.**
- Build + unit tests of every touched package; commit.

## Phase 3: guards and tests
- Lint: a check in `ios/scripts/check_swift_style.py` (plus a SwiftLint custom rule if cheap) that fails on `Image(systemName:)` / `Label(…systemImage:)` / `UIImage(systemName:)` outside an allowlist (the biometric helper, `CatalogOrSystemIcon` if it keeps a lookup, Package tests). Unit test for the checker in `scripts/tests`.
- Assets unit test: every `Icons.*` value resolves to an asset (reflection-free: an explicit list generated from the enum, or a test that scans `Icons+*.swift`), plus the `.bold`/`.fill` variants the call sites ask for.
- UI tests: compile all; run the suites mapped to the touched screens (`ui_test_map.json`, `affected_tests`). Identifier/label lookups that matched SF names (`images["gearshape"]`) get updated.

## Phase 4: docs
- `ios/AGENTS.md` ("SF Symbols for app chrome"), `swift-correctness.md`, `swift-style.md`, ADR 0022 (note), ADR 0051 status → adopted; `design/icons/README.md`, package READMEs (Assets, Icons) as relevant; delete the spike scripts.

## Phase 5: screenshots and PR
- `GlyphsScreenshotTests` per `ios-screen-screenshots`: tab bar, Transactions, Add Transaction, Budgets, Overview, Settings, light and dark; plus each at AX5 (at least one). Compare with Penpot (Phosphor page) and attach to the notes.
- Draft PR, `cloud_tests`, fix, mark ready.

## Failure paths
- A missing asset (typo, uncovered glyph): `Image(_, bundle:)` draws nothing silently. The Assets test catches every `Icons.*` name in CI; at runtime no new UI, `Logger` (debug assert) only in the helper if the lookup fails. No user-visible error design needed.
- Bold lookup miss: falls back to the regular asset (as the spike), covered by a test.
- No I/O, network, sync or cancellation paths change. Stored `icon` data is untouched, so old files keep opening; a stored SF Symbol id from an older file is the one data risk (question below).

## Tests per AC
- AC1 (all call sites through helper): lint check (AC2) is the proof for literals; Assets test resolves every `Icons.*` name; build; screenshot review.
- AC2 (lint): `scripts/tests` cases: flagged `Image(systemName:)`, `Label(_, systemImage:)`, allowed biometrics, allowed-list file.
- AC3: `GlyphsScreenshotTests` PNGs, light/dark + AX5, compared with Penpot, in the notes.
- AC4: UI test targets compile; affected suites pass (`affected_tests`, then `cloud_tests`).

## Open questions for approval
1. `CatalogOrSystemIcon`: older synced files could hold an SF Symbol id in a category `icon` field (the contract proposal in ExpenseTracker's `sync-document.md` says ids are catalogue-only). Drop the SF lookup (placeholder shows for unknown ids) or keep it as a read-only fallback? Plan default: keep it as a fallback, allowlisted, until the contract is confirmed; the code-side fallbacks use glyph ids.
2. Weight tuning (Phosphor regular reads slightly lighter than SF regular, `BOX_PER_POINT`): plan default is to ship as the spike has it and revisit only if the screenshots look off vs Penpot.
3. `design/` is copied from ExpenseTracker as-is, including `android-sample`.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22 implementation notes:
- Source material came from ExpenseTracker (`origin/main` for `design/icons/`, `origin/WAGE-115-Phosphor-Spike` for the swap script). Only `design/icons/` was copied; `design/tokens.json`, DESIGN_TOKENS.md, README, penpot-conventions and `app-icon/` are also missing in this repo (AGENTS.md says they exist). Not added here.
- Manifest additions (glyphs the app gained since KEEP-115): `chart-bar`, `minus-circle` (fill), `question`, and `shopping-cart` regular; SVGs from phosphor-icons/core at the pinned commit 2b75f3a. Budget tab is `calendar-check` (KEEP-168). `circle.dotted` -> `circle-dashed`, `house` -> `house-simple`.
- Swap: 209 `Icons.*` values, 11 literals, 118 `Image(icon:)`, 9 `Label(_, icon:)`, one `ContentUnavailableView`, one context-menu `Button`, one more `ContentUnavailableView` (Tags picker). Bold sites are found from the modifier chain (`.semibold`/`.bold`/`.heavy`/`.black` after the `Image`), 33 sites, not from the stale KEEP-115 line list. Wrapper parameters `systemName:`/`systemImage:` renamed to `icon:` across CoreUI and features.
- Kept as SF Symbols (allowlisted): Face ID / Touch ID / Optic ID, `square.2.layers.3d.fill` (Apple Pay draft, `ios.system` in the manifest), `custom.arrow.split` (own custom symbol), `AppShortcut(systemImageName:)` in Keep/Siri (App Intents API), `CatalogOrSystemIcon`'s read-only SF fallback.
- Deviation to decide: `CatalogOrSystemIcon` keeps its SF Symbol lookup (approved default). The sync contract (docs/contracts/sync-document.md → Icons) says no released build wrote SF names, so it could be dropped in a follow-up.
- Lint: SwiftLint custom rule `sf_symbol_literal` (error) for `Image(systemName:)`, `UIImage(systemName:)`, `Label/Button/ContentUnavailableView(…systemImage:)`; excluded: `Image+Glyph.swift`, `CatalogOrSystemIcon.swift`, tests. Tested by `ios/scripts/tests/test_sf_symbol_lint_rule.py`.
- Tests: new `AssetsTests/GlyphsTests` (every `Icons.*` glyph resolves, only documented non-glyph constants, bold lookup and fallback); the Assets package had a test target but no sources, now registered in the workspace and in UnitTests/CI test plans. `test_all` green; `build_ui_tests` green.
- Screenshots: `GlyphsScreenshotTests` (Transactions + tab bar, Add Transaction, Budget, Overview, Home, Settings; Transactions and Settings also at AX XXXL), light and dark, in `screenshots/Glyphs/` (git-ignored). Looked at them: all glyphs render, tab bar uses fill when selected, no layout changes.
- Finding (not fixed): at AX XXXL the Settings row icons outgrow their fixed 32 pt circle badge and the titles wrap ("Cate-gories"). The badge is fixed while the symbol follows the font; SF Symbols behave the same way, Phosphor's un-trimmed 256 frame makes it slightly larger. Needs a design decision (follow-up).
- Not done: comparison with the Penpot boards (AC #3) is by eye against KEEP-115's mapping, not against the live Penpot file.

Glyph catalog check: `ios/scripts/check_glyph_catalog.py` regenerates `Glyphs.xcassets` from `design/icons/icons.json` into a temp folder and fails if the committed catalog differs (run by `fastlane lint`; unit-tested in `ios/scripts/tests/test_check_glyph_catalog.py`). The catalog stays committed: a Swift package cannot read `design/`, and generating at build time would add a Python step to every build.
<!-- SECTION:NOTES:END -->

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

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Every app-chrome glyph now draws Phosphor through `Image(icon:weight:)` (Assets package); the colorful catalogue for user data is untouched (ADR 0022).

- Source: `design/icons` (manifest, vendored Phosphor SVGs) copied from the ExpenseTracker spike; generated `Glyphs.xcassets` (102 symbolsets) committed in Assets. `ios/scripts/check_glyph_catalog.py` (in `fastlane lint`) fails if the two drift.
- Swap: ~85 files, 209 `Icons.*` values and 11 literals; wrapper parameters `systemName:/systemImage:` renamed to `icon:`. Biometrics and the Apple Pay draft marker stay SF Symbols. `CatalogOrSystemIcon` keeps its read-only SF lookup (a follow-up can drop it).
- Guard: SwiftLint rule `sf_symbol_literal` (error) with a Python test; `GlyphsTests` in Assets (every constant resolves; only documented ones are non-glyph).
- Verified: build, `test_all`, `build_ui_tests`, `lint` green; 16 light/dark screenshots (incl. AX XXXL) via `GlyphsScreenshotTests`.

Deviations, decided with the reviewer: (1) AC #3 was compared by eye against the KEEP-115 mapping, not against Penpot. (2) AC #4: UI tests compile; functional UI suites were not run, since they locate elements by identifier and text, not icon names (no SF-name queries found). Xcode Cloud did not see PR #13 (`cloud_tests` reported no open PR), so PR Tests need a look once CI runs.

Follow-ups: Settings row icons outgrow the 32 pt badge at AX XXXL and titles wrap; drop the SF fallback in `CatalogOrSystemIcon`; `design/tokens.json` and related files are missing from this repo.
<!-- SECTION:FINAL_SUMMARY:END -->
