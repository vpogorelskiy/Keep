# Penpot conventions (file "Keep")

## Pages

- **One page per user journey**, named after the journey (for example "Add Transaction"), in plan order.
- **Design System:** token spec sheets and components.
- **SF Symbols:** imported system icons as components.
- **Phosphor:** the app's glyph set as components, synced from `design/icons/icons.json` (not published in this repository).

## Boards

- Name: `<Screen> / <Light|Dark>`, plus ` — <State>` for anything but the default state (for example
  "Split Transaction / Dark — Over Total"). No style names or brackets. Unique within the page.
- Light before Dark for each state.

## Layout on a journey page

- The first board sits at (0,0). Boards sit every 482px across (402 + 80).
- A journey that needs more boards adds a line 1100px lower.
- No titles on the canvas: the page name is the journey.
- To add boards, list the page's `root.children` and append after the right-most board of the line.
- A new journey gets a new page. New pages land last and the API can't reorder them, so drag it into
  place in the Penpot UI. Pages for postponed work go after all scheduled pages.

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

Category icons come from the ColorfulIcons set (`ios/Packages/Core/Icons`, `colorful-*`). The Stickers
set is legacy; sticker icons in old mockups are stale. SF Symbols are imported with the
`sf-symbols-to-penpot` skill. UI glyphs moving to Phosphor (KEEP-115) come from the manifest in `design/icons/`
(not published in this repository): use the `Phosphor / <weight> / <name>` components.
