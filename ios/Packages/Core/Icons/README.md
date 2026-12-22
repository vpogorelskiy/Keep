# Icons

The colorful icon catalogue for user data: the icons of categories, accounts, transactions and favorites.
It holds the images, the section layout, each icon's localized name and search keywords, the view that
renders an icon by id, ranked search, suggestions for a name, and the recently used icons. The picker sheet
that shows them is the `IconPicker` feature package (ADR 0030).

App chrome (tab bar, toolbars, settings, about, menus, empty states) does **not** use this package. It
uses Phosphor glyphs from `Icons.*` in Assets, rendered with `Image(icon:)`. Decisions: ADR 0022
(`ios/doc/decisions/0022-icon-catalogue-bare-ids-keyword-metadata.md`) and ADR 0051.

## Targets

| Target | Purpose |
|--------|---------|
| `Icons` | Catalogue data, metadata loader, rendering view, search, suggestions, recently used icons |
| `IconsTests` | Catalogue, asset, metadata, search, suggestion and recently-used tests (`Fixtures/` is excluded from the target) |

## Dependencies

```
Icons: Assets (base `Strings` enum), CoreUtilities (UserDefaults storage), Factory (`Container+Icons`)
Used by: CoreUI (icon view), IconPicker, IconPickerApi, Accounts, Categories, Transactions, Favorites, AppUI
```

## What the package contains

### Public API

| Type | Role |
|------|------|
| `IconCatalog` | `shared` catalogue: ordered `sections`, `contains(_:)`, `isBrand(_:)`, `metadata(for:language:)`, `imageName(for:)` |
| `IconSection` | The 12 sections in catalogue order, with localized `title` (the picker orders them per form) |
| `IconMetadata` | An icon's localized `name` (VoiceOver label) and search `keywords` |
| `CatalogIconID` | Catalogue ids used as defaults: new category, placeholder. Account type icons live in `AccountType.iconId` (AccountsApi) |
| `CatalogOrSystemIcon` | Renders an id: catalogue image → SF Symbol → Assets custom symbol → `folder` placeholder |
| `IconSearch` | `results(for:language:)`: ranked search over names and keywords, app language then English |
| `IconSuggester` / `IconSuggestionContext` | `suggestions(for:context:language:)`: icons for a category or account name, with parent, income, sibling and recently used context |
| `GetRecentIconsUseCase` / `RecordIconUsageUseCase` | Recently used icons, device-local (`UserDefaultsKey.recentIcons`, 12 at most); registered in `Container+Icons` |
| `IconCatalog.appLanguage` | The app's UI language, the default for metadata, search and suggestions |
| `Strings.IconCatalog.Section` | Section titles, 21 locales in `Resources/Localizable.xcstrings` |

### Resources

| File | Contents | Produced by |
|------|----------|-------------|
| `ColorfulIcons.xcassets/Colorful/<id>.imageset` | Tracked in git: only the 6 own card icons (`card-<colour>`, one SVG each). The other 483 catalogue icons (third-party PNGs, @2x 96 px + @3x 144 px) are merged into this catalog, git-ignored, at build time. `Colorful` is a namespace folder | Tracked cards by hand (see Adding an icon); the rest by `scripts/merge_icons.py` (fastlane lanes / scheme pre-action) |
| `IconCatalog.json` | Sections and their icon ids, in catalogue order | Regenerated from `icon_catalogue_source.json` by `scripts/merge_icons.py` |
| `IconMetadata/IconMetadata-<locale>.json` | Name + 4–15 keywords per icon. 18 full files; `en-GB` and `pt-BR` list only overrides | Authored; checked by `scripts/validate_icon_metadata.py` |
| `IconStopWords.json` | Filler words per base language ("and", "other"), dropped from names before suggestions | Authored; also read by the validator |

## Catalogue overview

```
scripts/icon_catalogue_source.json            (sections, ids, external source per icon)
    └── merge_icons.py (fastlane lanes; Keep scheme pre-action for IDE builds)
            merges ~/.config/keep/icons/ColorfulIcons.xcassets + manifest.json into the
            git-ignored package catalog, and rewrites IconCatalog.json; warns and builds
            cards-only when the folder is absent (root README, Private files)

IconMetadata-<locale>.json                    (names + keywords, one file per locale)
    └── validate_icon_metadata.py             (format, default-category coverage, golden queries)
            = fastlane validate_icons         (also run by test_all and test_package Icons/SQLiteStore)

Runtime
    stored icon id ("salad") → CatalogOrSystemIcon
        ├── UIImage(named: "Colorful/salad")  catalogue image
        ├── UIImage(systemName:)              SF Symbol, for ids that aren't in the catalogue
        ├── Image(customSymbol:)              Assets custom symbol (a Phosphor glyph id, "custom.arrow.split" on split rows)
        └── CatalogIconID.category            "folder" placeholder for unknown ids
    IconCatalog.metadata(for: id, language: "pt-BR")
        └── IconMetadata-pt-BR → IconMetadata-pt → IconMetadata-en   (loaded lazily, cached per locale)
    IconSearch.results(for: "car", language:)       ranked ids (tiers below), index cached per language
    IconSuggester.suggestions(for: "Groceries", …)  same tiers + lemmas from its `WordLemmatizing`, stop words, context boosts
```

### Search and suggestions (ADR 0030)

Text is lowercased and stripped of diacritics. Tiers, strongest first: whole query = icon name (or a
multi-word keyword) → keyword word → name word → word prefix (3+ letters) → one typo (5+ letters). Search
needs every query word to match and lists app-language matches before English-only ones; ties go to icons
whose name holds the query, then the earlier keyword, then catalogue order. Suggestions add points per
word (English at half), boost the parent's section, Finance for income and sibling icons, match brands
only by their own name, and return nothing when nothing matches.

Results come from the keywords: to fix a ranking, edit the metadata and add a golden query to
`Tests/IconsTests/Fixtures/IconGoldenQueries.json` (checked by the validator and `IconSearchTests`).

**Source of truth:** `scripts/icon_catalogue_source.json` for the catalogue, the `IconMetadata` files for
names and keywords. Icon ids are stored bare (`"salad"`) in `SpendingCategory.icon` and `Account.icon`,
and sync to other devices.

## Adding an icon

1. Add it to `scripts/icon_catalogue_source.json` in the right section, with its external `icons8Name` or
   `icons8Id` (the original third-party icon it came from) — the image file itself stays outside the
   repo: put the imageset in `~/.config/keep/icons/ColorfulIcons.xcassets/Colorful/<id>.imageset/` and an
   entry in `~/.config/keep/icons/manifest.json` (`id`, `name`, `categories: [<section>]`, `keywords`;
   format in the root README). Or `"manual": true` for Keep's own drawing: put `<id>.svg` (or
   `<id>@2x.png` / `<id>@3x.png`) in `scripts/icon_manual/` and copy it into the tracked imageset.
2. `python3 -I scripts/merge_icons.py` (the fastlane lanes run it too): validates the external
   manifest against the catalogue and regenerates `IconCatalog.json`.
3. Add a name and keywords to **every** `IconMetadata-<locale>.json` base file (en-GB / pt-BR only if their
   words differ), following the rules in `validate_icon_metadata.py`.
4. `bundle exec fastlane validate_icons`, then `bundle exec fastlane test_package package:Icons`.

New default categories or accounts take their icon from the catalogue; the validator checks that every
default's localized name appears in its icon's keywords.

## Known constraints / gotchas

- **Two icon systems:** many SF Symbol names (`folder`, `wallet`, `car`, `house`, `gift`) are also catalogue
  ids, and `CatalogOrSystemIcon` prefers the catalogue. Pass it only catalogue ids or `CatalogIconID`;
  chrome uses `Image(systemName:)` with `Icons.*`. The one deliberate symbol in a user-data row is the
  split transaction (`Icons.Transactions.split`, tinted `Text.primary`), not a stored id.
- **`folder` is the placeholder**, so no default uses it: the "Other" category uses `categorize`.
- **Flattened resources:** SPM `.process("Resources")` flattens folders, so metadata files need unique
  names (`IconMetadata-de.json`, not `de.json`). The loader also tries the `IconMetadata` subdirectory.
- **Removing or renaming an icon** breaks stored ids: they render the placeholder. Before the first
  release that is accepted (reset dev data); after it, add an old → new id map. Brands (`isBrand`) are the
  likeliest removals.
- **Silent load failures:** an undecodable `IconCatalog.json` yields an empty catalogue, and a broken
  metadata file falls back to English, both without logging. The tests (tracked card icons have assets;
  every icon has metadata in all 21 locales) and `validate_icons` catch this before shipping. External
  catalogue images exist only when the merge ran with `~/.config/keep/icons/` present — a cards-only
  build renders the `folder` placeholder for the rest, by design (KEEP-160). Store archives run
  `merge_icons.py --require-all`, which fails instead of warning.
- **Card colours** (`card-black/-green/-purple/-red/-teal/-yellow`) are not icons8 icons but Keep's own
  drawings (a card with real card proportions; its chip and number line enlarged to read at row size). icons8's free licence forbids
  modified icons, so never recolour or edit an icons8 image. `scripts/make_card_icons.py` (no dependencies)
  writes their SVGs into `scripts/icon_manual/`; each imageset holds one SVG with
  `preserves-vector-representation`, the only vector images in the catalogue, and the only imagesets
  tracked in git. After changing the script, re-run it and copy the SVGs into the imagesets.
  `card-teal` (the brand accent) is the credit card default.
- **Keyword order matters:** suggestions break ties by the position of the matching keyword, so put the
  most typical words first.
- **`NLWordLemmatizer` in unit tests** (Integration) logs `UAFAssetProvider` sandbox warnings (linguistic assets
  can't download there). Harmless: lemmas are optional and matching works on the plain words.
- **Licence:** the external catalogue files are not in git (their licence allows use inside the built
  app with attribution, not redistributing stand-alone files — KEEP-160 task notes, AC #3). icons8
  attribution belongs on the About screen (task KEEP-019, B15 About screen).
