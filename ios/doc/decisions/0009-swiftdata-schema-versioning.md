# 0009. SwiftData schema versioning (VersionedSchema + SchemaMigrationPlan)

Status: Superseded by [0039](0039-local-store-sqlite-grdb.md): the store is SQLite with `DatabaseMigrator` migrations.

**Decision:** Adopted SwiftData's versioned-schema machinery while there is only one schema version. All 7 `@Model` classes are nested in the `SwiftDataStoreSchemaV1` namespace (frozen, never edit) with public typealiases (`SDAccount = SwiftDataStoreSchemaV1.SDAccount`, etc.) so call sites never reference versioned namespaces. `SwiftDataStoreMigrationPlan` (currently V1-only, empty stages) documents the add-a-version workflow in its doc comment. Container creation moved from `Container+Storage` into `SwiftDataContainerFactory.makeContainer(url:)` in SwiftDataStore, which also owns the recovery path: on any open/migration failure it deletes the store files (`keep.sqlite` + `-wal`/`-shm`) and retries once with a fresh store — safe because repositories dual-write to Automerge and `SwiftDataHydrationService.hydrateIfNeeded()` rehydrates an empty store on launch (emptiness check, not a flag).

**Why:** The container was built from a plain type list with `fatalError` on failure — any future entity change SwiftData couldn't auto-reconcile would crash every existing user at startup. V1 is structurally identical to the shipped schema, so existing stores open as V1 with no migration (verified by `SwiftDataVersioningTests.testExistingUnversionedStoreOpensAsV1`, which creates a store the old way and reopens it through the factory).

**Rejected alternatives:**
- Keeping model classes top-level and only listing them in V1, snapshotting old definitions from git when the first real migration arrives — rejected: nesting now makes V1 frozen from day one and the V2 workflow a mechanical copy, no archaeology under pressure.
- Keeping `fatalError`-only failure handling — rejected: with Automerge as a full dual-written copy, wiping and rehydrating loses nothing, whereas a crash loop at startup is unrecoverable for the user.

**Consequence:** Schema changes must follow the workflow in `SwiftDataStoreMigrationPlan`'s doc comment: new `SwiftDataStoreSchemaV{N}` namespace, re-point typealiases in `SDTypealiases.swift`, append schema + `MigrationStage` (`.lightweight` for additive changes, `.custom` for data transforms), cover the path in `SwiftDataVersioningTests`. Never modify classes inside an existing `SwiftDataStoreSchemaV{N}` namespace. Tests build in-memory containers through the versioned schema via the test helper `ModelContainerFactory.makeInMemory()`.
