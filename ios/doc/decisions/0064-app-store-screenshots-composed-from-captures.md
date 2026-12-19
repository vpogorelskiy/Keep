# 0064. App Store screenshots are composed from simulator captures (2026-12-10)

Status: Accepted (KEEP-037), amended by 0065: the listing's screenshots are exported from Penpot; this pipeline stays
for checking them against the app.

**Decision:**
- Penpot holds the design: the page "App Store Screenshots", seven boards of 402×874 pt (headline, small line,
  our own drawn phone frame, a screen). The images themselves are produced by `fastlane store_screenshots`.
- Screen contents are real app screens: `AppStoreScreenshotTests` runs once per store language on the
  worktree's iPhone 17 simulator (6.3"), with data generated for that language by
  `scripts/store_screenshots/make_fixtures.py`: translated texts, the language's currency at a rough rate,
  category names from `DefaultCategories.json`. The app loads such a fixture from an absolute path
  (`FixtureLoader`, UI-test launches only), so nothing generated is committed.
- `scripts/store_screenshots/compose.swift` redraws the board layout around the captures at 6.9" (1320×2868)
  and 6.3" (1206×2622), from one capture per screen: the screen inside the frame is smaller than the capture.
  Captions per language live in `scripts/store_screenshots/languages.json`. A headline that is too wide is set
  smaller, down to 28 pt, and the composer prints it; below that the lane fails.
- The lane checks the output (14 images per language, store sizes, no alpha) and uploads nothing. Upload is a
  separate, explicit step (deliver with screenshots only).

**Why:** 20 languages × 7 screens × 2 sizes is 280 images: they have to be reproducible after any UI change,
and real screens can't drift from the app the way mock-ups do.

**Rejected:**
- *Exporting every image from Penpot:* a manual import of captures per screen, size and language; not repeatable.
- *`fastlane frameit`:* needs ImageMagick and lays out text poorly; it also uses Apple's device frames, which may
  not be cropped (the cut-off phones of boards 5–7).
- *Capturing on a 6.9" simulator too:* doubles the capture time for no visible gain.
- *Committing a fixture per language:* 40 near-copies of the same data; the generator is the single source.
- *Fastlane snapshot (`Snapfile`, `SnapshotHelper.swift`):* never used by a test; removed.

**Consequences:**
- A caption change is an edit of `languages.json`, then `store_screenshots capture:false` (recomposes in
  seconds). A UI change needs a full run, about 4 minutes a language.
- Fixture dates are relative to the capture day (`daysAgo`): the month's figures depend on the day the set is
  made, and early in a month the screens look sparse.
- A change to the board layout in Penpot has to be repeated in `compose.swift`'s layout constants.
