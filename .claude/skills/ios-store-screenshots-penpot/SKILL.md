---
name: ios-store-screenshots-penpot
description: Make Keep's App Store screenshots from the vector mockups in Penpot - build one row of seven boards per store language from the en-US template, fit the translated texts the way the app lays them out, review the rows, and export the PNGs (6.3" and 6.9") into ios/fastlane/screenshots. Use when asked to update, rebuild, translate or export the store screenshots from Penpot, add a store language, or change a caption, fixture text or amount on the store boards. Uploads only with fastlane upload_screenshots, on the user's explicit go. For the simulator-capture pipeline use ios-store-screenshots-simulator.
---

# Store screenshots from Penpot

The final App Store screenshots (KEEP-037, ADR 0065) are exported from the Penpot page **"App Store Screenshots"**.
The **en-US row is the template**: boards "App Store / en-US / Light — 1 Shared Space" … "— 7 Overview", built by
hand from the app's Penpot mockups. Every other store language is a copy of that row with the texts swapped, one row
per language, with a header "<Language> · <tag>" above it. The other pipeline, real simulator captures composed
around the same layout, is the `ios-store-screenshots-simulator` skill.

Board order: 1 Shared Space (two phones), 2 Add Expense, 3 Voice Input, 4 Split, 5 Drafts (Apple Pay), 6 Budgets,
7 Overview. Each board holds the 402-pt mockup at 1:1 inside a scaled-up board (Penpot can't scale text):
×1.844 for #1, ×1.386 for #2–4, ×1.155 for #5–7. The export scale per board is `store width / board width`.

Files (`ios/scripts/store_screenshots/`):

| File | Role |
|---|---|
| `languages.json` | Store languages (order = row order), captions, fixture texts, currency and rate |
| `mockup_extras.json` | Extra per-language texts the boards need (favourite names, spoken amounts, "Total") |
| `mockup_texts.py` | Builds `{locale: {englishBoardText: text}}` from the xcstrings, `DefaultCategories.json` and the two files above; amounts through `format_amounts.swift` (NumberFormatter, like the app) |
| `penpot/bridge.py` | Local server for the Penpot tab: serves `texts.json` and `store_rows.js`, receives the exported PNGs |
| `penpot/store_rows.js` | Plugin helpers (`storage.store`): find rows, build a language, fit rules, background export |
| `penpot/finalize_export.swift` | Raw exports → store PNGs: crop Penpot's pixel padding, cut to 2622 / 2868, no alpha, count check |

## Prerequisites

- The Penpot file open in the browser with the Penpot MCP plugin connected; read `mcp__penpot__high_level_overview`
  first in a session. The tab must stay **visible**: a background tab gets suspended ("no heartbeat"), and then
  every call fails until the user clicks it. Ask the user to keep it in front during long runs.
- Work from `ios/`. Scratch output goes to `fastlane/test_output/store_screenshots/penpot/` (git-ignored).

## 1. Texts

```bash
python3 -I scripts/store_screenshots/mockup_texts.py fastlane/test_output/store_screenshots/penpot/texts.json
```

Keys are the English texts on the en-US boards, or `"<board>:<English>"` where the same English text needs a
board-specific translation (`"7:Total"`, `"2:Income"`…). Interface strings come from the app's xcstrings, so a
board says what the app says; only the fixture data and captions are written for the screenshots.

Start the bridge in the background (`run_in_background`, long timeout); stop it with TaskStop when done:

```bash
python3 -I scripts/store_screenshots/penpot/bridge.py fastlane/test_output/store_screenshots/penpot/texts.json fastlane/test_output/store_screenshots/penpot/raw
```

## 2. Load the helpers in Penpot

One `execute_code` call; repeat it after any reload of the Penpot tab (plugin storage is wiped then) or after
editing `store_rows.js`:

```js
const code = await (await fetch("http://127.0.0.1:8767/store_rows.js")).text();
new Function("storage", "penpot", "penpotUtils", code)(storage, penpot, penpotUtils);
await storage.store.discover();      // opens the page, finds every row by board name
await storage.store.loadTexts();     // texts.json from the bridge
return storage.store.checkTemplate(); // en-US board texts with no entry in texts.json: must be []
```

A non-empty `checkTemplate()` means a template text changed: add or rename its key in `mockup_texts.py`
(or `mockup_extras.json`), regenerate, reload.

## 3. Build rows

`execute_code` times out after 120 s and one language takes about a minute, so builds run in the background:

```js
return storage.store.startBuild(["de-DE", "fr-FR"]); // or startBuild() for every language except en-US
```

Poll with `return storage.store.state;` (wait inside the call, e.g. `await new Promise(r => setTimeout(r, 90000))`).
`state.log[tag]` lists what the fit rules changed; `MISSING: …` lists texts left in English; `state.errors` must be
empty. A rebuild removes the language's old row first.

Fit rules (each mirrors the app's layout; extend them in `store_rows.js`, not by hand on one board):
single-line texts widen keeping their alignment; tag chips refit; headlines shrink in 0.5-pt steps (min 28 pt, subline
13 pt); favourite titles truncate (`lineLimit(1)`), "Any amount" wraps and grows its row, icons stay square; the
"New favorite" label wraps centred; the Favorites nav title moves between the toolbar buttons or truncates; date
chips grow; the split nav title truncates; row titles and subtitles end before their amount (no trailing separator
before "…"); the Budgets footer detail wraps after "·" and the card grows; keypad amount and currency code are
centred as a pair. The keypad always shows "." (`AmountInputBuffer`), in every language.

## 4. Review

Look at every row you built before exporting. `export_shape` of a temporary group shows a row at a readable size;
two rows per image still work, larger groups time out in Penpot's exporter (then export single boards):

```js
return storage.store.groupRows(["de-DE", "fr-FR"]); // → export_shape the returned id, then:
storage.store.ungroupRows();
```

Check: text overlapping text or icons, text past a tile or capsule, English left over, headline size, the
donut centre amount, truncations that hide the meaning. Fix the rule or the text, rebuild, look again. Show the user
the rows before exporting when anything visible changed.

## 5. Export

Only after the user approved the rows. 20 languages × 7 boards × 2 sizes = 280 exports, about 10 s each (~45 min):

```js
return storage.store.startExport(); // or startExport(["ru"]) for some languages
```

Poll `storage.store.state` (or count files under `fastlane/test_output/store_screenshots/penpot/raw/` with a
background until-loop). Then:

```bash
xcrun swift scripts/store_screenshots/penpot/finalize_export.swift fastlane/test_output/store_screenshots/penpot/raw fastlane/screenshots [locale...]
```

It replaces each locale's PNGs in `fastlane/screenshots/<locale>/` (deliver's layout, git-ignored) with
`NN_<name>_1206x2622.png` and `NN_<name>_1320x2868.png`, and fails unless every locale has 14 exports that crop
cleanly. Look at a few finished files (one per size, one of the longest languages).

## 6. Upload (only on the user's explicit go)

`bundle exec fastlane upload_screenshots dry_run:true` checks the local set and lists what App Store Connect holds;
show it to the user when that isn't empty. Without `dry_run` the lane replaces each language's screenshots in the
Release app's editable version (no metadata, no build, never submits), sorts each set by file name (deliver uploads them in random
order), then reads them back and fails unless every language has 7 in each size, in order. About 30 minutes for all 280; run it in the background. `languages:<a,b>` for some. A dry run also
reports sets out of order. Connection timeouts to App Store Connect happen; the order fix is idempotent.

## Template changes

Change the **en-US row** only (layout, mockup, English data), then run `checkTemplate()`, regenerate the texts if
keys changed, and rebuild every language. Never edit a translated row by hand: the next rebuild drops it.
Adding a store language: add it to `languages.json` (+ `mockup_extras.json`, its name in `LANG_NAMES` in
`store_rows.js`), regenerate, rebuild; its row goes in the `languages.json` order, so later rows move down when
rebuilt.
