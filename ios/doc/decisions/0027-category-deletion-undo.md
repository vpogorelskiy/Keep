# 0027. Category deletion: move or unlink transactions, Undo by snapshot (2026-11-05, Calm Native B9)

Status: Accepted

**Decision:** Deleting a category goes through `CategoryDeletionUseCase` (CategoriesApi; implementation
in Categories). It removes the category with all its subcategories and either moves their transactions
to another category of the same type or leaves them uncategorized. It returns a
`CategoryDeletionSnapshot`: the removed categories plus each affected transaction's original
`categoryId`. Undo, offered by a toast for 6 seconds, restores the categories through
`CategoryRepository.restoreCategories` (removes their Automerge tombstones, then writes them again under
the same ids) and puts the links back.

- Transaction links change through a dedicated batch operation,
  `TransactionBatchOperation.reassignCategory(id:expectedCategoryId:replacementCategoryId:)`. It only
  touches `categoryId`, and only when the row still has the expected value. Deleting expects the
  original id; Undo expects the destination (or `nil`).
- If the category delete fails after transactions were moved, the use case compensates: it restores any
  categories already removed and moves the links back.
- One shared use case instance rejects a second deletion or Undo while one is running.
- After the move, the use case checks that no transaction still links to the deleted categories. The
  compare-and-set skips rows that changed since the fetch, and new ones may have appeared; if any
  remain, it rolls back and reports it, so nothing is left pointing at a deleted category.
- The confirmation is a sheet over the Settings sheet, an exception to "no sheet on a sheet"
  (`.claude/rules/ios/navigation.md`): it is a short decision about the list visible behind it, as a
  destructive confirmation is. A failed Undo keeps its Undo button, since restoring is idempotent.
- The snapshot lives in memory only (`CategoryDeletionFeedback`). Undo is not offered after the toast
  closes or the app restarts.

**Why:** The old alert left transactions uncategorized with no way back, and the plan
(`ios/doc/plans/calm-native/B09-categories.md`) asks for a choice and an Undo. A compare-and-set link
update means Undo never overwrites an edit made in between: a transaction the user re-categorized or
deleted after the deletion keeps that change.

**Rejected alternatives:**
- *Soft delete (a `deletedAt` flag on categories):* every query, picker and the sync format would have
  to filter it, and other platforms would have to learn it. Undo is a short-lived UI affordance, not a
  data-model state.
- *Delaying the actual delete until the toast closes:* the list would have to fake the removal, and
  quitting the app during the toast would lose or half-apply the delete.
- *Undo by re-saving the snapshot's full transactions (`.update`):* overwrites amount, date or notes
  edited in the few seconds between delete and Undo, and resurrects deleted transactions.

**Consequence:** Tombstones are no longer permanent: `restoreDeleted` is a user-reachable path, so a
peer can see a category reappear after it merged the delete (`docs/contracts/sync-document.md`). Any new
operation that rewrites many transactions for a structural change should use a narrow,
expected-value batch operation like `reassignCategory` instead of full `.update`s.
