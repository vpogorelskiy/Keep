# 0065. App Store screenshots: exported from Penpot, simulator pipeline kept alongside (2026-12-11)

Status: Accepted (KEEP-037). Amends 0064: the listing's screenshots come from Penpot; the 0064 pipeline stays.

**Decision:**
- The screenshots in the App Store listing are exported from the Penpot page "App Store Screenshots". The en-US row
  of seven boards is the template, built from the app's vector mockups. Every other store language is a copy of
  that row with its texts swapped, one row per language.
- The texts come from the repo: `scripts/store_screenshots/mockup_texts.py` builds them from the app's xcstrings,
  `DefaultCategories.json`, `languages.json` and `mockup_extras.json`. Amounts go through NumberFormatter
  (`format_amounts.swift`), the way the app formats them.
- `scripts/store_screenshots/penpot/store_rows.js` runs inside the Penpot plugin. It builds a language's row and then
  applies fit rules that copy the app's runtime layout (truncation, wrapping, rows that grow). It also exports each
  board at `store width / board width` to a local bridge (`penpot/bridge.py`). `penpot/finalize_export.swift`
  crops Penpot's pixel padding, cuts each image to 1206×2622 and 1320×2868 without alpha, and checks the count.
  Skill: `ios-store-screenshots-penpot`.
- The simulator pipeline (0064, `fastlane store_screenshots`, skill `ios-store-screenshots-simulator`) stays. It
  shows what the current build really renders, for checking the app against the store set. Both pipelines write
  `fastlane/screenshots/<locale>/` and replace a locale's files rather than mixing them.
- `fastlane upload_screenshots` uploads that folder through deliver with screenshots only (no metadata, no build,
  never a submission), replacing each language's screenshots. deliver uploads in parallel and leaves each set in
  random order, so the lane then sorts every set by file name through the API (`01_…` first) and reads App Store
  Connect back to confirm 7 per size and language, in order. `dry_run:true` lists what App Store Connect holds.

**Why:** the user wanted screenshots that can show changes before the app has them: a larger Overview donut with
locale-aware short amounts and a "Total" caption (the app follows in KEEP-169), and a voice prompt that names a
category. Vector boards also stay sharp at both sizes, and a caption or data change doesn't need a capture run
per language. Rows are built from tracked texts by tracked code, so the earlier objection to Penpot (manual work per
screen, size and language; not repeatable) no longer holds.

**Rejected:**
- *Removing the simulator pipeline:* it is the only check that the store set still matches the app after UI
  changes.
- *Editing translated rows by hand:* the next rebuild would drop those edits. Fixes go into the fit rules or the
  texts.
- *`export_shape` from the Penpot MCP for the final images:* it has no scale option, so it can't produce exact store
  widths.
- *Penpot's own export dialog:* 280 manual exports, with nothing to crop and check them.

**Consequences:**
- A change to the template (the en-US row) needs every language rebuilt and reviewed. About a minute a language;
  the export takes about 45 minutes for all 280 images.
- The Penpot tab must stay in front during long runs: the browser suspends background tabs and the plugin stops.
- The boards can drift from the app. Compare them with the simulator set (or `screen_screenshots`) when the
  screens shown change.
