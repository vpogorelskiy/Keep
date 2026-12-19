# 0067. A split is stored as its parts, linked by `groupId` (2026-12-13, KEEP-173)

Status: Accepted

**Decision:** A split transaction has no record of its own. It is stored as its parts: ordinary
`Transaction`s that share a `groupId` (a fresh random UUID per split). `Transaction.parentId`,
`childrenIds` and `hasChildren` are gone from CoreDomain, the SQLite `transaction` table (migration `v5`)
and the shared document (`groupId` is a plain field).

- **Shared fields:** every part stores the same type, account, date, description, note and tags; only
  the category and amount differ. Parts can still disagree after concurrent edits on two devices. Then
  `Transaction.mergedSplit` (TransactionsApi) takes type, account and date from the earliest-created part, the
  longest description and note (a tie goes to the earliest part) and the union of the tags, so nothing
  a device added is lost. Saving from the split form writes them the same on every part again.
- **Saving:** `SaveGroupTransactionUseCase.execute(groupId:parts:isEditing:)` stamps the `groupId` on
  every part. A new split only creates parts; an edit updates the kept parts, creates new ones and
  deletes the removed ones, in one `performBatch`. The `groupId` stays the same on edit. A draft
  confirmed as a split saves its first part under the draft's occurrence id, so the recurring runner
  never generates that day again; the other parts and the `groupId` get fresh ids.
- **Deleting:** deleting a part deletes only that part (no parent to repair). Deleting a split row
  deletes every part with its `groupId` (`DeleteTransactionUseCase.execute(groupId:)`), in one batch.
- **The Transactions list merges** the parts it fetched into one split row (`SplitRowMerger`): total
  amount, no category, split icon, the shared fields. The merge key is `groupId` + day + type + accounts;
  parts that disagree on those become a row each, and editing either saves the whole split consistent
  again. The first row of a split has the `groupId` as its id (tap, delete, copy and favorite pass it).
  With a category filter (the Overview drill-down) nothing merges: the list shows the matching parts,
  and tapping one opens its split. Search merges a split only when the results hold all its parts (an
  amount can match one part); otherwise the matching parts show alone, so the search totals match the
  rows.
- **Totals, balances, budgets and Overview** count every non-draft row once: there is nothing to skip.
  The tag list counts a split once (`COUNT(DISTINCT COALESCE(groupId, id))`, decision 0040).
- **CSV:** the `groupId` column carries the parts' `groupId`; export writes every part. An imported split
  gets a fresh `groupId` and, on every part, the earliest row's date, the longest description and note
  and the union of the tags.
- **No conversion of existing data** (no releases yet, decision with the user): documents written by
  older builds keep their parent records, which then read as plain transactions with the total, and
  their parts as a split row. Migration `v5` renames the SQLite column, drops `childrenIds` and empties
  the synced tables so the next open rebuilds them from the document (storage rules).

**Why:** The parent record helped SwiftData fetch splits; with SQLite (KEEP-045) it was only a cost:
`isParentTransaction` / `isChildTransaction` predicates and `parentId IS NULL` in every total and in the
tag list, `childrenIds` rebuilds on every sync change (`LocalStoreChangeApplier`, `ReferenceRepair`), a
parent amount to repair when a part was deleted, and a parent and its parts that could disagree after
concurrent edits (a part deleted on one device, the parent's total edited on another). Without the
parent, each part is self-contained, so sync merges and deletes need no special case, and the file
format is simpler for the Android app.

**Rejected alternatives:**

- **Keep the parent record** (status quo): every reader of the file has to know which rows to skip, and
  the derived `childrenIds` and the parent total need repairing after merges.
- **A `SplitGroup` collection** in the document holding the shared fields: a second entity to keep in
  step with its parts (tombstones, orphans, a new root map for every platform), for fields that fit on
  the parts.
- **`groupId` = the draft's occurrence id** for a confirmed recurring draft: the runner and
  `isTransactionDeleted` would then have to look up groups as well as ids. The first part takes the
  occurrence id instead.
- **The longest tag list** when parts disagree: it would drop a tag one device added at random; the union
  keeps every tag.
- **Merging in SQL** (a grouped query for the list): the list pages and searches by row, and the merge
  depends on the filter (none with a category). Merging the fetched rows in the ViewModel is cheap and
  always matches what is shown.
