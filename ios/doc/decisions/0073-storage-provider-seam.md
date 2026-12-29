# 0073. Storage-provider seam: the document core stays in AutomergeStore, Apple file access moves to AppleFileStorage (2026-12-14)

Status: Accepted (KEEP-127). Extends 0013 (single-file Automerge sync).

**Decision:**
- The space file is reached through two protocols in `AutomergeStoreApi`, so another provider (Google Drive,
  KEEP-130/KEEP-154; Android's SAF) can stand in for iCloud Drive without touching the store:
  - **`SpaceFileProvider`**: where the space file lives. The current file (the linked one, or the local file
    created with initial contents), opening an existing file, creating or linking a shared file, unlinking,
    replacing and restoring the local file (with a backup), temporary copies, and mapping its errors to
    `DocumentOpenError`.
  - **`SpaceFile`**: one opened file. `open()` (bytes go to the delegate, returns a `SpaceFileVersion`),
    `write(expecting:)` (`.written(version)` or `.versionMismatch(contents:version:)`), `setNeedsWrite()`,
    conflict copies as bytes (`conflictCopies()`, `discardConflictCopies(_:)`), `recheck(knownVersion:)`
    (`.unchanged`, `.changed(contents:version:)`, `.lost(reason)`), `close()` and `closeDiscardingChanges()`.
  - **`SpaceFileDelegate`** (the store's `DocumentSession`): the file hands over the bytes it opened with and the
    remote bytes it receives, reports conflict copies, and asks for the bytes to write and whether to compact
    before the app suspends. The calls are synchronous, so iCloud's merge still happens inside
    `UIDocument.load(fromContents:)`.
- **Providers move bytes only.** Parsing, merging (remote contents, conflict copies), incremental saving and
  compaction stay in AutomergeStore (`SpaceDocument`, `DocumentSession`, `DocumentLifecycle`). A provider never
  imports Automerge.
- **Both write models are part of the contract** (doc comment on `SpaceFile`):
  - *Conditional write* (a Drive ETag, SAF): `expecting` is the version last read or written. A mismatch returns
    the remote bytes; the store merges them, publishes the change on `externalChangesPublisher` and writes again,
    at most 3 times, then fails with `saveFailed` (tracked `layer: automerge, operation: save`).
  - *Coordinated write* (iCloud): `expecting` is ignored and a write always succeeds; concurrent offline saves
    come back as conflict copies (`NSFileVersion`), which the store merges and the file then discards.
- **Packages:**
  - `AutomergeStore` keeps the document core (`Sources/AutomergeStore/Document/`: schema, reader, diff writer,
    tombstones, value decoding, change extraction, incremental encoder, `SpaceDocument`), the store, the lifecycle,
    reflected heads and snapshots. It imports no UIKit, `os` or SwiftUI and uses no Apple file API (`UIDocument`,
    `NSFileVersion`, `NSFileCoordinator`, bookmarks, security scope, ubiquity).
  - New `Services/AppleFileStorage` holds the Apple provider: `AppleSpaceFileProvider`, `UIDocumentSpaceFile`
    and `KeepDocument` (`UIDocument`), `FileVersionConflictProvider`, `BookmarkStore`, `DocumentFileAccessor`,
    `DocumentFileManager`, and `SpaceFileInspector` (an incoming file's iCloud facts; the format check is
    passed in from `AutomergeStoreImpl.spaceFileContent(of:)`). It depends on `AutomergeStoreApi`,
    `StorageApi` and Core, never on Automerge or AutomergeStore.
  - Integration builds `AutomergeStoreImpl(analytics:fileProvider:)` with the singleton `AppleSpaceFileProvider`.
  - `fastlane lint` (`scripts/check_module_graph.py`) enforces the import and API bans of both packages.
- **Tests:** AutomergeStoreTests use in-memory or plain-`Data` fakes (`PlainFileSpaceFileProvider`,
  `ConditionalSpaceFile`) and add `SpaceDocumentTests`, `ConditionalWriteTests` and `SyncDocumentContractTests`
  (the contract layout built with raw Automerge calls, ready to port to Kotlin). AppleFileStorageTests cover the
  provider with opaque bytes. The store over real Apple files (`AppleFileStoreTests`, `DocumentOpenFailureTests`,
  `DocumentRebuildTests`, `ConflictCopyTests`) moved to IntegrationTests, which links both.
- Locations stay `URL`; a provider-neutral location type is KEEP-154. Combine in `StorageApi` is KEEP-133.

**Why:** Provider-agnostic sync is a product principle: iCloud Drive is one provider among others, and the Android
app must reach the same file through Google Drive. The Automerge document and its merge rules are the part every
provider shares; the iCloud part (UIDocument, file coordination, NSFileVersion, bookmarks) is what changes. With
the merge in the store, a conditional-write provider needs only an ETag and bytes.

**Rejected alternatives:**
- (a) Keep one package and fence the Apple code with `#if canImport(UIKit)`: nothing stops the store from using
  it, and a second provider would sit in the same package.
- (b) One protocol per operation (open, save, conflicts, sharing): the store needs them together, and each
  provider would implement and register many small types.
- (c) Extract the core into a new `SyncDocument` package and leave the iCloud code in AutomergeStore (the first
  plan of KEEP-127): AutomergeStore would then be the iCloud package, and its name would say the opposite. The
  core stays where the name fits; the file layer moves out. A later extraction (DRAFT-028) is cheap because the
  core already sits in `Document/`.
- (d) Let the provider merge (pass it a merge closure or the Automerge document): every provider would repeat the
  retry loop and link Automerge, and the iCloud and Drive merges could drift apart.
- Build the seam inside AutomergeStore first and move it in a second step (the plan's P1/P2): the intermediate
  public API would be thrown away; the move and the seam landed together.

**Consequence:**
- A new provider implements `SpaceFileProvider` and `SpaceFile` in its own package and is registered in
  Integration. The document core, the merge-and-retry loop and the repositories don't change. The seam, the
  store's calls into it, Integration and SharedAccess still need the changes under "Known gaps".
- Behavior on iCloud is unchanged: the same open, failure, conflict-copy and move-to-local paths, now behind the
  protocols. The version-mismatch path is unreachable on iCloud.
- `SpaceFileInspector` and `SpaceFileContent` keep their StorageApi keys; Integration now registers the inspector.

**Update (2026-12-29, KEEP-142, ADR 0085):** Android's document provider is the first conditional-write provider. It keeps a
copy of its writes, so `SpaceFile` got `keepChanges()` and `hasUnwrittenChanges`, which close the "Offline writes" gap below
for a provider that implements them; the store then writes in the background (`BackgroundWrites`).

**Known gaps for a second provider (KEEP-154):**
- **Local file:** a `SpaceFileProvider` covers both the device's local file and the linked shared file, and the
  store gets one provider for its lifetime. A Drive provider has to delegate the local file to
  `AppleSpaceFileProvider`; offering iCloud and Drive side by side needs a provider that picks one by the link.
- **Concrete type in Integration:** the `spaceFileProvider` factory returns `AppleSpaceFileProvider`, because
  `SpaceFileInspector` uses its internals. Drive needs its own `SpaceFileInspecting` implementation.
- **Locations are `URL`s** in the seam and in `CloudSharingConfigurable`; Drive has file ids. This reaches the
  sharing screens.
- **Synchronous calls:** `createLinkedFile`, `linkFile`, `conflictCopies` and `discardConflictCopies` can't wait
  for the network. At least `createLinkedFile` has to become `async`, with its call in the store.
- **Offline writes:** a `write` that throws becomes `saveFailed`. iCloud writes a local copy, so it works offline;
  a provider that uploads inside `write` would fail. It needs a local cache with a later upload, and a version
  mismatch found during that upload then arrives through `spaceFileDidReceiveRemoteContents`.
