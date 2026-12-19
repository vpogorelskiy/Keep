# 0047. Projects are removed from the app and retired in the file format (2026-11-30, KEEP-116)

Status: Accepted. Updates 0039.

**Decision:**
- The Projects feature is gone: the `Projects` / `ProjectsApi` packages, the `Project` entity,
  `ProjectRepository` and its no-op placeholder, `Transaction.projectId` and `DocumentCollection.project`.
- **File format: retired, not migrated.** The `Project` root map stays a reserved key that nothing
  writes (`DocumentSchema.retiredCollectionKeys`):
  - new documents don't get the map; existing files keep theirs, with its `Project/<id>` tombstones;
  - readers ignore it, and `DocumentChangeExtractor` skips changes to it or its tombstones, so a merge
    from an older build (which creates the empty map when it is missing) doesn't rebuild the local store;
  - a transaction's legacy `projectId` is ignored on read and removed when the transaction is saved
    (field-level diffs delete keys the entity no longer has), as with the category `color` field.
  - `formatVersion` stays `1`.
- **Local store:** migration `v2` drops the `transaction.projectId` column (`ALTER TABLE … DROP COLUMN`,
  rows and their rowids kept, so the search index stays in step). Draft snapshots that still carry
  `projectId` decode as before (unknown keys are ignored).

**Why:** No screen was reachable: nothing created `ProjectsRouter`, and the local store kept no projects
since 0039 (`NoOpProjectRepository`). Keeping the model meant a no-op repository, a column, a document
collection and a contract section for a feature no app has, and the planned Android app would have had
to carry them too. Before 1.0 is the cheapest moment to drop them.

**Rejected alternatives:**
- *Keep the data model, delete only the screens:* leaves the placeholder repository, the pass-through
  `projectId` and the contract text for a feature nobody can use; every new platform would implement it.
- *Strip the `Project` map and `projectId` keys from existing files on open:* a write the user didn't
  ask for, on every file, including shared ones; older builds would re-create the empty map anyway. The
  data is small and harmless where it is, and the open format keeps it readable.
- *Bump `formatVersion`:* older builds already read a missing `projectId` as nil and don't use the map,
  so nothing they do breaks; a bump would lock TestFlight builds out of new files for no gain.
- *Leave the SQLite column in place, unused:* it would keep a dead field in the store's schema and in
  `TransactionRecord`; `DROP COLUMN` is cheap (SQLite 3.35+, iOS 17) and keeps rows.

**Consequence:** A new collection must not reuse the `Project` key. If projects (or something like them)
come back, they are a new design with a new key, not a revival of this one. Contract:
`docs/contracts/sync-document.md` → "Projects are retired".
