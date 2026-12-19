---
name: ios-store-screenshots-simulator
description: Make Keep's App Store screenshots from real app screens - capture AppStoreScreenshotTests per store language on the simulator with generated data, compose them into the store layout at 6.3" and 6.9" (fastlane store_screenshots), and check the output. Use when asked for store screenshots from the real app or simulator, to check the store set against the current UI after a UI change, to recompose after a caption change, or to work on AppStoreScreenshotTests, make_fixtures.py or compose.swift. Never uploads. For the Penpot-mockup pipeline use ios-store-screenshots-penpot.
---

# Store screenshots from the simulator

The second of Keep's two store-screenshot pipelines (ADR 0064, ADR 0065). This one draws the store layout around **real
screens** captured from the app, so it shows exactly what the current build renders. The other one,
`ios-store-screenshots-penpot`, exports vector mockups from Penpot. That is the set the user approved for the 1.0
listing (KEEP-037). Use this one to check the app against the store set, or when the user asks for captures.

## Run (from `ios/`)

| Task | Command |
|---|---|
| Every store language: capture, compose, check (~4 min a language, holds the xcodebuild lock) | `bundle exec fastlane store_screenshots` (run in the background, long timeout) |
| Some languages | `bundle exec fastlane store_screenshots languages:en-US,de-DE` |
| Recompose from the last captures (captions or layout changed; seconds, no lock) | `bundle exec fastlane store_screenshots capture:false` |
| Keep the simulator booted afterwards | add `keep_simulator:true` |

Output: `fastlane/screenshots/<locale>/<n>_<screen>_<W>x<H>.png` at 1320×2868 and 1206×2622, RGB without alpha.
The lane replaces each locale's PNGs there, **including a Penpot export**. Before running it, say so if that folder
holds the approved Penpot set. The user may want to keep it, or to copy it elsewhere first.
Captures: `fastlane/test_output/store_screenshots/captures/<locale>/AppStore/`.

## How it works

1. `scripts/store_screenshots/make_fixtures.py` writes one fixture per language from `appstore.fixture.json`
   (DevTools) and `languages.json`: translated names and notes, the language's currency at `rate`/`step`, category
   names from `DefaultCategories.json`. Nothing generated is committed.
2. `KeepUITests/Screenshots/AppStoreScreenshotTests` (`test_addExpense`, `test_transactions`, `test_voice`,
   `test_split`, `test_drafts`, `test_budget`, `test_overview`) runs once per language on the worktree's iPhone 17
   (6.3"), light, plus a dark `test_transactions` for the two-phone screenshot. Values come in through
   `STORE_SCREENSHOT_VALUES`, and the fixture loads from an absolute path (`FixtureLoader`, UI-test launches only).
3. `scripts/store_screenshots/compose.swift` draws the board layout (headline, small line, our own phone frame) around
   the captures at both sizes, with captions from `languages.json`. A headline that is too wide is set smaller, down
   to 28 pt (printed); below that it fails.
4. The lane checks 14 images per language, store sizes, and no alpha.

## Differences from the Penpot set

The composer's layout is the first approved design. It doesn't have what the user later asked for on the Penpot
boards only:
- Order: Add Expense is first, with the small line "Private. No account, no ads."
- The voice transcript is the fixture's `transcript` ("Coffee and a croissant…").
- Overview is the app's real screen: until KEEP-169 ships, that means the old donut size, a "Spent" caption, and
  short amounts as the app formats them.

Mention these when comparing the two sets. Bring the composer in line only if the user asks: its layout constants
mirror the Penpot boards and must be changed by hand (`compose.swift`, `// MARK: - Layout`).

## Gotchas

- Fixture dates are relative (`daysAgo`), so the month's totals depend on the capture day. A run spread over two days
  gives languages slightly different totals. Each language still agrees with itself.
- Captures need the `appstore` fixtures to stay equal. A DevTools test checks `appstore` against `appstore-drafts`.
- A failing capture test: read `app-logs/` and `app-console.log` next to the results (`ios-ui-tests` skill).
- Upload is separate and only on the user's explicit go.
