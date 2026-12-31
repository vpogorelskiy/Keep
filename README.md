# Keep: Family Budget

Keep is a family budget and expense tracker that leaves your data with you. There is no account, no ads
and no subscription, and every feature is free.

Your records live on your iPhone or in your own cloud storage, never on a Keep server, because there is
none. A family shares one budget through their own iCloud Drive: everyone edits from their own phone,
even offline, and the changes are merged.

> **Status:** the iOS app is being prepared for its first App Store release. An Android app is planned
> and will read and write the same data file.

<!-- TODO: App Store link and website, once the app is released (KEEP-161). -->

## What it does

- **Fast entry:** voice entry (hold + and say what you spent), Siri and Shortcuts, favorites, Apple Pay
  purchases arriving as drafts to confirm, and one receipt split across several categories.
- **Budget:** expected income and spending by category, what's left per day, and what you've saved.
- **Recurring entries:** rent, bills and salary added automatically or saved as drafts to confirm.
- **Overview:** spending and income by category, trends against the previous period, account balances
  and net worth.
- **Real-life details:** several accounts in different currencies, transfers, tags, CSV import and export,
  and an app lock with your face, your fingerprint or the device's passcode.

## Principles

Every product and design decision is weighed against these:

- **Privacy first: you own the data.** A budget is one file on your device or in your own cloud
  storage. There is no Keep server or database, and no account is needed. Usage statistics and crash
  reports are off until you agree.
- **Free, and your data outlives the app.** Nothing is behind a paywall; a tip unlocks nothing. The
  file format is open and documented in [`docs/contracts/`](docs/contracts/), so your records stay
  readable without Keep.
- **Cross-platform by design.** iOS and Android read and write the same file. Sharing never depends on
  one vendor's service: a family of Android users won't need Apple's services, and the other way round.

## Repository layout

| Path | Contents |
|---|---|
| [`ios/`](ios/) | The iOS app: SwiftUI, local Swift packages, SQLite (GRDB) and Automerge storage. Start with [`ios/doc/ARCHITECTURE.md`](ios/doc/ARCHITECTURE.md) |
| [`docs/contracts/`](docs/contracts/) | The data file format and the analytics events every platform must match |
| [`docs/legal/`](docs/legal/) | The privacy policy, one file per language |
| [`docs/product/`](docs/product/) | The original product requirements |
| [`design/`](design/) | Design tokens, icon sources and Penpot conventions |
| [`backlog/`](backlog/) | Tasks and milestones, managed with [Backlog.md](https://github.com/MrLesk/Backlog.md) |
| [`scripts/`](scripts/) | Repo tooling: translations, currency data, icons |
| `AGENTS.md`, `.claude/` | Instructions, rules and skills for AI coding agents |

Architecture decisions, including the alternatives that were rejected, are recorded in
[`ios/doc/decisions/`](ios/doc/decisions/).

## Building the iOS app

**You need:**

- macOS with Xcode 27.2 or later (the project uses Xcode's JSON project format)
- An iOS 17 or later simulator
- Ruby with Bundler, to run [fastlane](https://fastlane.tools)

**Build and test:** run every command from `ios/`, through fastlane.

```sh
cd ios
bundle install

bundle exec fastlane build                          # build the app
bundle exec fastlane test_all                       # all unit tests: the app and every package
bundle exec fastlane test_package package:Budgets   # one package's unit tests
bundle exec fastlane ui_test_suite suite:<Suite>    # one UI test suite
bundle exec fastlane lint                           # SwiftLint, layout rules and the module graph
```

To work in Xcode, open `ios/Keep.xcworkspace`, not the project: the workspace also holds every
package's tests. [`ios/AGENTS.md`](ios/AGENTS.md) lists every lane and the code rules.

**Private files:**

A fresh clone builds and runs in Debug on the simulator without any of these. The rest needs:

- **Firebase config** (Analytics and Crashlytics): `GoogleService-Info.plist` per configuration in
  `~/.config/keep/firebase/<Debug|Beta|Release>/`, or a git-ignored copy in `ios/Keep/Firebase/<Configuration>/`.
  Beta and Release builds fail without it. Debug builds with a warning, and choosing Share in the app then
  sends nothing ([ADR 0070](ios/doc/decisions/0070-firebase-config-outside-the-repo.md)).
- **Category and account icons:** the icon files are third-party artwork and are not in this repo (see
  License below). The app looks for them in `~/.config/keep/icons/`:
  - `ColorfulIcons.xcassets/Colorful/<id>.imageset/` — one imageset per icon id, with a `Contents.json`
    and the PNG files (or an SVG), the same structure as the tracked card icons in
    `shared/Core/Icons/.../ColorfulIcons.xcassets/Colorful/card-teal.imageset/`;
  - `manifest.json` — `{"format": 1, "icons": [{"id": "...", "name": "...", "categories": ["<section>"],
    "keywords": ["...", ...]}]}` with one entry per imageset. The build's merge step
    (`scripts/merge_icons.py`) checks each id against the repo catalogue
    ([`scripts/icon_catalogue_source.json`](scripts/icon_catalogue_source.json): 483 external ids in
    12 sections; `icons8Name`/`icons8Id` there name the original third-party icon each id came from),
    and the category must match the id's section in that file. Names and keywords in the manifest are
    validated for presence; the app's own localized names/keywords stay in the repo.
  - Where to get files that carry a licence for this use is up to you; the app credits Icons8 on its
    About screen. The icons the defaults need include the 58 default-category icons in
    `shared/Services/SQLiteStore/.../DefaultCategories.json`, `folder` (new category and the
    "other" account type), and the account-type icons `banknotes`, `bank`, `money-box`, `wallet`,
    `card-teal` (tracked), `loan`, `growing-money`. Without `~/.config/keep/icons/` the build warns
    and uses only the six tracked card icons, with a placeholder elsewhere. Store archives
    (`fastlane archive`, `beta`, `release`) fail instead unless the folder supplies every catalogue icon.
- **Device builds and uploads:** the signing team, provisioning profiles and app identifiers in the project and
  `ios/Config/*.xcconfig` are the maintainer's. Use your own team, bundle IDs and profiles for a device build.
- **App Store Connect** (`fastlane beta`, `release`, `cloud_tests`, metadata lanes): an API key in the
  `APP_STORE_CONNECT_API_KEY_*` environment variables; `ios/.env.example` lists them.

## Contributing

Pull requests are not accepted yet. Bug reports and ideas are welcome as
[GitHub issues](https://github.com/vpogorelskiy/Keep/issues).

## License

Keep is **source-available**, not open source: you may read, build, change and share the code for
any noncommercial purpose under the [PolyForm Noncommercial License 1.0.0](LICENSE.md). That covers
learning, testing, personal use and hobby projects. Commercial use (selling the app, putting it behind
a paywall, adding ads, using it in paid work) needs a separate written license: write to
support.keepapp@gmail.com.

The license does **not** cover:

- **The name "Keep: Family Budget", the app icon and the logo** (`ios/Keep/AppIcon.icon` and the artwork in
  `design/app-icon/`). A version you publish must use your own name and icon.
- **The category and account icons, except the six card icons.** The card icons (`scripts/icon_manual/`
  and the `card-*` imagesets) are Keep's own drawings and are covered by the license. The other
  catalogue icons are [Icons8](https://icons8.com) files: Icons8's terms allow
  using them inside the built app with attribution (the app credits Icons8 on its About screen), but
  not redistributing the files themselves, so they are not in this repo — builds merge them in from
  `~/.config/keep/icons/` (see Private files above) under your own licence for them.
- **The privacy policy texts** in `docs/legal/`.
- **Third-party libraries and assets**, which keep their own licenses: the libraries the app uses are listed
  with their licenses in the app (About › Open-source libraries), and the Phosphor glyphs in
  `design/icons/phosphor/` are MIT ([license](design/icons/phosphor/LICENSE)), as is the sample Android
  output derived from them in `design/icons/generated/`. Keep's own glyph in `design/icons/custom/`
  is covered by the license.

The data format documentation in [`docs/contracts/`](docs/contracts/) is published under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) ([license text](docs/contracts/LICENSE)),
so anyone may build tools that read and write Keep's files.

## Privacy

Your financial data stays on your device or in your own iCloud, and the developer can't see it. The app
has no ads and doesn't track you; usage statistics and crash reports are off until you agree. The
[privacy policy](docs/legal/privacy-policy.en.md) is available in every language the app supports.

## Contact

support.keepapp@gmail.com
