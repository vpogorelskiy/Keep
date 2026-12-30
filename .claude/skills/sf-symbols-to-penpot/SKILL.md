---
name: sf-symbols-to-penpot
description: Export SF Symbols (Apple's system icons) to clean vector SVGs and import them into a Penpot file as reusable components, then place or swap them into Penpot screen designs at the right weight and point size. Use this whenever the user wants SF Symbols, iOS/macOS system icons, or `Image(systemName:)` icons in Penpot — e.g. "add the app's SF symbols to penpot", "export sf symbols to svg", "my penpot mockup needs the real tab bar icons", "replace the placeholder icons in the penpot design", or when recreating SwiftUI/UIKit screens in Penpot that use system symbols — even if they don't say "SF Symbols" explicitly.
---

# SF Symbols → Penpot

Turns SF Symbols into Penpot components named `SF Symbols / <weight> / <name>` and helps place
them into designs. Everything runs locally on macOS: the symbols are rendered by the OS, converted
to SVG, served from 127.0.0.1, and pulled into Penpot through the Penpot MCP (`mcp__penpot__*`).

**License:** Apple permits SF Symbols only in mockups/designs for Apple-platform UI. Keep exports
local and the Penpot instance private; mention this if the user talks about publishing or sharing.

## Prerequisites

- macOS with Xcode command line tools (`swift`), `pdftocairo` (`brew install poppler`), `python3`.
- A Penpot file open in the browser with the Penpot MCP plugin connected. Read the Penpot
  high-level overview tool first if you haven't in this session.
- Optional: SF Pro uploaded to Penpot (Dashboard → team → Fonts → Add custom font, using the
  static `SF-Pro-Text-*.otf` / `SF-Pro-Display-*.otf` from `/Library/Fonts`, not the variable
  `SF-Pro.ttf`). After uploading, the user must reload the Penpot tab and reopen the plugin before
  `penpot.fonts.all` lists them. The grid labels use SF Pro Text when present, otherwise Inter.

## Workflow

Scripts live in `scripts/` next to this file. Put generated files in a working folder the user
can find (e.g. `~/Desktop/sf-symbols/`) or a scratch directory.

### 1. Decide which symbols and weights

- **From a Swift codebase**: run
  `python3 -I scripts/collect_symbol_names.py <sourceRoot> --literals-path Icons/ > names.txt`.
  It picks up every `systemName:`/`systemImage:` literal, plus all symbol-shaped string literals in
  files whose path contains a `--literals-path` substring (point it at the folder of icon-name
  constants if the project centralizes them; check how the project does it first). Keep the
  substring narrow: a broad one like `Icons/` can also match icon-catalog packages whose image
  names happen to be valid symbol names ("bus", "cart"), which bloats the export. The list is only
  candidates; non-symbols (asset-catalog image names) are filtered out by the exporter.
  In Keep, run it on `shared/Packages` and `ios/Packages` with `--literals-path Assets/Sources/Assets/Icons/`.
  That's where all SF Symbol names live; `Core/Icons` is the image catalog.
- **From the user**: write the names they give, one per line, to `names.txt`.
- **Weights**: default `regular,medium,semibold,bold` covers typical apps. To be precise, check
  the code: `.fontWeight(.semibold)`, `.font(.title2.weight(.bold))` etc. Every weight multiplies
  the component count, so don't export all nine unless asked.

### 2. Build the SVGs

```bash
bash scripts/build_svgs.sh names.txt ~/Desktop/sf-symbols regular,medium,semibold,bold
```

This renders each symbol at 64 pt (medium scale) to a vector PDF with SwiftUI's `ImageRenderer`,
converts it with `pdftocairo`, handles knockouts (see below), and packs the paths into
`chunks/chunk_NN.json`. Read its summary: exported count, `skipped.txt` (not SF Symbols),
`knockout_symbols.txt`, `approximated_symbols.txt`, and "still raster" (should be 0).

Spot-check a few SVGs before importing: `qlmanage -t -s 128 -o <tmpdir> <svg files>` and view the
PNGs, including at least one approximated symbol.

### 3. Serve the chunks

Run in the background: `python3 -I scripts/cors_server.py ~/Desktop/sf-symbols/chunks 8765`.
The Penpot plugin can `fetch("http://127.0.0.1:8765/chunk_00.json")`. Don't paste path data or
base64 into `execute_code` by hand; long literal payloads get corrupted when retyped. Stop the
server when the import is done.

### 4. Import into Penpot

1. Send the full contents of `scripts/penpot_import.js` as one `execute_code` call. It registers
   `storage.sfs`. Plugin storage is wiped whenever the user reloads Penpot or the plugin, so
   resend the file if `storage.sfs` is missing.
2. Load the data: `return await storage.sfs.load("http://127.0.0.1:8765", <chunkCount>);`
3. Put the components on their own page so they don't collide with designs:
   ```js
   const page = penpotUtils.getPageByName("SF Symbols") || penpot.createPage();
   page.name = "SF Symbols";
   await penpot.openPage(page);
   ```
4. Import one weight per `execute_code` call (about 100 symbols each), stacking sections
   vertically, e.g. `storage.sfs.importWeight("regular", 0)`, then `("medium", 1300)`, and so on.
   Allow about 1300 px per 96 symbols at 12 columns. It skips names that already exist as
   components, so a re-run only adds new ones; place new additions in a new section.
5. Verify: count components per path (`penpot.library.local.components`) and export a section
   with `export_shape` to look at it. Grouping a section temporarily for the export works; ungroup
   afterwards. Check the approximated symbols in particular.
6. Switch back to the design page with `penpot.openPage(...)` when done.

### 5. Use the symbols in designs (optional)

`storage.sfs.place(parent, weight, name, pt, cx, cy, color)` adds an instance centered at
(cx, cy). `storage.sfs.swapIcon(oldShape, weight, name, pt, color)` replaces a placeholder icon
in place, keeping its center and z-order. `color` is `"#RRGGBB"` or `["#RRGGBB", opacity]`.

`pt` is the SwiftUI font size the symbol is drawn at. Components are 64 pt, so instances are
scaled by `pt / 64`, which keeps Apple's padding box and stays consistent across symbols.
Text-style sizes (iOS, default Dynamic Type):

| Style | pt | Style | pt |
|---|---|---|---|
| largeTitle | 34 | headline / body | 17 |
| title | 28 | callout | 16 |
| title2 | 22 | subheadline | 15 |
| title3 | 20 | footnote | 13 |
| caption | 12 | caption2 | 11 |

Take the weight from the code (`.font(.title2).fontWeight(.semibold)` means semibold at 22 pt).
System tab bar items look right at about 24 pt regular. `.imageScale(.small/.large)` is not
modeled; the components are medium scale.

## How knockouts are handled (and the known gaps)

Some symbols cut one shape out of another (the check in `checkmark.circle.fill`, the gap between
the pages of `doc.on.doc`). SwiftUI draws these with masks, which `pdftocairo` can only express
as raster images. `build_svgs.sh` detects them and:

- **Re-renders in palette mode.** If the layers then come out as plain paths (typically the
  `*.circle.fill` / `*.square.fill` family), they go to `knockout_symbols.txt`. The importer makes
  a true cut-out with a boolean difference (base minus the black cutter layer).
- **Otherwise sanitizes.** The vector clip shape is kept and the raster gap mask is dropped. These
  go to `approximated_symbols.txt`; most look right minus a hairline gap, but stacked symbols
  (`rectangle.stack`, `square.stack`) turn into solid blobs. For any that look wrong, tell the user
  to export them from Apple's SF Symbols app (File ▸ Export Symbol…, use the Regular-M layer) and
  import that SVG with `sfs.importSymbol` after converting it to an entry.

## Pitfalls this skill already accounts for

These come from real failures; keep them in mind if you change the scripts:

- `NSImage(systemSymbolName:)` drawn into a PDF context rasterizes, even with palette or
  non-template settings. Only SwiftUI `ImageRenderer` gives vector output.
- The installed SF Pro fonts do not contain SF Symbols glyphs, so the font can't be used to
  extract them.
- `penpot.createShapeFromSvg` drops the new shape into any board under its position. A shape
  inside a component's main board can't become a component ("Cannot create a component from the
  given shapes"), which is why `fromSvg` reparents to `penpot.root` immediately.
- The SVG importer adds a `base-background` rect. Never include it in a boolean difference.
- Penpot shape proxies aren't identity-equal. Compare `.id`, not objects.
- `penpot.fonts.findByName("Inter")` can return "Inter Tight". Match `f.name` exactly.
- Main components are boards and get a white fill by default; the importer clears it.

## Reporting back

Tell the user: how many components per weight were created, which names were skipped as non-SF
Symbols, which were approximated (and any that look wrong in the export check), where the SVGs
are on disk, and that the components live on the "SF Symbols" page. If they also want SF Pro in
their designs and it isn't uploaded yet, point them to the Prerequisites steps.
