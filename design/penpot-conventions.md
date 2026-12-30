# Penpot conventions (file "Keep")

The file is still named **"Wage"** in Penpot (the app's earlier name); it is the same file.

## Pages

- **One page per user journey**, named after the journey (for example "Add Transaction"), in plan order.
- **Design System:** token spec sheets and components.
- **SF Symbols:** imported system icons as components.
- **Phosphor:** the app's glyph set as components, synced from `design/icons/icons.json` (not published in this repository).
- **Material Symbols:** the Android glyphs as components, `Material Symbols / <name>` (Outlined, weight 400,
  24 dp), one per SF Symbol the Android app maps (`android/scripts/material_symbols.py`).

## Boards

- Name: `<Screen> / <Light|Dark>`, plus ` — <State>` for anything but the default state (for example
  "Split Transaction / Dark — Over Total"). No style names or brackets. Unique within the page.
- Light before Dark for each state.

## Layout on a journey page

- The first board sits at (0,0). Boards sit every 482px across (402 + 80).
- A journey that needs more boards adds a line 1100px lower.
- No titles on the canvas: the page name is the journey. The one exception is the Android header (below).
- To add boards, list the page's `root.children` and append after the right-most board of the line.
- A new journey gets a new page. New pages land last and the API can't reorder them, so drag it into
  place in the Penpot UI. Pages for postponed work go after all scheduled pages.

## Android boards

The Android mockups (`android.md`) live on the same journey page as the iOS ones, below them.

- **Name:** `<Screen> / Android / <Light|Dark>`, plus ` — <State>` (for example
  "Transactions / Android / Dark — Long-press Menu").
- **Size:** 412 × 915, the medium phone the emulator uses. Boards sit every 492px across (412 + 80).
- **Header:** the Android section starts one line (1100px) below the last iOS line, with a header board
  `Android` at its top-left: the word "Android" (Roboto 700, 64) over a 2px `separator` rule as wide as
  the Android row. The Android boards start 200px below the header's top; more Android lines go
  1100px lower each.
- **Kit:** Material components are on the "Design System" page, in an "Android" section, named
  `Android / <Component>` (Top App Bar, Navigation Bar, Bottom Sheet, Dropdown Menu, Snackbar, Dialog,
  Search Bar, Status Bar, Gesture Bar), with a `Mode = Light | Dark` variant property like the iOS ones
  (Navigation Bar also `Selected`). The date range picker is drawn on its board, not a component.
- Status and navigation bars: the Android 15 edge-to-edge status bar (24 dp) and the gesture handle.

## Agent rules

- **One Penpot writer at a time.** All agents share one browser tab, and new shapes land on the active page.
- **Open and check the page in the same call before writing:** `await penpot.openPage(page)`, then compare
  `penpot.currentPage.id` with `page.id`, and stop if they differ. The API refuses writes to any other page.
- **No whole-file search without a page.** `penpotUtils.findShape` and `findShapes` search every page when
  given no root, so always pass `page.root`.
- The Plugin API can't move shapes between pages. Copy and paste them in the Penpot UI.

## Referencing designs

Docs name the page and the boards, never coordinates.

## Icons

Category icons come from the ColorfulIcons set (`shared/Packages/Core/Icons`, `colorful-*`). The Stickers
set is legacy; sticker icons in old mockups are stale. SF Symbols are imported with the
`sf-symbols-to-penpot` skill. UI glyphs moving to Phosphor (KEEP-115) come from the manifest in `design/icons/`
(not published in this repository): use the `Phosphor / <weight> / <name>` components.
