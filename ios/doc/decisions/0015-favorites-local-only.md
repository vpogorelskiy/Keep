# 0015. Favorites are local-only (2026-10-30)

Status: Accepted

**Decision:** Favorites are no longer stored in the shared Automerge document. `FavoriteRepositorySwiftDataImpl` writes only to SwiftData (no `SyncWriteGate`, no document writes). Initial hydration (`hydrateAll`, when SwiftData is empty) seeds one favorite per distinct transaction description (trimmed, case-insensitive). The latest transaction by `date`, then `updatedAt`, wins (`FavoriteSeeder`). Full rehydration and incremental updates keep local favorites. "Erase all data" deletes them explicitly.

**Why:** The document is shared, so every participant saw the same favorites, but favorites are personal.

**Rejected alternatives:** Keeping a legacy `Favorite` root map for older clients. It isn't needed, because the app has no released versions yet.

**Consequence:** `DocumentCollection.favorite` and its layout were removed. A `Favorite` map in an existing dev document is an unknown root key: it is never read, and its changes are ignored. Transaction → Favorite mapping lives in CoreDomain (`Favorite.init?(transaction:order:)`, `apply(_:)`, `descriptionKey`), shared by the upsert use case and the seeder.
