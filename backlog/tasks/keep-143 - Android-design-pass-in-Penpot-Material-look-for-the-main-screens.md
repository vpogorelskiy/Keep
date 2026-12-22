---
id: KEEP-143
title: 'Android design pass in Penpot: Material look for the main screens'
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-22T11:56:00Z'
labels:
  - design
  - android
  - skip
milestone: m-8
dependencies:
  - KEEP-132
  - KEEP-113
references:
  - design/README.md
  - design/penpot-conventions.md
  - design/DESIGN_TOKENS.md
  - https://github.com/vpogorelskiy/Keep/pull/14
type: task
project: android
ordinal: 10000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. Design work in Penpot plus docs; no app code.

### Why
SkipUI renders SwiftUI as Jetpack Compose with Material 3, so the Android app is a Material app, not a copy of the iOS design (KEEP-113). Penpot is the source of truth, and every Android screen task's Definition of Done compares screenshots with Penpot, so Penpot needs Android boards first.

### Scope
1. Start from the KEEP-132 screenshots: what SkipUI gives by default and where it falls short.
2. Android boards in Penpot for: tab bar or navigation bar, Transactions list, Add Transaction, Home, Budgets, Overview, Settings root, the space open/create flow, the app lock overlay.
3. Decide the Android counterparts of iOS-only patterns: swipe actions (long-press menu or swipe-to-dismiss), multi-detent sheets (one detent or full screen), the glass toolbar, the tab bar's Add button (FAB?).
4. Map the tokens (colors, type scale, radii) to Material roles; record it in `design/DESIGN_TOKENS.md` or a new `design/android.md`.
5. `design/penpot-conventions.md`: how Android boards are named and organised.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Penpot has Android boards for the screens in scope, light and dark
- [x] #2 The Android counterparts of swipe actions, multi-detent sheets, the glass toolbar and the Add tab are decided and drawn
- [x] #3 The token-to-Material mapping and the Android board conventions are documented under design/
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
Design work in Penpot plus docs under design/; no app code. Penpot MCP must be connected (it wasn't at planning time).

### Decisions (user, 2026-12-22)
- `design/`: restore README.md, DESIGN_TOKENS.md, penpot-conventions.md and tokens.json from ExpenseTracker main; icons/ and app-icon/ stay out of the public repo.
- No Material You dynamic color: the teal brand palette on every device.
- Token values: same as iOS (one `semantic/color` set); a `platform/android` set only for Material roles nothing fits.
- The + stays inside the navigation bar (5 slots, + in the middle), as on iOS; no FAB.

### Pattern decisions (AC #2)
| iOS pattern | Android counterpart | Why |
|---|---|---|
| Tab bar with a middle + (tap: Add, hold: voice) | M3 Navigation bar with 5 slots: Home, Transactions, +, Budget, Overview. The + slot has no label and no selected state; tap opens Add Transaction, long-press opens voice input; the Hold + to speak tip points at it | User's choice: same mental model on both platforms (not idiomatic Material, accepted) |
| Glass toolbar (gear left, title centred, glass buttons) | M3 top app bar: left-aligned title, flat icon actions (search, settings) on the right, tonal fill on scroll; no glass | What SkipUI already renders (KEEP-132); glassEffect doesn't exist on Android |
| Swipe actions (confirm/favorite, delete/skip/copy) | Keep the swipes (SkipUI renders them as flat colour blocks), and add a long-press menu (M3 dropdown) with the same actions as the accessible, discoverable path. Delete shows a snackbar with Undo where iOS deletes in place | Swipes work and are shared code; long-press is what Android users try first and what TalkBack reaches |
| Multi-detent sheets (.medium/.large) | M3 modal bottom sheet: medium → partially expanded, large → expanded; content-height sheets (keypad, pickers) wrap their content. Settings opens as a full-screen destination (pushed), not a sheet | M3 bottom sheets have exactly these two states; a large settings tree is a screen on Android |
| Custom period popover | M3 date range picker (modal), app tint, the app's first weekday | Gap from KEEP-132 |
| Alerts / confirmation | M3 dialog | Platform default |
| Toast | M3 snackbar (bottom, above the nav bar) | Platform default |

### Phases
0. **design/ docs** (after Q1): restore the files, commit.
1. **Penpot kit** on the "Design System" page, an "Android" section: Roboto type styles for the M3 type scale mapped to `type.*`; Material Symbols components for the glyphs the screens use (the same mapping as ADR 0079 / android/scripts/material_symbols.py on `skip`); components: top app bar, navigation bar (5 slots with the + action, selected state), bottom sheet (partial/expanded), dropdown menu, snackbar, dialog, outlined text field / search bar, date range picker. Light and dark through tokens.
2. **Token → Material mapping**: `design/android.md` with the M3 colour roles (primary = accent, onPrimary = on-accent, primaryContainer/secondaryContainer = accent-soft, background = bg.grouped, surface = bg.surface, surfaceContainerHigh = bg.surface-raised, onSurface = text.primary, onSurfaceVariant = text.secondary, outlineVariant = separator, error = money.negative, …), the type scale (displaySmall ← amount-hero, titleLarge ← title, bodyLarge ← body, labelLarge ← control, …), the shape scale (radius.* → M3 shapes), the pattern table above, and what the Android shell must set (MaterialTheme colour scheme, so date pickers and text fields stop using Material blue) as a note for KEEP-144. Link it from design/README.md and DESIGN_TOKENS.md.
3. **Boards** (412×915, the medium phone the emulator uses), light and dark, on each journey's existing page:
   - Transactions list: default (nav bar with +), long-press menu, search, custom period date range picker
   - Add Transaction: partially expanded sheet with keypad, expanded with the keyboard
   - Home, Budget, Overview (default each)
   - Settings root (pushed screen)
   - Space open/create: Space Recovery (file can't be opened) and the opening overlay
   - App lock: lock screen and privacy cover
   Built from the components of phase 1 and checked against the KEEP-132 screenshots (backlog/docs/keep-132/).
4. **Conventions**: design/penpot-conventions.md gets an Android section: boards named `<Screen> / Android / <Light|Dark>` (+ ` — <State>`), on the same journey page as iOS, on their own line below the iOS boards, 412 wide, every 492 px; kit components under `Android / …`; Material Symbols as `Material Symbols / <name>`.
5. **Review**: export every Android board (PNG, kept out of the repo), look at each next to its iOS board, fix, list the boards in the notes, final summary, PR.

### Failure paths
n/a (no app code). Penpot risks: one writer at a time; open and check the page before writing; never search the whole file without a page root (penpot-conventions.md → Agent rules).

### Tests per AC
- AC #1: an export of each board in the list above, light and dark, reviewed against the iOS board and the KEEP-132 screenshot; list in the notes.
- AC #2: the pattern table in design/android.md, plus the boards that show each one (nav bar with +, long-press menu, bottom sheet states, top app bar).
- AC #3: design/android.md and the Android section of design/penpot-conventions.md exist, the links from design/README.md resolve, and the tokens named in the mapping exist in tokens.json (a quick script check).
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22: plan approved by the user, with the + inside the navigation bar instead of a FAB, brand palette only (no dynamic color), and design/ docs + tokens restored from ExpenseTracker (icons/ and app-icon/ stay out).

2026-12-22: user: Android boards go on the iOS journey pages as planned, with a header above the Android row so it stands apart from the iOS boards (an exception to 'no titles on the canvas'; penpot-conventions.md says so).

2026-12-22: design/android.md written (patterns, colour roles, type scale, shapes) and the Android section of penpot-conventions.md, with the header. Every token android.md names exists in tokens.json except the three platform/android ones, which phase 1 creates in Penpot. SkipUI's own SwiftUI-text-style → Material mapping couldn't be read here (no SkipUI sources on this Mac); KEEP-144 checks it against the type table.

2026-12-22: the Penpot file is still named "Wage" (the app's old name); it has the same token sets and boards. Phase 1 in Penpot: token set platform/android (3 inverse roles x 2 modes); page "Material Symbols" with 51 components; Design System page, section "Android (Material 3)": Status Bar, Top App Bar, Gesture Bar, Navigation Bar (Selected x Mode), Search Bar, Dropdown Menu, Snackbar, Dialog, Bottom Sheet, each with a Mode variant. The light search bar moved to bg.surface-raised (bg.icon-container equals bg.grouped in light mode); the + slot is a 48 dp accent circle.

2026-12-22: boards done. 28 Android boards (14 screens/states x light and dark) on 7 journey pages, each row under an "Android" header: Transactions (default, Search Results, Long-press Menu, Custom Period, Deleted/Undo), Add Transaction (expanded) and Favorite Picker (partially expanded), Home, Budget, Overview, Settings (pushed), App Lock and its app-switcher cover, Space Recovery (File Problem). Built by cloning the iOS boards: iOS chrome replaced by the kit, content widened from 402 to 412, SF Pro to Roboto (17/15/13/12 to 16/14/12/11), SF Symbols to Material Symbols, iOS content components detached. Exports of each page reviewed one by one (not committed: Penpot is the source of truth; the boards are listed in design/android.md). Decisions while drawing (in android.md): surfaceContainer is bg.surface-raised so a menu stands out on dark cards; the + is a 48 dp accent circle; glass toolbar buttons in sheets become flat; Favorite Picker opens partially expanded; search moves to the top; "Unlock" and "Save to New File" wording. Not drawn: the "Opening your data…" overlay (no iOS board to start from). The fingerprint glyph's SVG doesn't import into Penpot (createShapeFromSvg rejects it), so the unlock button uses lock.

Open: design/tokens.json lacks the new platform/android set until it is re-exported from Penpot's Tokens panel (the plugin API can't export, and the file is never hand-edited).

DoD #1-#3 n/a: no code changes (design and docs only). DoD #4: design/README.md, DESIGN_TOKENS.md, penpot-conventions.md and the new android.md updated.

2026-12-22: user: the Android navigation bar shows icons only, like iOS (no labels). The kit's Navigation Bar variants lost their labels and are 64 dp high; every board's bar and the Undo snackbar moved down to match; exports of Transactions, Home, Budget and Overview refreshed. KEEP-144: pass the tab names as content descriptions for TalkBack.

tokens.json: platform/android set added through the Penpot Plugin API, the same plugin export route as the first version (brand/indigo and semantic/chart still skipped). The six existing sets match Penpot value for value; only the API's token order differs in semantic/color, so the file keeps its order. generate_colorsets.py: no changes under ios/.

2026-12-22: the board exports in backlog/docs/keep-143/ were dropped from the branch history (user's call): they go stale as soon as Penpot changes and add 1 MB to main's history. Penpot is the record; design/android.md lists the boards.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Android design pass for Material 3, Penpot plus docs, no app code. design/ restored from the pre-publication repo (README, DESIGN_TOKENS, penpot-conventions, tokens.json; regenerating the colorsets from it changes nothing). design/android.md: the Android counterparts of iOS-only patterns (+ kept in a five-slot navigation bar as decided, M3 top app bar instead of the glass toolbar, swipes plus a long-press menu and snackbar Undo, two-state bottom sheets, Settings as a pushed screen, M3 date range picker), the token-to-Material colour roles (new token set platform/android for the inverse roles), type scale and shapes, and the list of boards. penpot-conventions.md: Android boards on each journey page under an Android header. In Penpot: a Material Symbols page (59 glyphs), an Android kit on the Design System page (Status Bar, Top App Bar, Navigation Bar, Gesture Bar, Search Bar, Dropdown Menu, Snackbar, Dialog, Bottom Sheet, with Mode variants), and 28 Android boards on 7 pages. Verified by exporting every board and reviewing each against its iOS board (exports not committed; the boards are listed in design/android.md). tokens.json carries the platform/android set (plugin export). Follow-up: KEEP-144 applies the colour roles and checks SkipUI's text-style mapping.
<!-- SECTION:FINAL_SUMMARY:END -->
