# 0082. UIKit system views behind CoreUI's `PlatformPresenters` (2026-12-22)

Status: Accepted (KEEP-138). Part of the Android plan (ADR 0080, milestone m-8).

**Update (2026-12-29, KEEP-142):** the document-picker methods and modifiers now build for Android. They take a
`DocumentType` (type identifier and file extension) instead of `UTType`s; AppleSystemUI makes the `UTType`. Exporting
got an `onFailed` callback: Android's picker only creates an empty document, and writing the file into it can fail.
Android's side is `AndroidPlatformPresenters` in `android/Sources/Keep`, over the Storage Access Framework's activity
results. Its document browser is the same picker with the "open this file?" question after it, and the share sheet
isn't there yet. The share sheet and the popover have default implementations in CoreUI, which Android uses.

**Update (2026-12-30, KEEP-146):** the share sheet is there too (`ACTION_SEND` with a `FileProvider` URI), and a new method
picks a file to import. `saveFileSheet` saves a CSV: the share sheet on iOS, the document picker on Android. The categories
list has its Android side, a SwiftUI `List` with `onMove` (ADR 0088).

**Decision:**
- **Shared screens present system UI through one seam.** CoreUI declares `PlatformPresenters` (share a file, export
  a file to a location, open a document, browse documents, an anchored popover) and the environment value
  `\.platformPresenters`. Screens use the view modifiers next to it: `.shareFileSheet`, `.exportFileSheet`,
  `.openDocumentSheet`, `.documentBrowserSheet`, and, inside CoreUI, `.anchoredPopover`. Each method returns a
  view that the modifier puts in the presenting view's background, and that view presents while its binding is on.
- **The iOS side is `Services/AppleSystemUI`.** It holds the UIKit wrappers (`UIActivityViewController`,
  `UIDocumentPickerViewController` for export and open, `UIDocumentBrowserViewController`, the popover with its
  outside-tap catcher). Integration registers `ApplePlatformPresenters` (`Container.platformPresenters`), and
  `KeepRootView` puts it into the environment. The module-graph lint lets only Integration import it
  (`platform-ui` kind). The Android side comes with the Android screens (KEEP-142, KEEP-146): the Storage
  Access Framework, `ACTION_SEND` with a FileProvider URI, and a sheet for the popover.
- **CoreUI still builds for Android** (ADR 0076). The fault log needs `os` and is left out there.
- **Without presenters nothing breaks.** The default value (previews, a root that forgot it) logs a fault and closes
  the file presentations at once, and shows SwiftUI's own popover. On Android the popover is a sheet at medium
  or large height, as `skip` had it before this change.
- **One share sheet.** The two wrappers became one: the self-presenting `UIActivityViewController`. The Export,
  Import and Import issues screens used to show it inside a SwiftUI sheet. They now get the native share sheet,
  like Shared access and Document recovery.
- **The document browser only opens.** Its one caller turned document creation off, so the creation path and its
  file-name alert were removed. The caller passes the texts of the "open this file?" question
  (`DocumentOpenConfirmation`), because AppleSystemUI has no strings of its own.
- **App lock's scene reader stays in AppLock**, an iOS service built on `UIWindow`. `.appLockScene` is applied by
  Integration's `KeepRootView` instead of AppUI's `AppRootView`, so no shared screen uses it.
- **The categories list is the one exception.** Its UIKit `UICollectionView` and section drag stay in the Categories
  package under `#if os(iOS)`, because SwiftUI can't reorder whole sections or confine a child drag on iOS 17/18.
  The Android list (a SwiftUI `List` with `onMove`) is KEEP-146.
- **Lint keeps it so.** The SwiftLint rule `uikit_representable_in_shared_ui` rejects `UIViewRepresentable` and
  `UIViewControllerRepresentable` in Core, Features and AppUI, except in the categories list's file.

**Why:** Skip's SwiftUI has no UIKit. SkipUI stubs `.fileImporter` and `.fileExporter`, and its `ShareLink` shares only
text and URLs, so every file flow needs an Android implementation anyway. On iOS the UIKit views do what the
SwiftUI ones can't: the iCloud Drive "Collaborate / Send Copy" control, export by moving the file, opening in
place, and a popover that takes over a tap outside it.

**Rejected alternatives:**
- *`#if canImport(UIKit)` around each wrapper where it is* (what `skip` did before this change): every shared screen
  would carry a platform branch, and the Android code would be spread across features.
- *SwiftUI's `fileImporter`, `fileExporter` and `ShareLink` on iOS:* stubbed or limited on Android, and on iOS they
  lose Collaborate, export by move and the outside-tap handling.
- *A Factory key in CoreUI:* CoreUI doesn't depend on Factory, and the environment reaches sheets and previews
  without a container.
- *The categories list in its own iOS-only target behind a protocol:* several Categories types would become
  `package`, for a seam with a single user. The user chose `#if os(iOS)`.
- *Keeping two share sheets* (one in a SwiftUI sheet, one self-presenting): two code paths for one system sheet.
  The user chose to merge them.

**Consequence:**
- A new system presentation is a `PlatformPresenters` method, a modifier in CoreUI and an implementation in
  AppleSystemUI. The lint rule and the module graph check stop a UIKit wrapper from reaching a shared package.
