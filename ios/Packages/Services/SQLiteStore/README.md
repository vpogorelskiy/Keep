# SQLiteStore

The local query store (ADR 0039): SQLite through GRDB 7, its schema and migrations, the repository
implementations, and the plumbing that keeps the store in step with the Automerge document. The document
is the synced source of truth; the store's synced tables are a cache of it that can always be rebuilt.

## Dependencies

```
SQLiteStore: CoreDomain, CoreUtilities, Analytics, StorageApi, GRDB
```

The package also builds for Android (ADR 0078): there GRDB is a patched copy that compiles its own SQLite,
and `ValueObservation+OpenCombine.swift` and `Publisher+MainQueue.swift` stand in for what Combine provides.

## File map

```
Sources/SQLiteStore/
├── Database/
│   ├── LocalStore.swift            # the database (DatabasePool at Application Support/local-store.sqlite;
│   │                               #   in-memory for tests); recreated empty when it can't be opened
│   ├── LocalStoreMigrator.swift    # schema history: one DatabaseMigrator migration per change
│   ├── LocalStoreDiagnostics.swift # developer-only (ALLOW_IAP_BYPASS) file facts, row counts and
│   │                               #   content checksums for the Data Store Inspector (KEEP-176)
│   ├── ObservedQuery.swift         # a repository's published value, re-read on table changes and own writes
│   ├── ValueObservation+OpenCombine.swift  # Android: GRDB's publisher, which it has only with Combine
│   ├── Publisher+MainQueue.swift   # Android: receive(on:) with a DispatchQueue
│   └── StoredValue.swift           # column formats: ms dates, JSON string lists
├── Records/                        # one GRDB record per table, from(_:) / toDomain() like the old SD* models
├── Queries/
│   ├── TransactionFilter.swift     # TransactionPredicate → SQL WHERE (incl. FTS5 keyword search)
│   ├── TransactionQueries.swift    # pages, counts, summaries, category totals, balances
│   └── TransactionWrites.swift     # create/update/delete/batch (a split is its parts: no parent rules)
├── Repositories/                   # *RepositorySQLiteImpl for every CoreDomain repository protocol
├── Sync/
│   ├── SyncWriteGate.swift         # serializes writes and rebuilds; holds or refuses writes without a document
│   ├── LocalStoreHydrationService.swift (+Seeds)  # keeps the store in step with the document; seeds defaults
│   ├── SeedLanguage.swift          # picks the language of a default name from the preferred languages
│   ├── LocalStoreChangeApplier.swift   # applies a merged change by re-reading only what it touched
│   ├── ReferenceRepair.swift       # hides references to entities that no longer exist
│   ├── FavoriteSeeder.swift        # favorites for a store filled from the document
│   └── DocumentRecoveryService.swift   # rebuilds a document from the store; snapshots
└── Resources/                      # DefaultCategories.json, DefaultAccounts.json
```

## Tables

| Kind | Tables | Rule |
|---|---|---|
| Synced | `transaction`, `transaction_tag`, `account`, `category` (+ `transaction_fts`), `recurring_rule` (shared recurring rules), `budget_line` (the budget plan: `id`, `kind`, `categoryId`, `amount`, `currencyCode`), `merchant_category` (Apple Pay merchant → category: `id`, `merchant`, `categoryId`) | Mirror the document. A migration may drop and recreate them, but then empties all of them so the next launch rebuilds them |
| Local-only | `favorite`, `tag`, `draft`, `recurring_rule_local` (private recurring rules), `recurring_reminder` (this device's reminder setting per rule: `ruleId`, `isEnabled`, `timeMinutes`) | Exist only here; migrations keep every row |

`recurring_rule` and `recurring_rule_local` have the same columns (ADR 0041: one table per kind, not a
`scope` column). `accountId` is NULL only in `recurring_rule_local` (Any account, draft rules); every
rule has a `categoryId`. `draft` has two nullable columns for drafts of a recurring rule, `recurringRuleId`
(indexed) and `occurrenceDay`; both are NULL for Siri drafts.

Formats: money INTEGER `Amount.rawValue` (a rule's NULL amount is Any amount); dates INTEGER
milliseconds truncated like Automerge timestamps; string lists JSON arrays (a rule's `tags` and
`skippedDates`); calendar days (`CalendarDay`) TEXT `yyyy-MM-dd`. Tags are stored as the transaction's ordered list and as
`transaction_tag` rows for filters and counts. `searchText` holds the folded description, notes, tags and
amounts (`TransactionSearchText`, CoreDomain); FTS5 (trigram) indexes it through triggers.

## Repositories

Each `*RepositorySQLiteImpl` keeps the protocol's behaviour:

1. The store write: one SQL transaction (a split, a batch or a tag rename is all-or-nothing).
2. `ObservedQuery.reload()`: the publisher, or the stream (`updates()`, tags so far), shows the write when the
   method returns.
3. The document write (`SyncableStorageProtocol`).

Steps 1–3 run inside `SyncWriteGate.write`, except for local-only data. Publishers also re-read when
another write touches their tables (`DatabaseRegionObservation`).

- **Transactions:** every `TransactionPredicate` runs in SQL. `getTransactionPage` and `observePage`
  page by key on `(date DESC, id DESC)`. `getTransactionSummary` and `observeSummary` give the count
  plus per-currency income and expense; `getCategoryTotals` gives income and expense per category and
  account (Overview); `getAccountBalances(asOf:)` every account's transactions balance at a past moment.
  No screen sums transactions in memory for a total.
- **Accounts:** `transactionsBalance` is computed on every read (`TransactionQueries.balances`).
- **Tags:** the list is derived (ADR 0040). `tagUsage()` gives used tags (non-draft transactions; the
  parts of a split count once, by `groupId`) and unused local ones. `renameTag` and `removeTag` change every transaction, favorite,
  draft and recurring rule with the tag in one write and save the changed transactions and shared rules
  to the document, one batch each. Transaction, favorite, draft and recurring rule writes normalize tag
  names (`TagName`); tags from the document are kept as stored.
- **Drafts:** local-only (ADR 0037). `deleteDrafts(recurringRuleId:)` removes a rule's drafts in SQL.
- **Recurring rules** (`RecurringRuleRepositorySQLiteImpl`, ADR 0041): one repository over both rule
  tables; its publisher reads both. A shared rule follows steps 1–3 through the gate; a private rule is a
  store write only (no gate, so it works while the document is closed). `saveRule` validates the rule
  (the scope must follow Create as) and moves a rule saved in the other scope, keeping the id: private
  → shared removes an old tombstone and writes the document; shared → private deletes it from the
  document. While a rule is in both tables (a move interrupted halfway), reads show the shared row and
  `deleteLeftoverPrivateCopies` removes the private one. `addSkippedDay`, `deleteAllPrivateRules`. A row
  whose start, end or `generateFrom` day doesn't parse loads as an unsupported rule with the raw strings
  kept, and is written back (and into a recovered document) unchanged.
- **Recurring reminders** (`RecurringReminderRepositorySQLiteImpl`): local-only, one row per rule.
- **Budget lines** (`BudgetLineRepositorySQLiteImpl`, KEEP-076): `saveBudgetLines(_:deletingIds:)` writes
  the upserts and deletes in one SQL transaction, then removes the document tombstones of the written ids
  (`restoreDeleted`), saves them in one batch and deletes the removed ids; `deleteAllBudgetLines` deletes
  the plan. One analytics event per call (`entityCreated` when a save starts a plan, else
  `entityUpdated`; `entityDeleted` for the plan). A row with an unknown `kind` is skipped with a log.
- **Merchant categories** (`MerchantCategoryRepositorySQLiteImpl`, KEEP-104, ADR 0053): one mapping per
  merchant id (`MerchantKey`). `getMerchantCategory(merchant:)` looks the merchant's key up;
  `saveMerchantCategory` upserts, then removes the id's document tombstone (`restoreDeleted`) and saves,
  so a deleted mapping can be learned again; `deleteMerchantCategory(id:)`. Lists are sorted by merchant
  (`localizedStandardCompare`). Analytics: `entityCreated` / `entityUpdated` / `entityDeleted`
  (`merchant_category`). Rows aren't tied to `category`: a mapping to a missing category stays.

## Hydration

`LocalStoreHydrationService.start()` runs from `AppLaunchTasks`, before the document opens.
- **Empty store:** filled from the document in one transaction (`hydrateAll`); in the same transaction,
  favorites are seeded from the transactions if the favorite table is empty (local favorites are kept).
  A failed fill forgets the reflected heads, so a later launch rebuilds fully rather than applying changes.
- **Store with data:** applies what changed since the store last matched the document.
- **Merges:** `LocalStoreChangeApplier` re-reads only the changed entities, or asks for a full rebuild.
  A rebuild replaces the synced tables. It keeps favorites, drafts, unused tags, private recurring rules
  and reminder settings. Changed recurring rules, created and deleted ones included, are always applied
  incrementally (never a reason to rebuild): nothing refers to a rule that `ReferenceRepair` must fix.
- **Default data:** on first launch (and from Settings, `seedDefaultData()`, which restores deleted
  defaults) the categories and accounts in `Resources/` are created. Names come in the first preferred
  language the file has (the Settings language, then the device's; language and region, then language,
  then English: `SeedLanguage`). Accounts take the default currency, which is set from the device's region at
  launch, before the document opens (`SetupDefaultCurrencyIfNeededUseCase`); without one, USD.
  The file order of the categories is the default order (most often logged first, KEEP-118). It's saved as
  this device's category order (`UserDefaults`, `categoryOrder`, the one Reorder changes) unless one is
  already saved, also when the first space opened already has categories. Ids never change (a restored
  default reuses its id); the order isn't stored in the document.
- `storeChangesPublisher` reports what the store took from the document (after hydration, a merge or a
  rebuild); the recurring occurrence generator listens to it.
- `waitUntilHydrated()` returns after the first hydration pass. `waitUntilHydratedOrUnavailable()` also
  returns while the document is unavailable (after `SyncWriteGate` refuses writes) and when its task is
  cancelled: the occurrence generator waits with it, so it still drafts private rules when the space
  can't be opened instead of waiting forever.
- Skipped days of a document rule that aren't `yyyy-MM-dd` are dropped on read and logged
  (`RecurringRuleRecord.logDroppedSkippedDays`); a reminder row with a time outside the day is clamped
  and logged.
- `DocumentRecoveryService` writes shared recurring rules back into a rebuilt document; private ones
  stay local.
- **Budget lines** are always applied incrementally (changed ids are upserted, missing ones deleted),
  never a reason to rebuild, and never repaired: a line whose category is gone stays (the Budgets feature
  hides it). A store holding only budget lines still counts as empty for the first fill.
  `DocumentRecoveryService` writes the lines back into a rebuilt document.
- **Merchant categories** work like budget lines: always applied incrementally, never repaired (a mapping
  whose category is gone stays and reads as no mapping), don't make a store count as filled, and go back
  into a rebuilt document.
- Migration `v4` adds `merchant_category` and empties the synced tables, so the next open fills the store
  from the whole document: a device on an older build recorded versions as reflected without reading the
  new collection.

Projects were removed (ADR 0047): a legacy `Project` root map or `projectId` in the document is
ignored, and migration `v2` dropped the `transaction.projectId` column.

## Tests

`bundle exec fastlane test_package package:SQLiteStore`; on Android, with an emulator running,
`android/scripts/test.sh Services/SQLiteStore` from the repo root. Notable suites:
- `TransactionFilterParityTests`: SQL against `TransactionPredicate.matches`.
- `TransactionPagingTests`, `TransactionAggregateTests` and `AccountBalanceTests`: balance rules.
  `TransactionAggregateTests` also checks every aggregate against the in-memory defaults that test
  doubles get from `TransactionRepository`.
- `LocalStoreMigratorTests`: one group per migration.
- `LocalStoreDiagnosticsTests` (developer builds): the Data Store Inspector's file facts, per-table
  row counts, and content checksums independent of row insertion order.
- `RecurringRuleRepositorySQLiteImplTests`, `RecurringReminderRepositorySQLiteImplTests`,
  `RecurringRuleHydrationTests` (rebuilds keep private rules, incremental apply, recovery).
- `BudgetLineRepositorySQLiteImplTests`; budget lines in `IncrementalHydrationTests`,
  `LocalStoreHydrationServiceTests`, `DocumentRecoveryServiceTests` and `RecordTests`.
- `MerchantCategoryRepositorySQLiteImplTests`; merchant categories in `IncrementalHydrationTests`,
  `LocalStoreHydrationServiceTests`, `DocumentRecoveryServiceTests` and `LocalStoreMigratorTests`.
- The hydration, recovery and write-access suites.
- `LocalStoreRebuildBenchmarkTests`: the SQLite half of a full rebuild at 1k–10k transactions (the
  document read is `DocumentCostBenchmarkTests` in AutomergeStore). Skipped unless
  `TEST_RUNNER_RUN_BENCHMARKS=1`; run it with `configuration:Release`.
