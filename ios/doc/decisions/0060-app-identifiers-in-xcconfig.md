# 0060. App identifiers come from per-configuration xcconfig files (2026-12-07)

Status: Accepted (KEEP-106)

**Decision:**
- `ios/Config/Debug.xcconfig`, `Beta.xcconfig` and `Release.xcconfig` are the app target's base configurations.
  Each sets `PRODUCT_BUNDLE_IDENTIFIER` and `KEEP_TIP_PRODUCT_PREFIX` and includes `Shared.xcconfig`
  (`KEEP_ICLOUD_CONTAINER`, `KEEP_APP_STORE_ID`, `KEEP_DOCUMENT_TYPE`: the `.keep` file's type identifier). The project file sets none of them: a setting there would
  override the file's.
- The entitlements, now one `Keep.entitlements` for every configuration, use `$(KEEP_ICLOUD_CONTAINER)`.
- Info.plist passes the values to code (`KeepAppStoreID`, `KeepDocumentType`, `KeepICloudContainer`,
  `KeepTipProductPrefix`). The
  module that owns the concept reads its key: Assets (App Store links), StorageApi (container, file type), MonetizationApi
  (tips). CoreUI's UI-test reset reads the container key too, since it can't import StorageApi.
- A tip's product ID is the prefix, a dot and the tier (`1`, `10`, `50`). The `BETA_STORE` flag is gone.
- The log subsystem is the bundle identifier.
- Fastlane reads the bundle IDs from the xcconfig files (`app_identifiers.rb`) and other settings from
  `xcodebuild` (ADR 0058). Archiving fails when one of them is empty.
- The folder is outside the Xcode Cloud file filter (ADR 0054) and `test_selection.py`'s full-run paths, so a
  change to only these files starts no cloud run and selects no tests.

**Why:** The iCloud container was written in seven places, the tip IDs twice under a compile flag that only
Fastlane set, and the bundle IDs in the project and the Fastfile. A build setting reaches Info.plist,
entitlements and, through the bundle, code.

**Rejected:**
- *One Core "Constants" file for every ID:* every module would depend on it and rebuild on any change, and
  ownership would be unclear.
- *Remote config for product IDs:* it needs a server (product principles).
- *Keeping compile flags per value:* they duplicate lists and don't reach Info.plist or entitlements.
- *The xcconfig files inside `ios/Keep/`:* every change to them would start a full Xcode Cloud run, and the
  workflow's file filter lists folders to start on, so it can't leave them out.

**Consequences:**
- `NSUbiquitousContainers` in Info.plist still names the container: Xcode expands build settings in values, not
  in dictionary keys. `AppIdentifiersTests` fails when the two differ.
- A change to only `ios/Config/` isn't tested before merge. Run `test_all` for one, or rely on the nightly run.
- A value containing `//` (a URL) can't be written plainly in an xcconfig; the Apple Pay shortcut links stay in
  the project file.
- A new product tier is a case in `DonationProductId`; the prefix needs no change.
