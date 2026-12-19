# 0012. Templates merged into Favorites (auto-upsert by description)

Status: Accepted; the auto-upsert by description is superseded by [0066](0066-favorites-saved-by-explicit-selection.md) (KEEP-175): transactions no longer use description, and a favorite is saved with a transaction only when picked or named with the star.

**Decision:** `TransactionTemplate` and the `TemplatesApi` package were removed; `Favorite` is the single "prefill a transaction" entity. Saving a non-draft transaction with a description calls `UpsertFavoriteFromTransactionUseCase` (FavoritesApi), which matches existing favorites by trimmed, case-insensitive description: it updates the match or appends a new favorite (`order = max + 1`). The Favorites screen's segmented control switches **Grid/List** layouts over the same favorites (list = native `List` with swipe-delete and `.onMove` in edit mode). Only **creating** a transaction (including a copy) upserts; editing an existing one never does, so fixing an old transaction can't overwrite a tuned favorite. Transfers map to a favorite with `categoryId == nil` and their `toAccountId`. `Favorite.categoryId` is `String?` in the domain, but `Favorite`'s Codable and `SDFavorite` still store a missing category as `""`, so synced docs stay readable by older app versions that decode it as a non-optional string.

**Why:** Templates and favorites both existed only to prefill new transactions; two entities, two pickers and two screens duplicated the concept.

**Rejected alternatives:**
- Favorites created only explicitly (no auto-upsert) — rejected by the product owner; auto-capture from history is kept.
- Converting existing templates into favorites — rejected: templates were local-only derived data (SwiftData, never synced), so discarding them loses nothing user-authored.
- Generating favorites on CSV import and on SwiftData hydration (as templates were) — rejected: favorites sync via Automerge, so hydration would write to the synced doc on every rebuild and import would flood the grid. Reconfirmed by the product owner on 2026-10-29 after the storage-branch rebase: favorites are already in the synced document, so they are never rebuilt from transactions.
- Adding `SwiftDataStoreSchemaV3` to drop `SDTransactionTemplate` — deferred: the unused model stays in V2 (cleared only in `clearAll()`), avoiding a migration for dead data.

**Consequence:** Creating a transaction overwrites a user-edited favorite with the same description (type, amount, accounts, category, tags). Favorites store one amount, so a transfer's separate `toAmount` is not preserved (the form re-derives it). Drop `SDTransactionTemplate` in the next schema version that is needed for other reasons.
