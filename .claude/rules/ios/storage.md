---
paths:
  - "shared/Packages/Services/SQLiteStore/**/*.swift"
  - "shared/Packages/Services/AutomergeStore/**/*.swift"
  - "shared/Packages/Services/AutomergeStoreApi/**/*.swift"
  - "ios/Packages/Services/AppleFileStorage/**/*.swift"
  - "android/Sources/DocumentFileStorage/**/*.swift"
  - "android/Sources/LocalFileStorage/**/*.swift"
  - "shared/Packages/Services/StorageApi/**/*.swift"
  - "ios/Packages/App/Integration/Sources/Integration/DI/Container+StorageRegistration.swift"
  - "shared/Packages/Core/CoreDomain/**/*.swift"
---

# Storage: SQLite (GRDB) + Automerge

Overview: `ios/doc/ARCHITECTURE.md` → Storage. File format shared with other platforms:
`docs/contracts/sync-document.md`. Decisions: `ios/doc/decisions/` (local store: ADR 0039).

Before changing hydration, sync, document open/save or repositories, read the package README:
`shared/Packages/Services/SQLiteStore/README.md`, `shared/Packages/Services/AutomergeStore/README.md`,
`ios/Packages/Services/AppleFileStorage/README.md`, `android/Sources/DocumentFileStorage/README.md`,
`shared/Packages/Services/StorageApi/README.md`.

- **Wiring:** features see only `StorageApi` (contracts and the Factory keys in `Container+StorageApi.swift`).
  The implementations are registered by the composition root in `Container+StorageRegistration.swift`
  (Integration, through `AutoRegistering`). A new repository gets its key in `StorageApi` and its registration
  there; never add SQLiteStore, AutomergeStore or AppleFileStorage to a feature's manifest.

- **Storage providers move bytes only** (ADR 0073). AutomergeStore owns parsing, merging (remote contents,
  conflict copies, a conditional write's version mismatch), incremental saving and compaction, and reaches the
  file only through `SpaceFileProvider` / `SpaceFile` (`AutomergeStoreApi`). Apple file code (`UIDocument`,
  `NSFileVersion`, file coordination, bookmarks, security scope, ubiquity) goes in `AppleFileStorage`, which never
  imports Automerge or AutomergeStore. `fastlane lint` checks both sides. A new provider (Google Drive) is a new
  package implementing the two protocols, registered in Integration; the seam needs some changes first (ADR 0073,
  "Known gaps"). `DocumentFileStorage` is Android's (ADR 0086): a save there waits only for the working copy.

- Repositories are `*RepositorySQLiteImpl` in SQLiteStore. They write the store first (one SQL
  transaction per call), reload their stream, then write the document, through `SyncWriteGate`.
  Never add a repository that queries Automerge directly.
- **Streams are `AsyncStream`s** (ADR 0074), never Combine: CoreDomain, StorageApi, SQLiteStore and AutomergeStore
  don't import it. A repository stream (`xUpdates()`) yields the current value first, then each change, and
  keeps only the newest value for a slow reader; event streams (`externalChanges()`, `storeChanges()`) keep
  every event. Build them on `ValueBroadcast` / `EventBroadcast` (CoreUtilities) or `ObservedQuery`. A stream
  ends when its reader is cancelled. A failed page or summary observation (`ValueObservation`) is logged,
  tracked and ends its stream; a failed `ObservedQuery` region observation is only logged, and its streams stay
  open on the repository's own reloads.
- **Filters and totals run in SQL.** A new `TransactionPredicate` case gets its clause in
  `TransactionFilter`, its in-memory meaning in `matches(_:)`, and a case in `TransactionFilterParityTests`.
  Don't filter transactions in memory, and don't sum transactions you didn't fetch for display: totals of a
  period, balances and Overview figures come from SQL (`TransactionSummary`, the store's aggregates). Summing
  rows already on screen (a list's per-day totals) is fine: it's cheap and always matches what's shown.
- **Schema changes:** add a migration to `LocalStoreMigrator` (never edit a shipped one) with a test in
  `LocalStoreMigratorTests`. Local-only tables (`favorite`, `tag`, `draft`, `recurring_rule_local`,
  `recurring_reminder`) keep every row. Synced tables (`transaction`, `transaction_tag`, `account`,
  `category`, `recurring_rule`, `budget_line`, `merchant_category`) may be dropped and recreated, but then
  all of them are emptied, so the next launch rebuilds them from the document.
- **New synced entity:** add a `DocumentCollection` case (its raw value is a file-format key and never
  changes), a layout in `DocumentSchema.layout(for:)` if fields are grouped, set-valued or derived, a
  table and record, handling in `LocalStoreChangeApplier`, `LocalStoreHydrationService` (snapshot, rebuild,
  repository refresh) and `DocumentRecoveryService`. Update `docs/contracts/sync-document.md`. A collection
  added after documents exist sets `mergesConflictingMaps` (two devices may create its root map offline;
  like `RecurringRule`), and the migration adding its table empties the synced tables: a device on an older
  build marked versions as reflected without reading the collection (KEEP-104, migration `v4`).
- A path that empties the synced tables to force a rebuild (a migration, a failed write) also forgets the
  reflected heads when that rebuild fails (`markReflected(Data())`); otherwise a later launch applies only the
  changes since versions the store never got.
- **Money is `Amount`** (Int64 ten-thousandths), stored as INTEGER. Never build one from a computed
  `Double`; parse input with `Amount(string:)` / `TransactionValidation.parsedAmount`. Dates are INTEGER
  milliseconds (`StoredValue`), the document's precision.
- **Balances are computed** (`TransactionQueries.balances`); there's no stored balance to keep in step.
- **An empty file is unreadable, never an empty space.** Parse a file's bytes with `SpaceDocument.parse`, not
  `Document(data)`: Automerge reads no bytes as a new document, and an interrupted write leaves none (KEEP-142).
- **What a device keeps for one space is touched only for that space.** Leaving or switching removes or replaces that
  space's copy alone; only Erase All Data removes everything. Before a kept copy is replaced, it is merged or set aside:
  "can't be read" isn't "there is none" (KEEP-142).
- Work started for one document (a background write) holds that document's session, not the store's current one: the
  user can switch before it runs (KEEP-142).
- A failed or cancelled document open must never write to the file being opened. While no valid
  document is open, `SyncWriteGate` refuses repository writes before they reach the store (ADR 0033).
- Favorites, drafts, private recurring rules and reminder settings are local-only (store only), not in
  the shared document (ADRs 0015, 0037, 0041). Shared recurring rules are synced; their occurrence ids
  (`OccurrenceID`) are part of the file format.
- A follow-up write that records an outcome (a skipped day, a tombstone, a "confirmed" mark) runs only
  after the save it describes succeeded; written first, a failed save leaves data claiming something that
  never happened (KEEP-077: a draft's day skipped before its transaction failed to save, then the draft lost).
- A write under a deterministic id (occurrence ids) checks `isDeleted` first: the document silently
  refuses writes to tombstoned ids and the store row is then removed.
