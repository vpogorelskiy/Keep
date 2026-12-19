# 0040. The tag list is derived from transactions (2026-11-16, KEEP-089)

Status: Accepted

**Decision:** Tags have no entity of their own in the shared document. The tag list is **derived**: the
distinct tags of top-level transactions, each with the number of transactions using it, plus tags created
on this device that no transaction uses yet (the local-only `tag` table). `Transaction.tags` stays a set of
names (decision 0013), so the file format doesn't change.

- **What counts as a use:** top-level transactions only (`parentId IS NULL`). A split keeps its tags on
  the parent; new and edited splits write none on their parts. Parts saved by older builds may still carry
  tags: counts ignore them, editing the split moves them to the parent, and the CSV export writes the
  parent's tags (plus any a part still carries) on every part's row, so a re-import puts them back on the
  parent. Transactions that `ReferenceRepair` drops never reach the store, so they can't count. Drafts and
  favorites are local (decisions 0015, 0037) and never count.
- **Names:** one rule, `TagName` in CoreDomain: whitespace and newlines trimmed, lowercased with the
  root locale's full Unicode rules (Foundation's `lowercased(with: nil)`, which matches Kotlin's
  `lowercase(Locale.ROOT)` including the Greek final sigma; the standard library's `lowercased()`
  doesn't), then Unicode NFC; an empty result is not a tag. Every entry point
  applies it (tag picker, Add Transaction chips and prefill, voice input and Siri, CSV import, favorites),
  and the transaction, favorite and draft writes in SQLiteStore apply it again as a backstop. Tags read
  from the document are not rewritten: one another app wrote as "Coffee" shows as its own tag, and the
  user can rename it to its normalized spelling (unless that tag exists: see the KEEP-090 update below). The rule is part of `docs/contracts/sync-document.md`.
- **Rename and delete** (`TagRepository.renameTag` / `removeTag`) change, in one store transaction, every
  transaction with the tag and the local-only places that keep tag names (favorites, drafts, the
  unused-tag table); then the changed transactions go to the document in one batch through
  `SyncWriteGate`. The repository merges a rename onto an existing tag (tags are a set), but the app
  never asks it to: see the KEEP-090 update below. The use cases then update
  the device-only recent tags (UserDefaults). Failures are thrown to the caller.
- **The list updates live:** `ObserveTagsUseCase` publishes `TagRepository.tagUsagePublisher`, which
  re-reads when the transaction, tag-row or unused-tag tables change, so a tag added on another device
  appears once sync applies the change.

**Why:** The old list was a device-only table that only `CreateTagUseCase` filled. Tags on transactions
already sync, so a tag a family member created showed on synced transactions but never appeared in the
picker or in Settings › Tags. Deleting a tag looped over transactions one update at a time and could stop
halfway. Names were lowercased in some places only (the picker, the recent tags, the unused-tag table),
not for tags set through the transaction form, prefill, voice, Siri or CSV import, so "Coffee" and
"coffee" could become two tags.

**Rejected alternatives:**
- **A `Tag` root map keyed by id, with transactions holding tag ids.** It changes `Transaction.tags` (a
  contract change and migration Android must implement too). Concurrent offline creates of the same name
  produce two ids that need merge logic, and references can point at deleted tags. CSV import, voice and
  Siri would need name → id lookups. Its gains (cheap rename, tag metadata) aren't needed today.
- **A `Tag` root map keyed by name, with transactions keeping names.** Two sources of truth: a tag can be
  on a transaction but not in the map, so the list still needs the union. All it adds is syncing unused
  tags.
- **Normalizing tags read from the document** (rewriting on hydration): the store would no longer mirror
  the document, and every device would rewrite other devices' data on read.
- Revisit only if tags get properties of their own (color, order, archived). Then the name-keyed map is
  the safer migration.

**Consequences:**
- Unused tags stay on the device that created them until a transaction uses one.
- An offline edit that uses an old name after a rename or delete brings that name back after sync. It
  shows in the list with its count and can be renamed again.
- A rename whose document write fails after the store write succeeded: `SyncWriteGate` rebuilds the store
  from the document, so transactions get the old name back while the local-only favorites, drafts and
  unused-tag row keep the new one. Both names show in the list and the rename can be retried; the error
  reaches the caller and recent tags aren't touched. This is the same trade-off as every repository write
  (decision 0033).

**Update (KEEP-090, 2026-11-19): tags are never merged.** `RenameTagUseCaseImpl` refuses a name another tag
already has (`TagNameError.alreadyExists`), checked against `TagRepository.tagUsage()` before any write, and
Settings › Tags checks its live list first and asks for another name in the same alert. Renaming to the same
name does nothing. The repository's merge stays only as the outcome of a race: a tag with the new name
arriving by sync between the check and the write.
- Rejected: **merging after a confirmation** ("Merge into “family”?", drawn in the first KEEP-090 Penpot
  boards). The product owner decided merging isn't needed: a rename onto an existing name is refused and the
  user is asked for a new one.
- Consequence: a tag another app wrote with a different spelling ("Coffee" next to "coffee") can't be folded
  into the normalized one by renaming; the user can delete one of them or rename it to something else.

**Update (KEEP-173, 2026-12-13): splits are their parts.** There is no parent record any more (ADR 0067): every part of a split carries the split's tags, and a split counts as one use (`COUNT(DISTINCT COALESCE(groupId, id))` over non-draft transactions). The CSV export writes each part's own tags; an import gives every part of a split the union of its rows' tags. The rule above about tags on parents and on parts of older builds no longer applies.
