# AutomergeStore

Keeps the app's data in one [Automerge](https://github.com/automerge/automerge-swift) document, the `.keep` file, and syncs it between devices through a file in the user's cloud drive. It owns the document and every merge; the file itself is reached through a storage provider (`SpaceFileProvider` / `SpaceFile` in `AutomergeStoreApi`), [`AppleFileStorage`](../../../../ios/Packages/Services/AppleFileStorage/README.md) for the sandbox and iCloud Drive (ADR 0073), and [`DocumentFileStorage`](../../../../android/Sources/DocumentFileStorage/README.md) for documents of other apps on Android (ADR 0086). The package imports no UIKit, `os` or SwiftUI and uses no Apple file API; `fastlane lint` checks it.

The document is the **sync copy**. The app reads and queries an SQLite projection of it (the local store, see [`SQLiteStore`](../SQLiteStore/README.md) and [ADR 0039](../../../../ios/doc/decisions/0039-local-store-sqlite-grdb.md)). Repositories write to the local store first and then to this store, and this store tells the local store which entities changed when another device's edits arrive.

```
Repository ──write──▶ LocalStore ──then──▶ AutomergeStore ──bytes──▶ SpaceFileProvider ──▶ .keep file ◀──cloud drive──▶ other devices
     ▲                    ▲                     │
     └──── queries ───────┘◀── DocumentChanges ─┘  (external edits merged into the document)
```

## Using it

`AutomergeStoreImpl` is one singleton, registered by Integration (`Container+StorageRegistration.swift`) under three protocols, whose keys are declared in `StorageApi`:

| Container key | Protocol (package) | Used by |
|---|---|---|
| `automergeStore` | `AutomergeStore` (`AutomergeStoreApi`) | App launch and retries (`AutomergeStorePremiumCoordinator`) |
| `syncableStorage` | `SyncableStorageProtocol` (`StorageApi`) | SQLite repositories and `LocalStoreHydrationService` |
| `cloudSharingStorage` | `CloudSharingConfigurable` (`StorageApi`) | Shared access screen, incoming files, hydration (external changes), recovery |
| `documentDiagnostics` | `DocumentDiagnosticsProviding` (`StorageApi`, `ALLOW_IAP_BYPASS` only) | DevTools: the Data Store Inspector's file facts, live and tombstoned ids (KEEP-176) |

```swift
// At launch and to retry: opens the linked shared file, or the local file when there is no link.
try await automergeStore.configure()

// Entities are stored per type; the collection is the type name (see DocumentCollection).
try await syncableStorage.save(transaction, id: transaction.id)
for try await _ in syncableStorage.saveBatch(accounts.map { ($0, $0.id) }) {}   // one file save
let account: Account? = try await syncableStorage.fetch(id: "cash")
try await syncableStorage.deleteBatch(ids: ids, type: Transaction.self)          // one file save

// Edits from other devices, with the entities they touched.
for await changes in cloudSharingStorage.externalChanges() {
    // .all or .entities([DocumentCollection: Set<String>])
}
```

A storage call configures the store lazily only if no open was attempted yet. After an open fails or is cancelled, storage calls throw `DocumentUnavailableError` until `configure` succeeds. Repository writes don't get that far: `SyncWriteGate` refuses them first (ADR 0033).

## Where the file lives

| Situation | File |
|---|---|
| Not sharing | App sandbox `Documents/<AutomergeDocumentFileNaming.defaultDocumentFileName>` (`.keep`) |
| Sharing (premium) | A file the user picked or created in iCloud Drive. The provider remembers it (Apple: a security-scoped bookmark, `BookmarkStore` in AppleFileStorage). |
| Sharing, premium lost | Nothing moves until the user chooses. `moveSharedDocumentToLocal` reads the shared document, has the provider write it to the local file (keeping the old one as `<name>.backup.keep`), and clears the link only after that succeeds. |
| A rebuilt document | `DocumentRebuilding` writes a new document from what the local store holds and adopts it locally or as a new shared file. It never writes to the old shared file. |

The sandbox file is kept even when the user doesn't share. It is the local store's recovery copy: when the store is replaced (a corrupt or unmigratable file), hydration rebuilds it from the document. The cost of keeping it is measured in `doc/SYNC_STORAGE_PLAN.md` → "Local document cost".

Sharing operations (`configureSharedFile`, `openExistingSharedFile`, `disableSharing`, `resetToNewDocument`, moving to local) are in `AutomergeStoreImpl`: the provider creates, links, replaces or unlinks the file, and `DocumentLifecycle` opens it into a new `DocumentContext`. The store owns the only live context.

`openCopyLocally(from:)` replaces the local file with a copy of another `.keep`: it merges nothing into the copy and keeps no backup of the old local file (a failed open puts it back). It clears any link and forgets the reflected heads so the local store rebuilds from the copy. `SpaceFileInspector` (AppleFileStorage, exposed as `spaceFileInspector`, registered by Integration) reads an incoming file's iCloud details (shared, role, owner, permission, modification date) without opening it as the store, and checks its bytes with `AutomergeStoreImpl.spaceFileContent(of:)`: content with a root `formatVersion` above `DocumentSchema.currentFormatVersion` is `newerFormat`. New documents get `formatVersion` = 1 (`DocumentSchema.makeEmptyDocument`); `DocumentChangeExtractor` ignores that key.

## Document format

The format is shared by every device and app version, so changes to it need a migration plan.

```
root
├── "Account"           { "<id>": { name, type, … } }
├── "BudgetLine"        { "<id>": { kind, categoryId, value: { amount, currencyCode } } }
├── "MerchantCategory"  { "<merchant id>": { id, value: { merchant, categoryId } } }
├── "RecurringRule"     { "<id>": { …, routing: { type, amount, accountId },
│                                   schedule: { frequency, interval, startDate, endDate },
│                                   tags: { "<tag>": true }, skippedDates: { "<yyyy-MM-dd>": true } } }
├── "SpendingCategory"  { "<id>": { name, …, placement: { parentCategoryId, type } } }
├── "Transaction"       { "<id>": { …, routing: { type, fromAmount, toAmount, fromAccountId, toAccountId },
│                                   tags: { "<tag>": true } } }
└── "Tombstones"        { "Transaction/<id>": <deletion date>, … }
```

- **Collections** are root maps named after the entity type. The names are the `DocumentCollection` cases in `StorageApi`, and the raw values are the keys stored in the file. All maps are created together with the document (`DocumentSchema.ensureCollections`). If two devices each created a missing map offline, Automerge would keep only one visible, along with its entities.
- **Conflicting root maps** (`CollectionLayout.mergesConflictingMaps`, `RecurringRule`, `BudgetLine` and `MerchantCategory`, added after documents existed): reads look at every conflicting map of the root key (`DocumentSchema.collectionMaps`; the visible one wins for an id in several), writes go to the visible one, and a delete removes the id from every map. `DocumentChangeExtractor.changes(from:in:)` reports every id when a merge replaced the root map, and always adds ids held only in a losing map, since Automerge reports no patches inside it. A merge whose changes all landed in a losing map produces no patches at all, so `DocumentChangeExtractor.merge(_:into:)` decides whether anything arrived by the heads, not the patches (a first budget plan or shared rule created before its device saw the other map arrives this way).
- **Field groups** (`DocumentSchema.FieldGroup`) hold fields that must change together, in a nested map that is replaced as a whole. A merge then keeps one device's group intact instead of mixing, say, a transfer type from one device with an empty destination account from the other.
- **Set fields** store `tags` (and a recurring rule's `skippedDates`) as `{value: true}`, so concurrent additions and removals all survive a merge. They read back sorted.
- **Derived fields** are not stored: `Account.transactionsBalance`. It reads back as `0`, and the local store computes it with SQL on every read.
- **Splits** have no record of their own: each part is a `Transaction` with the split's `groupId`, a plain field (ADR 0067). A `childrenIds` list or a parent record that older builds wrote is not read specially (an unknown key is ignored; a parent reads as a plain transaction).
- **Tombstones** make deletes win. A write to a tombstoned id is dropped, and the store publishes the id so the local store reloads it. Reads skip tombstoned ids. Older documents can end up with one `Tombstones` map per device, so `Tombstones` reads all of them. `restoreDeleted(ids:type:)` removes tombstones; it is used when re-seeding default categories and accounts, and by Undo after a category deletion (`CategoryRepository.restoreCategories`, decision 0027), and before writing budget lines (`BudgetLineRepository.saveBudgetLines`) and merchant categories (`MerchantCategoryRepository.saveMerchantCategory`).
- **Recurring rules:** only shared rules are in the document; private rules, reminder settings and the drafts of due occurrences stay on the device (ADR 0041). `isDeleted(collection:id:)` (`SyncableStorageProtocol`) answers from the tombstones whether an occurrence id was deleted; without an open document it returns false and doesn't start an open.
- **Budget lines:** deterministic ids (`income`, `other`, the category id), `value` group {`amount`, `currencyCode`} (ADR 0042). `BudgetLineRepository.saveBudgetLines` removes tombstones of the ids it writes (`restoreDeleted`) before saving them.
- **Merchant categories:** deterministic ids (`MerchantKey.id(for:)`: SHA-256 of the normalized merchant, rule and vectors in the contract), `value` group {`merchant`, `categoryId`} (ADR 0053). `MerchantCategoryRepository.saveMerchantCategory` removes the id's tombstone before saving, so a deleted mapping can be learned again.
- **Retired collections** (`DocumentSchema.retiredCollectionKeys`): `Project`. Projects were removed (ADR 0047); older files keep the map and its tombstones, and older builds create the map when it is missing. Nothing reads or writes it, and `DocumentChangeExtractor` ignores changes to it, so they don't rebuild the local store. A transaction's legacy `projectId` is ignored on read and removed when the transaction is saved.
- **Favorites** are not in the document. They are personal, so each device keeps its own in the local store. A device that hydrates an empty store from the document seeds favorites from transaction descriptions (`FavoriteSeeder`).
- **Do not rename** an entity type, a stored property, or a group without migrating existing documents. Old data would become unreachable.

## Who owns what

`AutomergeStoreImpl` is the only way into the package; apart from `AutomergeStoreError`, the other types are internal. Indentation below means "owns".

```
AutomergeStoreImpl                  singleton, held by Integration's container
├── SpaceFileProvider               injected; today AppleSpaceFileProvider
├── DocumentLifecycle               opens, switches and closes files; keeps no document or file
├── DocumentContext?                the open document (nil when closed); replaced as a whole on a switch
│   ├── DocumentSession             one per opened file; the file's delegate
│   │   ├── SpaceFile               the opened file, made by the provider; holds the session weakly
│   │   └── SpaceDocument           the same instance as below
│   └── SpaceDocument
│       ├── Automerge.Document
│       └── IncrementalDocumentEncoder
├── AutomergeDiffWriter             entity → document
├── AutomergeEntityReader           document → entity
├── ReflectedHeadsStore             the document version the local store has caught up with
└── DocumentSnapshotStore           recovery snapshots
```

`DocumentSchema`, `Tombstones`, `DocumentChangeExtractor`, `DocumentValueDecoder` and `AutomergeTree` are helpers without state of their own in this tree. The provider's side is in [`AppleFileStorage`](../../../../ios/Packages/Services/AppleFileStorage/README.md#who-owns-what).

### The three flows

**Open:** `configure()` → `SpaceFileProvider.currentFile` returns an unopened `SpaceFile` → `DocumentLifecycle.open` creates the `DocumentSession`, which becomes the file's delegate → `SpaceFile.open()` → the file calls `spaceFileDidOpen(with:)` with its bytes → the session parses them into a `SpaceDocument` → the store keeps the returned `DocumentContext` and merges any conflict copies.

**Save:** a repository calls `save` → `AutomergeDiffWriter` changes the document → `SpaceFile.write(expecting:)` → the file asks the session for the bytes (`spaceFileContentsForWrite`) → `.written`, or `.versionMismatch`, which the store merges and retries. A file that keeps changes on the device (`SpaceFile.keepChanges()`, Android's documents, ADR 0086) ends the save there and is written in the background (`BackgroundWrites`, one write at a time; closing waits for it).

**A change from another device:** the file calls `spaceFileDidReceiveRemoteContents` → the session merges the bytes, marks the file for writing (`setNeedsWrite`) and reports what changed (`onExternalChange`) → `externalChanges()` → the local store updates.

## How it works

| Concern | Type | Notes |
|---|---|---|
| The document in memory | `SpaceDocument` | Parses a file's bytes (unreadable bytes throw `DocumentOpenError.unreadable`), merges another version (`applyRemoteContents`, returning what changed) and conflict copies (all or none), and produces the bytes to write. The core files are in `Sources/AutomergeStore/Document/`. |
| Writing entities | `AutomergeDiffWriter` | Encodes into a scratch document, applies the collection layout, then writes only the values that differ. Concurrent edits to different fields then merge field by field. Returns false when nothing changed, and then the file isn't saved. |
| Reading entities | `AutomergeEntityReader`, `DocumentValue`, `DocumentValueDecoder` | Copies each entity into Swift values (`DocumentValue`, one Automerge call per map or list), undoes the layout there (flattens groups, turns sets back into arrays, fills in derived fields), skips tombstoned ids (reading every conflicting root map of a collection that `mergesConflictingMaps`) and decodes with `DocumentValueDecoder`, which follows `AutomergeDecoder`'s conversion rules. A broken entity fails only its own id. A full read of 10k transactions takes about 0.5 s (Release, simulator; it was about 11 s through `AutomergeDecoder`, KEEP-095). |
| Copying and comparing subtrees | `AutomergeTree` | Used by the writer (`AutomergeDiffWriter`). |
| The file | `DocumentSession` (`SpaceFileDelegate`) | Connects one `SpaceFile` to its `SpaceDocument`: takes the bytes the file opened with and the remote bytes it receives (on iCloud, `UIDocument.load(fromContents:)` when another device changed the file), merges them and publishes the change; hands the bytes to write; compacts before the app suspends. |
| Saving | `IncrementalDocumentEncoder`, `saveDocument` | `SpaceFile.write(expecting:)` with the version last read or written. A conditional-write provider (Android's `DocumentSpaceFile`) may answer `.versionMismatch` with the newer bytes: the store merges them, publishes the change and writes again, at most 3 times, then fails with `saveFailed` (tracked). A file that keeps its changes on the device (`keepChanges()`) is written in the background (`BackgroundWrites`); a failed write there only sets the sync status and is tracked once. On iCloud the write always succeeds. The encoder appends only the changes since the last write (about 3 ms) instead of a full `save()` (80–150 ms at 5k–10k transactions). It compacts back to a full save after 100 appended chunks, when the appended bytes exceed half the base (at least 64 KB), and when the app goes to the background. |
| Conflict copies | `DocumentSession.resolveConflictCopies` | When two devices saved offline, iCloud keeps one version as a conflict copy. The file lists the copies as bytes; the session merges every one into the document, then the file discards them. If a copy can't be read, all copies are kept and the error is tracked. |
| What a merge changed | `DocumentChangeExtractor` | Turns merge patches into `DocumentChanges.entities`, keyed by `DocumentCollection`. Anything it can't map becomes `.all`. |
| Opening, switching and closing documents | `DocumentLifecycle` | Provider-neutral. After an open the store merges conflict copies. A switch (to a new shared file, to local) finishes even if its caller is cancelled. |

### When a document can't be opened

The file being opened is never written when an open fails or is cancelled:

- The provider prepares the file before it hands it out (Apple: `DocumentFileAccessor.prepare` starts security-scoped access, kept by the file while it is open, and waits for an iCloud download). An empty file is created only for the local file, never for a shared one.
- A bookmark that no longer resolves fails with `.sharedFileUnreachable`; the store doesn't fall back to the stale sandbox file.
- Failures are classified as `DocumentOpenError` (`StorageApi`) through `SpaceFileProvider.openError(from:)`, and `documentAvailabilityUpdates()` reports `.opening(isDownloading:)`, `.available` or `.unavailable(reason)`.
- `cancelOpening()` cancels the open in progress, whoever started it, including (on Apple) a `UIDocument.open` still waiting on file coordination. A failed or cancelled `openExistingSharedFile` keeps the current document and bookmark.

- Opens the app starts have a 15-second time limit over the whole open (`.timedOut`). A user-chosen open has none, and offers Cancel.
- `recheckOpenSharedFile()` runs on foreground: `SpaceFile.recheck` reports a file that is gone or no longer writable, or its new bytes, which the store validates off the main thread. A file that is lost or no longer parses closes the document without saving, because a save on close would recreate or overwrite the file.

`AppDocumentOpenCoordinator` (Integration) starts the open, repairs a local file automatically, retries on foreground and decides when the recovery screen is needed.

### Launch refresh and snapshots

`documentVersion`, `changesSinceLastReflected()` and `markReflected(_:)` tell the local store what changed while the app was closed, including merged conflict copies. `ReflectedHeadsStore` keeps the heads. Heads the document doesn't have mean `.all`.

`DocumentSnapshotStore` keeps copies of the data in Application Support/Snapshots for 30 days. See ADR 0033.

## Adding an entity type

1. Add a case to `DocumentCollection` (`StorageApi`). Its raw value must equal `String(describing: NewType.self)`.
2. If the type has grouped, set or derived fields, describe them in `DocumentSchema.layout(for:)`.
3. Handle the collection in `LocalStoreChangeApplier` (`SQLiteStore`) and in hydration.
4. Existing documents get the new collection map when they're opened, from `ensureCollections` in `prepareOpenedDocument`. Two devices creating it offline at the same time hit the lost-map problem described above: ship the collection before any device writes to it, or set `mergesConflictingMaps` in its layout, as `RecurringRule`, `BudgetLine` and `MerchantCategory` do.

## Tests

```bash
cd ios
bundle exec fastlane test_package package:AutomergeStore
```

The same suites run on Android (ADR 0077): `android/scripts/test.sh Services/AutomergeStore` from the repo root, with an emulator running. There `UserDefaults` needs the JVM that the test runner doesn't start, so tests build stores with `AutomergeStoreImpl.makeForTesting`, which keeps defaults in memory.

| Suite | Covers |
|---|---|
| `AutomergeDiffWriterTests` | Field-level writes and two-device merges of fields, groups and sets |
| `TombstonesTests` | Deletes winning over edits, batch deletes, merged tombstone maps, `restoreDeleted` |
| `RecurringRuleDocumentTests` | Rule layout (groups, sets, a missing amount reads back nil), concurrent skips, conflicting root maps (merged reads, writes, tombstones, change reports), one transaction from an occurrence written offline on two devices, `isDeleted` |
| `BudgetLineDocumentTests` | `value` group round trip, concurrent edits, delete and `restoreDeleted`, conflicting root maps (merged reads, writes, deletes, change reports) |
| `MerchantCategoryDocumentTests` | `value` group round trip, the same merchant learned offline on two devices converging, delete and relearn (`restoreDeleted`), conflicting root maps, change reports |
| `SpaceDocumentTests` | Forks converge, nothing new merges to nil, unreadable bytes and conflict copies (all or none), written bytes reload; the session's conflict-copy merge; `ensureCollections` |
| `ConditionalWriteTests` | The store over an ETag-style fake file: a version mismatch merges, retries and publishes the change; retries used up, a failing write and unreadable newer bytes fail with tracked `saveFailed`; a file that keeps its changes: the sync status, reported behind once, changes that can't be kept; remote bytes reach `externalChanges()` |
| `LocalDocumentReplacementTests` | Replacing the local document with a copy (put back when the copy can't be opened, the old file closed without a write) or an empty one; a conflict copy that can't be merged is tracked |
| `SyncDocumentContractTests` | `docs/contracts/sync-document.md` as tests: a document built from raw Automerge calls reads back, and the writer stores the contract's layout |
| `SpaceFileContentTests` | The format check of an incoming file's bytes (`spaceFileContent(of:)`) |
| `DocumentChangeExtractorTests` | Patches → `DocumentChanges` |
| `IncrementalDocumentEncoderTests` | Every written file reloads to the live document (edits, merges, compaction) |
| `EntityReaderParityTests` | The reader returns exactly what the reader before KEEP-095 (`LegacyAutomergeEntityReader`, test helper) returned: field groups, sets, derived and legacy fields, conflicts, tombstones, recurring rules (optional amount, unreadable days, conflicting `RecurringRule` root maps), 500 generated entities per collection |
| `DocumentValueDecoderTests` | Every stored value kind × 14 decodable types, through each container kind, decodes as with `AutomergeDecoder` (unsigned types skip negative values, where `AutomergeDecoder` traps); out-of-range integers throw |
| `CrossPlatformRoundTripTests` | A space file written by the iOS build reads back on Android, and the file Android edited merges back with concurrent local edits (fixtures in `Tests/AutomergeStoreTests/Fixtures/RoundTrip/`, recorded per platform; the type's documentation says how) |
| `AutomergeEntityReaderTests` | A broken entity fails alone and the store's `fetchAll` skips it |
| `DocumentCostBenchmarkTests` | Load, save and read cost at 1k–10k transactions, old reader next to new. Skipped unless `TEST_RUNNER_RUN_BENCHMARKS=1`; measure in Release: `TEST_RUNNER_RUN_BENCHMARKS=1 bundle exec fastlane test_package package:AutomergeStore configuration:Release` |

The suites use fake providers (`PlainFileSpaceFileProvider`, `ConditionalSpaceFile`) and two in-memory documents (`fork()` + `merge`) rather than iCloud. The store over real Apple files is tested in Integration's `IntegrationTests/Storage/` (`AppleFileStoreTests`: round trips, sharing on and off, external merges, launch with a link; `DocumentOpenFailureTests`; `DocumentRebuildTests`; `ConflictCopyTests`; `DocumentDiagnosticsTests`: the Data Store Inspector's file facts, live and tombstoned ids, and a diagnostics pass leaving heads and file bytes unchanged). A manual check on two devices sharing a `.keep` is still needed for real sync.

## Dependencies

`AutomergeStoreApi`, `StorageApi`, `Analytics`, `CoreUtilities`, and `automerge-swift` (resolved to 0.7.2; on Android a patched checkout of the same revision with its Rust core built by `android/scripts/build-automerge.sh`, ADR 0077). The test target also links `CoreDomain` and `TestSupport`. Never `AppleFileStorage`: Integration passes the provider in (`AutomergeStoreImpl(analytics:fileProvider:)`).

## Further reading

- [`docs/contracts/sync-document.md`](../../../../docs/contracts/sync-document.md): the file format other platforms rely on
- [`doc/archive/SYNC_STORAGE_PLAN.md`](../../../../ios/doc/archive/SYNC_STORAGE_PLAN.md): merge semantics and the measured cost of the local document (historical)
- [`doc/archive/DOCUMENT_OPEN_FAILURE_PLAN.md`](../../../../ios/doc/archive/DOCUMENT_OPEN_FAILURE_PLAN.md): open failures (historical)
- [`SQLiteStore`](../SQLiteStore/README.md): hydration, incremental updates, `SyncWriteGate`, `ReferenceRepair`
- [`doc/decisions/0013-single-file-automerge-sync.md`](../../../../ios/doc/decisions/0013-single-file-automerge-sync.md)
- [`doc/decisions/0073-storage-provider-seam.md`](../../../../ios/doc/decisions/0073-storage-provider-seam.md): the provider seam
- [`doc/decisions/0077-automerge-core-on-android.md`](../../../../ios/doc/decisions/0077-automerge-core-on-android.md): the Android build
- [`AppleFileStorage`](../../../../ios/Packages/Services/AppleFileStorage/README.md): the Apple provider
