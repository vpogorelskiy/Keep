# 0053. Apple Pay merchant categories are learned from confirmations and stored in the shared document (2026-11-30, KEEP-104)

Status: Accepted.

**Decision:**
- Saving an Apple Pay draft in the transaction form as an expense with a category the merchant doesn't
  get yet (it has none, or another one) **asks** "Always use <category> for <merchant>?" (Always Use /
  Only This Time), after the card's account question when both apply. Always Use records
  "merchant → category" (`MerchantCategory`); Only This Time changes nothing. The merchant is the
  draft's original Wallet merchant (`TransactionDraft.walletMerchant`), not its description, which the
  user may have edited. The next Apple Pay draft from that merchant gets the category. Nothing is asked
  when the merchant already gets that category, for a split (several categories), or when a draft is
  confirmed from the list without the form (its category came from the mapping or it has none).
- The mappings live in a **new root collection `MerchantCategory` of the shared document**, so everyone
  in the Space shares them; the latest confirmation wins, also between family members. The user can
  change or delete a mapping on the Merchants screen (Settings › Apple Pay › Merchants).
- **Deterministic ids:** the lowercase hex SHA-256 of the normalized merchant (whitespace trimmed and
  collapsed, root-locale lowercase, NFC; `MerchantKey`, rule and test vectors in
  `docs/contracts/sync-document.md`). Two devices that learn the same merchant offline write one entity.
  The fields are one atomic group (`value`: `merchant`, `categoryId`), so a merge keeps one device's
  whole mapping. There is no timestamp: Automerge, not a stored time, decides which concurrent write
  wins, and nothing shows or sorts by when a mapping was learned.
- Matching is exact after normalization. Wallet sends the payment terminal's descriptor (store codes,
  abbreviations, cut at a fixed length; KEEP-027), stable per store, so each store branch is learned on
  its own.
- **Writes only when the category changes**: the document keeps every change, so confirming a payment
  with the category it already has writes nothing.
- **Deleted categories:** a mapping to a missing category reads as no mapping and isn't cleaned up, so
  undoing the category delete (ADR 0027) brings it back. Deleting a category into another one doesn't
  move its mappings: that would be another write for Undo to revert, for a mapping the next confirmation
  sets again anyway.
- **Delete, then relearn:** deleting a mapping tombstones its id; learning the merchant again removes the
  tombstone first (`restoreDeleted`), then writes, as budget lines do.
- The collection was added after documents existed, so it `mergesConflictingMaps` (like `RecurringRule`
  and `BudgetLine`). Locally it is the synced table `merchant_category`; migration `v4` creates it and
  empties the synced tables, so the next open fills the store from the whole document (a device on an
  older build marks versions as reflected without reading this collection).

**Why:**
- Asking (user, 2026-11-30): the mapping is shared, so a one-off purchase (a gift at the supermarket)
  silently changing everyone's next drafts would surprise; it also matches the card → account question
  (ADR 0046). Drafts are reviewed anyway, so a mapping only pre-fills.
- A mapping points at the Space's shared categories, and family members shop at the same stores: what
  one person teaches helps everyone. It exposes nothing new: the merchant is already in the shared
  transaction's note.
- No released app reads this collection yet. Older builds (TestFlight, development) still open the file
  and ignore the unknown root key; migration `v4` covers the one case where that matters: a store filled
  before the collection existed, whose reflected versions would otherwise skip mappings learned meanwhile.

**Rejected alternatives:**
- *Learning silently from every confirmation:* no friction, but a one-off category overwrites a shared
  mapping without anyone noticing.
- *Device-only storage (like card → account mappings, ADR 0046):* each family member would teach every
  merchant again, and a mapping would point at shared categories from outside the shared file.
- *Deriving the mapping from transaction history* (the last Apple Pay transaction per merchant): it
  can't support changing or deleting a mapping without editing transactions, needs the merchant stored
  on transactions, and costs a query per payment.
- *Random ids:* two devices learning the same merchant offline would create duplicates that a reader
  must resolve, and the per-merchant lookup would need a scan instead of a key.
- *A smarter key (stripping store codes, prefix matching):* guesses about descriptor formats that vary
  by bank and country; revisit with beta data. Exact matching is predictable, and the Merchants screen
  shows the descriptor as sent so people recognize it.
