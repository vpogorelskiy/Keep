# 0001. Storage Architecture: SwiftData + Automerge hybrid (NOT Automerge-only)

Status: Accepted. The SwiftData local store is superseded by [0039](0039-local-store-sqlite-grdb.md) (SQLite through GRDB); the hybrid of a local query store plus the Automerge document stands.

**Decision:** Use SwiftData as the local query layer and Automerge as the CRDT persistence/sync layer.

**How it works:**
- On app launch, `SwiftDataHydrationService` reads the Automerge document and populates SwiftData models (`SDTransaction`, `SDAccount`, etc.)
- All repositories are `*RepositorySwiftDataImpl` — they query/write via `ModelContext` (SwiftData)
- Every write also calls `automergeStorage.save(...)` to keep the Automerge document in sync
- iCloud sync works through Automerge's `NSMetadataQuery` + `mergeWithPatches`

**Why not Automerge-only (original plan):**
- Automerge document iteration (`fetchAll`) is O(n) with no predicate pushdown — SwiftData provides native indexed queries
- SwiftData's `@Query` and `ModelContext.fetch` offer better performance for list views
- The hydration approach allows Automerge to remain the source of truth while using SwiftData's query engine

Do not add new repository implementations that skip SwiftData and query Automerge directly.

**Consequence:** Adding a new entity requires:
1. An `SD{Entity}.swift` SwiftData model in `SwiftDataStore`
2. A `{Entity}RepositorySwiftDataImpl` in `SwiftDataStore`
3. Updating `SwiftDataHydrationService` to hydrate the new entity
4. Updating `Container+Storage.swift` to register the new `ModelContainer` schema and repository
