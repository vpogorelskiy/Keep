# 0013. Keep single-file Automerge sync; harden its merge semantics (2026-10-28)

Status: Accepted

**Decision:** Shared budgets stay a single Automerge `.keep` file synced through iCloud Drive (UIDocument). The merge semantics are hardened instead of replacing the store: iCloud conflict versions are merged into the document; writes are field-level diffs; transaction routing and category placement are atomic field groups (nested maps replaced as a whole); deletes are recorded in a `Tombstones` map (delete wins); tags are stored as sets; derived fields (`childrenIds`, `transactionsBalance`) aren't stored; hydration repairs dangling references deterministically (orphan transactions of deleted accounts or split parents are hidden); repository writes and rehydrations are serialized by `SyncWriteGate`. Details: `ios/doc/archive/SYNC_STORAGE_PLAN.md`; file format: `docs/contracts/sync-document.md`.

**Why:** The S1 spike showed iCloud can't share a package (`.keep` folder) as one unit, and Google Drive/Dropbox would show it as a plain folder anyway. A single file works with every provider; Automerge already gives a CRDT, but the store used it in ways that lost data (no conflict-version merge, whole-entity rewrites, list-based tags).

**Rejected alternatives:**
- Op log of immutable files + snapshots in a shared `<Name>.keep/` package (the 2026-10-27 plan): can't be shared as a unit via iCloud; appears as a folder on other providers.
- Stable Automerge actor id per install: a reused id (backup restore onto another device, keychain after reinstall, erase + reset) can cause duplicate-sequence merge failures; benefit is only debugging/size. Keep a random actor per launch.
- Storing atomic groups as one encoded scalar (JSON/bytes): a nested map replaced wholesale gives the same atomicity and keeps values as native Automerge types.

**Update (2026-10-29): incremental rehydration.** The earlier rejection of patch-based rehydration was wrong: the reference repair needs only the id sets and parents, and SwiftData already has those. Merges now report the entities they touched (`DocumentChanges`, built from merge patches by `DocumentChangeExtractor`). `SwiftDataChangeApplier` (now `LocalStoreChangeApplier`, ADR 0039) re-reads only those, applying the same `ReferenceRepair` rules. It falls back to a full rebuild when:
- the change is unknown;
- an account or category was created or deleted (project changes are ignored since projects left the local store, ADR 0039);
- a split child became top-level.

Reading 10 changed transactions takes ~12 ms at any document size; a full read takes 8–15 s at 5k–10k transactions (Debug, simulator). These are the numbers before the fast read (update of 2026-11-17 below).

**Update (2026-10-29): append-and-compact saves.** `KeepDocument` writes the previous file bytes plus the changes since the last write (`IncrementalDocumentEncoder`), and compacts with a full save periodically and on background.
- Rejected: debouncing saves. It leaves a crash window where SwiftData holds an edit the document doesn't.
- `encodeNewChanges()` isn't used: any other `save()` resets its marker. The encoder tracks the heads of the last write instead.

Multi-entity writes use one document save each: `deleteBatch`, `deleteCategories(ids:)`, `updateFavorites(_:)`, and `performBatch` for account deletion.

**Review follow-ups (2026-10-30):** Tombstones are read from every conflicting `Tombstones` map (documents from before tombstones can get one map per device). "Seed default data" removes the tombstones of the default category/account ids it re-inserts (`restoreDeleted`), so deleted defaults come back; transaction tombstones are never removed. Collection names are `DocumentCollection` (StorageApi) cases; raw values are the file-format root keys.

**Update (2026-11-17): fast full read (KEEP-095).** The full read was slow in the decoding, not the parsing: `Document(data)` loads a 10k-transaction file in ~130 ms. Before decoding, each entity was copied into a scratch document to undo the storage layout. `AutomergeDecoder` then looked up every container's path from the root and made one locked Automerge call per value. `AutomergeEntityReader` now copies each entity into Swift values instead (`DocumentValue`: one `mapEntries` call per map, so about three per transaction). It undoes the layout on those values and decodes them with `DocumentValueDecoder`, which follows `AutomergeDecoder`'s conversion rules (parity tests against the old reader). Release, simulator, 10k transactions:
- full read: 11.8 s → 0.5 s;
- 10 changed transactions: 9 → 0.5 ms.

A broken entity now fails only its own id. A full rebuild is now led by the SQLite write (~1.7 s at 10k, ADR 0039). Account and category create/delete still fall back to it. At about 2.2 s per such change with 10k transactions, that is accepted; an incremental path isn't planned. The file format is unchanged.
- Rejected: reading only the file's tail (the change chunks appended since the last load). Another device's compaction rewrites the whole file, iCloud conflict versions diverge instead of extending it, and UIDocument/iCloud transfer the whole file anyway. It would save at most ~150 ms per incoming update, which wasn't the bottleneck.
- Rejected: replacing Automerge with a custom operation log. The `.keep` file already is one (a compacted history plus appended change chunks, merged by change hash). A custom log would need hand-built concurrent merge, clocks, last-writer-wins, tombstones, atomic groups, compaction and a migration of every file, and it wouldn't have removed the slow decode. Revisit only if the Flutter/Android port (KEEP-046) lacks usable Automerge bindings.
- Rejected: mapping each entity type by hand instead of a `Decoder`. A new field could be dropped silently, and legacy handling (retired account types, categories without `type`) lives in the types' `init(from:)`.

**Consequence:** Any new entity type must be added to `DocumentCollection`, and handled in `LocalStoreChangeApplier` (SQLiteStore, ADR 0039); fields that must change together or are derived go in `DocumentSchema.layout(for:)`. Google Drive support will need a conditional upload (revision/ETag) + merge-retry, the equivalent of the iCloud conflict-version merge.

**Update (2026-11-30, KEEP-116):** Projects are retired (ADR 0047). Changes to the legacy `Project` map
or its tombstones are skipped by `DocumentChangeExtractor`, so they no longer count as unknown changes.

**Update (2026-12-13, KEEP-173): no split parents.** A split is now its parts, which share a plain `groupId` field (ADR 0067). There is no `childrenIds` to derive and no parent to repair or hide orphans of, so the "split child became top-level" fallback to a full rebuild is gone: `LocalStoreChangeApplier` deletes the changed ids that are gone and writes the others.

**Update (2026-12-14, KEEP-127):** The file is reached through a storage-provider seam (ADR 0073):
AutomergeStore keeps the document and the merge, and the iCloud file layer moved to `AppleFileStorage`. The
conditional upload with merge-retry named above is part of that seam (`SpaceFile.write(expecting:)`).
