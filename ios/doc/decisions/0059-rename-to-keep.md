# 0059. The app is named Keep (2026-12-06)

Status: Accepted (KEEP-157)

**Decision:**
- The App Store name is "Keep: Family Budget" (TestFlight: "Keep: Beta"); the name under the icon and in the UI is "Keep".
- One constant holds the short name: `AppConstants.name` (Assets). Localized strings never contain it. They hold the
  token `{appName}`, and the `Strings` accessor resolves it with `resolvingAppName()`. Only the strings the system reads
  without running our code hold the literal name: `CFBundleDisplayName`, `NSFaceIDUsageDescription` and the App Intent
  text `walletPayment.intent.description`. `AppNameTests` keeps them equal to the constant, and
  `scripts/check_xcstrings_locales.py` fails on the name anywhere else.
- Identifiers: bundle ID `com.vpogorelskiy.keep` (`.beta`, `.dev`, `.tests`, `.uitests`), iCloud container
  `iCloud.com.vpogorelskiy.keep`, tips `com.vpogorelskiy.keep.tip.*` (Release) and `com.keep.beta.tip.*` (Beta),
  build settings `KEEP_*`, Info.plist keys `Keep*`, logger subsystem `com.keep.app` (since ADR 0060 the
  bundle ID), types `KeepDocument*`.
- The space file extension is `.keep`, its type identifier `com.vpogorelskiy.keep-document` (exported by the app,
  conforming to the data types it already conformed to). The extension needs no registration: the identifier lives in
  our reverse-DNS namespace and the system matches files by it. Android and Google Drive go by MIME type.
- The Xcode workspace, project, scheme and targets are `Keep*`; the source folders are `ios/Keep`, `ios/KeepTests`
  and `ios/KeepUITests`. The repository and its local folder keep the name `ExpenseTracker`.
- The data of the old Beta isn't moved. The renamed app is a separate, empty app with its own App Store Connect
  record, container and Firebase project.
- The UUID namespace of `OccurrenceID` is part of the file format and doesn't change.

**Why:** The app is released and open-sourced under the new name, and bundle IDs, the iCloud container, the document
type and product IDs can't change after the first release. A single name constant means the next rename (or a
white-label build) touches one value, not 45 strings in 20 languages.

**Rejected:**
- *`.db` as the extension:* usually an SQLite file, which this isn't, and other apps claim it.
- *Keeping the old bundle IDs, container and product IDs under the new display name:* they would stay in the open
  source code and the App Store forever, and the working name would stay visible in the repository.
- *`%@` as the placeholder:* most strings already take `%@` or `%1$@` arguments, so a name would renumber every
  specifier in 20 languages. A token outside the format syntax resolves first and leaves the specifiers alone.
- *Putting the name in every catalog as "Keep" literally:* a rename touches 45 strings in 20 languages again, and
  Finnish, Hungarian and the Scandinavian languages inflect or compound it.
- *Rewriting git history:* the public repository starts fresh, so nothing here is rewritten.

**Consequences:**
- A new string that names the app uses `{appName}` (`ios-add-localization` skill). Word it so it reads right with any
  name; Finnish forms like `{appName}in` assume a name that ends in a consonant.
- The Siri phrase `${applicationName} spending` is kept: with "Keep" it can also be read as an English sentence, but the
  other two expense phrases ("Add expense in …", "I spent in …") work either way. The Russian alternative spelling for
  Siri is "Кип"; check how Siri hears it on a device.
- Nightly TestFlight tags are `nightly/keep-<version>-<build>`: the first run needs `nightly_beta bootstrap:true`
  (ADR 0055).
- Backlog tasks are renamed `KEEP-<n>` to `KEEP-<n>` with unchanged numbers (ADR 0023).
