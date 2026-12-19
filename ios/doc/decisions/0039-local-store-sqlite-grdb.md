# 0039. The local store is SQLite through GRDB, rebuilt from the document, with no migration from SwiftData (2026-11-13)

Status: Accepted (KEEP-045). Supersedes 0009 and the SwiftData half of 0001.

**Decision:**
- **SQLite through GRDB.swift 7** (`Services/SQLiteStore`) replaces SwiftData as the local query store.
  The Automerge document stays the synced source of truth (0001, 0013); the sync file format didn't
  change. `LocalStore` is a `DatabasePool` (WAL) at Application Support/`local-store.sqlite`; tests use
  an in-memory database. GRDB uses the system SQLite (iOS 17.5: 3.43.2), which has FTS5 with the
  trigram tokenizer, so no custom SQLite build is needed.
- **Two kinds of tables.** Synced tables (`transaction`, `transaction_tag`, `account`, `category`)
  mirror the document and can always be rebuilt from it. Local-only tables (`favorite`, `tag`, `draft`)
  exist only here. Projects aren't stored (the Projects module is being removed): a transaction's
  `projectId` passes through to the document unchanged, and `ProjectRepository` is a no-op placeholder.
  Frequent transactions, a disabled leftover, were removed with their table, store and use cases.
- **Schema changes are `DatabaseMigrator` migrations** (`LocalStoreMigrator`), each with a test in
  `LocalStoreMigratorTests`, never edited after they ship. A migration may drop and recreate synced
  tables instead of converting rows, but then it empties all of them: an empty store is what makes the
  next launch rebuild it from the document (the 0009 wipe-and-rehydrate, made deliberate). Migrations of
  local-only tables keep every row. A file that can't be opened or migrated is deleted and recreated
  empty, as `SwiftDataContainerFactory` did.
- **Column formats.** Money is INTEGER `Amount.rawValue`; dates are INTEGER milliseconds truncated exactly
  like Automerge timestamps, so a value read from the store equals the one read from the document;
  string lists are JSON arrays. Tags are stored twice: the ordered list a transaction round-trips through,
  and `transaction_tag` rows that filters and counts query.
- **Every filter runs in SQL.** `TransactionPredicate` (plus `.text` and `.amountRange`) becomes one
  WHERE (`TransactionFilter`). Keyword search folds case and diacritics into a `searchText` column
  (`TransactionSearchText`, shared with `matches(_:)`), searched with FTS5 trigram from 3 characters and
  `LIKE` below; account and category names are matched through their tables, so a rename doesn't re-index.
- **Lists page by key, totals come from SQL.** `TransactionQuery` pages on `(date DESC, id DESC)` with a
  cursor; a page can be extended to finish its last day. `TransactionSummary` (count plus per-currency
  income and expense, transfers only relative to an account) uses the same WHERE; conversion to one
  currency stays in Swift because rates are device settings (0029). The Transactions list's period
  totals come from it; Overview reads `CategoryTotals` (per category and account) for its donut and
  per-day flows, and balances as of each bucket's end for its trends chart (replacing 0026's walk back
  from today). Only the day totals of the rows already shown are summed in memory.
- **Balances are computed, not stored.** One `GROUP BY` gives every account's transactions balance on read
  (top-level, non-draft rows; a transfer adds the received amount, or the sent one when none was stored).
  `AccountBalanceSyncService`, the balance events and the Settings "Recalculate accounts" row are gone.
- **Publishers.** A repository's publisher re-reads when a committed transaction touches the tables it
  reads (GRDB `DatabaseRegionObservation`, replacing `ModelContext.didSave`) and right after the
  repository's own write, so it already shows the write when the method returns, as before. Reads are
  serialized so an older value never overwrites a newer one (`ObservedQuery`). Per-screen observations
  (`observePage`, `observeSummary`) use `ValueObservation`.
- **Writes** keep the existing order and gate: store write, publisher reload, then the document, through
  `SyncWriteGate` (0033). A multi-row write (a split, a batch, a full rebuild, a tag rename) is one SQL
  transaction.
- **No migration from SwiftData: the SQLite app is a fresh install.** No App Store user has a SwiftData
  store, so the app neither reads nor deletes the old the old SwiftData store file in `Documents/`; testers of the SwiftData
  builds reinstall. The empty store is filled from the document by the normal first hydration (favorites are
  seeded from transactions). Accepted on 2026-11-13; the launch-time deletion of the old file was dropped on
  2026-11-16.

**Why:**
- SwiftData built object graphs, then filtered and summed in memory: `#Predicate` couldn't express tags,
  parents, category sets or keyword search; totals looped over every row; there was no paging; balances
  were stored and drifted (the full recalculation counted split parts a second time); every save reloaded
  500 rows; each schema version needed frozen copies of every model (0009).
- Phase 0 benchmark (10k transactions + 2.7k split parts, Release, iOS 17.5 simulator; SwiftData → SQLite):
  month list 84 → 1.0 ms; all-time first page with totals 2,672 → 8.6 ms; computed balances 1,362 → 4.9 ms;
  keyword search with two filters 479 → 1.3 ms; store part of a single create 113 → 7.6 ms; store side of a
  full rebuild 5,550 → 602 ms. Details in KEEP-045's notes.
- Plain SQLite carries over to another platform: a Flutter port (KEEP-046) could reuse the schema and
  SQL with drift.
- **Not solved here:** a full rebuild was dominated by reading the document (about 13 s for 12.7k
  transactions). KEEP-095 brought that read to about 0.5 s for 10k transactions (ADR 0013). The store's
  write is now the larger part: about 1.7 s for 10k transactions on disk (`LocalStoreRebuildBenchmarkTests`,
  Release, simulator). Account and category creates and deletes still trigger a full rebuild; at that cost it's accepted (KEEP-095).

**Rejected alternatives:**
- **SQLiteData (Point-Free, on GRDB):** its extras are CloudKit sync and `@FetchAll` for `@Observable`. Sync
  goes through the document on any storage provider, and the app doesn't use `@Observable` yet. It can
  still be added on top of GRDB later.
- **SQLite.swift:** no observation, weaker migrations, slower development.
- **The raw C API:** too much code for statements, binding and threading.
- **Core Data:** the same object-graph costs as SwiftData.
- **Keeping SwiftData and adding in-memory paging:** keeps every cost above.
- **Stored balances kept by SQL triggers:** can't drift past a crash, but computing takes ~5 ms at 10k rows;
  revisit only if measured slow.
- **Migrating SwiftData stores:** costs a SwiftData dependency for one release to save device-only data of
  TestFlight testers only.
- **Deleting the old SwiftData files at launch:** code kept for every future launch to clean up after a
  handful of TestFlight installs; reinstalling does the same.

**Update (2026-11-30, KEEP-116):** Projects are removed entirely (ADR 0047): `ProjectRepository` and its
no-op placeholder are gone, and migration `v2` drops `transaction.projectId`.
