# DocumentFileStorage

The storage provider of a space file in another app's storage: on Android, a document the user picked through the
Storage Access Framework (ADR 0086). It implements `SpaceFileProvider` and `SpaceFile` from `AutomergeStoreApi` for
[`AutomergeStore`](../../../shared/Packages/Services/AutomergeStore/README.md), moves bytes only and never imports Automerge. The device-local file stays
with [`LocalFileStorage`](../LocalFileStorage).

The documents have neither conditional nor atomic writes. What every writer must do about it is in
`docs/contracts/sync-document.md` ("Writers without atomic or conditional writes").

| Type | Role |
|---|---|
| `DocumentSpaceFileProvider` | The provider (public). Keeps the link and the persisted permission, and hands out one `DocumentSpaceFile` per opened document. After a link is replaced or removed, the old document's permission goes once its file is closed. So does its copy, unless the link was replaced and the document doesn't have all changes yet. `removeKeptChanges()` (Erase All Data) removes every copy. `readOpenFileAhead()` and `compactOpenFile()` are for the app's lifecycle. |
| `DocumentSpaceFile` | One opened document: `keepChanges()` saves the copy, `write(expecting:)` reads, compares and writes, `recheck` brings in another device's changes. |
| `WorkingCopyStore` | The last contents this device wrote or tried to write, one atomic file per document in the app's storage. Next to it can be the bytes of an interrupted write (`.writing`) and copies that couldn't be merged (`.unmerged-<id>`). |
| `DocumentAccess` | What the module needs from the platform: metadata, read, write, permission. Android's is `AndroidDocumentAccess` in `android/Sources/Keep/SharedFile`. |
| `DocumentSpaceFileInspector` | Checks a document the user picked, before it is opened as the space. |

The tests (`android/Tests/AndroidTests/DocumentFileStorage`) run on an emulator or device with a fake `DocumentAccess`:

```bash
android/scripts/test.sh android    # from the repo root
```

`SharedDocumentStoreTests`, in the folder next to them, cover the store over this provider.
