# 0030. Icon search and suggestions run on device over the keyword metadata; the picker is its own feature package (2026-11-07, Calm Native B10b)

Status: Accepted

**Decision:**
- Search and suggestions are plain Swift in `Core/Icons` (`IconSearch`, `IconSuggester`), over the
  per-locale names and keywords of ADR 0022. No network, no model download.
- Text is lowercased and stripped of diacritics, as in `scripts/validate_icon_metadata.py`. Words are runs
  of letters and digits, so unlike the validator, which keeps hyphenated and apostrophe words whole, a
  hyphen or apostrophe splits a word here.
- Search tiers, strongest first: the whole query is the icon's name (or a multi-word keyword); a keyword
  word; a name word; a word prefix (queries of 3+ letters); one typo (words of 5+ letters). Every query
  word must match. Matches in the app language come before English-only matches; ties go to icons whose
  name holds the query, then the earlier keyword (keywords are curated most relevant first), then catalogue
  order. The exact-name tier exists because the validator forbids a keyword equal to the icon's own name.
- Suggestions score the whole name and each word with the same tiers (English counts half), using base
  forms from `NLTagger` where the language has lemmas. Filler words come from
  `Resources/IconStopWords.json`, shared with the validator. Boosts: the parent category's section,
  Finance for income, icons of sibling categories. Brand logos match only by their own name. Nothing found: no
  suggestions, and the picker hides Suggested.
- While the name is empty, suggestions use the parent category's name (categories) or the account type's
  name (accounts), with the same matching.
- Each form sets the section order (`IconPickerSectionOrder`): categories lead with everyday spending and
  end with Finance and Brands; accounts move those two to the front. `IconCatalog` keeps the generated order.
- Recently used icons are device-local (`UserDefaultsKey.recentIcons`, newest first, 12 at most); the
  `folder` placeholder and ids outside the catalogue are ignored. Same model as recent tags. They are
  recorded when a category or account is saved.
- Forms open the picker as a sheet, not a push: it has its own ✕ and ✓, so a tap can't apply a choice by
  going back. `IconPickerFormRoutingModifier` (AppUI) intercepts the form's `selectIcon` action; other
  form actions still push.
- The picker UI (`IconPickerSheet`, `IconPickerViewModel`, `IconTile`, `Strings.IconPicker`) is the feature
  package `Features/IconPicker`, with `IconPickerRequest` and `IconPickerViewsFactory` in `IconPickerApi`.
  `Core/Icons` keeps the catalogue, `CatalogOrSystemIcon`, search, suggestions and recently used icons.

**Why:** The old picker matched English id substrings ("car" found a scarf and 18 bank cards before any
car) and ignored the 20 app languages. A budget app needs a fitting icon in seconds, offline, in the
user's language. Tuned against the real metadata, the default icon of ~98% of the default category and
account names (18 languages) is among the first three suggestions; a unit test keeps that above 93%.

**Rejected alternatives:**
- Substring search on ids or names: no ranking, no localization; the problem being fixed.
- `NLEmbedding` word vectors as the main matcher: available for few of the app's languages and unclear
  for short category names. Kept as an optional synonym layer for later (draft follow-up).
- The on-device Foundation Models picker: only on recent devices, slower, and hard to test
  deterministically. Possible later, on top of this.
- Syncing recently used icons through the shared document: it's a per-person habit, not shared budget
  data, and it would add a field to the sync contract.
- Keeping the picker view in `Icons`: it needs CoreUI's tokens and components, and CoreUI depends on `Icons`
  for `CatalogOrSystemIcon`, so that's a dependency cycle.
- Making all of `Icons` a Service or Feature: the same cycle, since CoreUI still needs the icon view. Features
  also couldn't import it, and four of them use `CatalogIconID` or the view.
- The picker in CoreUI: CoreUI is the design system, and it made `CategoriesApi` depend on CoreUI only for
  the request type.
- A `Core/IconPicker` package: it works, but a screen that AppUI presents is what the views factory and
  Feature packages are for.

**Consequence:** Better results come from better keywords: edit `IconMetadata-<locale>.json`, add a golden
query (`Tests/IconsTests/Fixtures/IconGoldenQueries.json`) and run `fastlane validate_icons` and the
`Icons` tests. Forms open the picker with an `IconPickerRequest` (current icon, name, subtitle,
suggestion context) and record the saved icon with `RecordIconUsageUseCase`.
