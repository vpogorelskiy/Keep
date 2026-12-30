# AppleFileStorage

The Apple storage provider of the space file (`.keep`): the sandbox file, and a shared file in iCloud Drive or any
file the user picked in Files. It implements `SpaceFileProvider` and `SpaceFile` from `AutomergeStoreApi` for
[`AutomergeStore`](../../../../shared/Packages/Services/AutomergeStore/README.md), which owns the document and every merge (ADR 0073).

**It moves bytes only.** It never parses the document and imports neither Automerge nor AutomergeStore;
`fastlane lint` (`scripts/check_module_graph.py`) checks that. A Google Drive provider would be a sibling
package implementing the same two protocols; what else it needs is in ADR 0073 ("Known gaps").

```
AutomergeStoreImpl ──▶ SpaceFileProvider ─── AppleSpaceFileProvider ──▶ BookmarkStore, DocumentFileManager,
        ▲                                                                  DocumentFileAccessor
        │ SpaceFileDelegate (bytes in and out)
        └──────────── SpaceFile ─────────── UIDocumentSpaceFile ──▶ KeepDocument (UIDocument), NSFileVersion
```

## Who owns what

Integration creates the two public types, `AppleSpaceFileProvider` and `SpaceFileInspector`; the rest is internal.
Indentation means "owns", unless noted.

```
AppleSpaceFileProvider              singleton, held by Integration's container and by AutomergeStoreImpl
├── BookmarkStore
├── DocumentFileManager
├── DocumentFileAccessor
├── FileVersionConflictProvider
└── makes ▶ UIDocumentSpaceFile     one per opened file; not kept here, the store's DocumentSession owns it
            ├── KeepDocument        holds its SpaceFileDelegate (the DocumentSession) weakly
            └── SecurityScopedAccess?   only for a shared file, until the file is released

SpaceFileInspector                  shares the provider's BookmarkStore and DocumentFileAccessor
```

How the bytes travel when a file opens, saves or changes remotely:
[`AutomergeStore`](../../../../shared/Packages/Services/AutomergeStore/README.md#the-three-flows).

## Types

| Type | Role |
|---|---|
| `AppleSpaceFileProvider` | The provider (public, `init()`). The local file is `Documents/<default name>.keep`; a shared file is linked through a security-scoped bookmark. Creates the local file with the store's initial bytes when missing, never a shared one. A bookmark that no longer resolves fails with `.sharedFileUnreachable` instead of falling back to the stale local file. Replaces the local file keeping `<name>.backup.keep` when asked. Registered as a singleton in Integration (`spaceFileProvider`). |
| `UIDocumentSpaceFile` | One opened file. Open, save and close run on the main actor (`NSFileCoordinator` stalls off it); the open can be cancelled while `UIDocument.open` waits on coordination. A write ignores the expected version and always succeeds (the coordinated-write model); its version is the file's modification date. Keeps the security-scoped access until the file is released. |
| `KeepDocument` | The `UIDocument`: hands the bytes it loads to the delegate (the first load opens, later ones are another device's version), asks the delegate for the bytes to save, reports `inConflict`, asks whether to compact before the app goes to the background, and refuses to save over a file that was deleted. |
| `FileVersionConflictProvider` | iCloud conflict copies (`NSFileVersion`): listed as bytes, then removed and marked resolved once the store has merged them. An unreadable copy throws, and every copy is kept. |
| `DocumentFileAccessor` | Prepares a file before it opens (security scope, waits for an iCloud download), re-checks an open file on foreground (gone, View only, or its new bytes), and maps file errors to `DocumentOpenError`. |
| `BookmarkStore` | The link: a bookmark in `UserDefaults` (`iCloudSharingBookmark`), refreshed when stale. |
| `DocumentFileManager` | The local file, its backup, temporary copies for sharing and export. |
| `SpaceFileInspector` | `SpaceFileInspecting` (StorageApi) for incoming files: iCloud facts (shared, role, owner, permission, modification date) and whether it is the linked file. The format check of the bytes is passed in (`AutomergeStoreImpl.spaceFileContent(of:)`), so this package needn't read the document. Registered in Integration. |

## Tests

```bash
cd ios
bundle exec fastlane test_package package:AppleFileStorage
```

| Suite | Covers |
|---|---|
| `AppleSpaceFileProviderTests` | The local file created with the initial bytes and never overwritten, an unresolvable link fails and creates nothing, a link opens the shared file, linking, unlinking, backups, restoring the previous local file |
| `UIDocumentSpaceFileTests` | Open hands the bytes to the delegate, a delegate that rejects them fails the open and leaves the file, writes, a deleted file isn't recreated, conflict copies (all or none), re-check (lost, changed, unchanged, View only), error mapping |
| `SpaceFileInspectorTests` | iCloud facts of incoming files, the linked-file comparison, the content check of the file's bytes |

The bytes in these tests are opaque. The store over real Apple files (opens that fail, moving to local,
rebuilt documents, conflict copies merged into the document) is tested in Integration's
`IntegrationTests/Storage/`.

## Dependencies

`AutomergeStoreApi`, `StorageApi`, `CoreUtilities`; tests also `TestSupport`. Never Automerge or AutomergeStore.
