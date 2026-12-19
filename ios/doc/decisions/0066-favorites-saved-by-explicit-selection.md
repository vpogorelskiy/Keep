# 0066. Transactions don't use description; favorites are saved only from the star (2026-12-13)

Status: Accepted (KEEP-175). Supersedes the auto-upsert part of 0012.

**Decision:**
- Add Transaction no longer reads or writes `Transaction.description`. This is the first step towards removing
  the field. A favorite (a Home or Favorites tap, or one picked with the form's star) fills the type, accounts,
  amount, category and tags, but not the description. `AddTransactionPrefill` has no `description` or
  `favoriteId` any more.
- `Favorite.description` stays: it is the favorite's name, shown on its cell. The star sheet's "Use “…”" names a
  new favorite. It is never written into the transaction.
- The star is filled while the user has picked a favorite or entered a new name with the star in this form, on
  Add or Edit. Saving the transaction then saves that favorite through `SaveFavoriteFromTransactionUseCase`
  (FavoritesApi):
  - A picked favorite (`.existing(id:)`) is updated **by id** from the saved transaction: type, amount (0 means
    no amount), accounts, category and tags. Its name, color and order stay. A favorite deleted meanwhile is
    skipped and logged, not recreated.
  - A new name (`.new(name:)`) creates a favorite with that name at the end of the list.
  - The favorite is saved after the transaction, within the same save, so Save stays off while it runs. A
    failure leaves the transaction saved, is logged and tracked (`favorite`, `create` or `save`), and shows the
    closing toast "Couldn't save the favorite". A Repeat failure toast takes precedence over it.
- A form opened any other way starts with the star off and saves no favorite: a favorite tap, Edit, Copy, voice
  and draft confirmation. A transaction is never matched back to the favorite it came from or was saved with.
- **Edit** loads the stored description of an older transaction and saves it back unchanged; nothing in the form
  shows or changes it. **Copy** is a new transaction, so it has no description.
- The synced document still has `description` (`docs/contracts/` unchanged).

**Why:** A favorite's name went into the transaction's description, and every new transaction was upserted into
the favorite with the same description (0012). So a Home tap on "Groceries (any amount)" highlighted the star,
and saving at 10 turned the favorite into "Groceries 10". Favorites changed without the user choosing that.

**Rejected alternatives:**
- Keep the auto-upsert by description, or match by the favorite the prefill came from (`favoriteId`): either way
  a plain favorite tap still rewrites the favorite. The user decided that only an explicit star choice saves one.
- Pre-select the star on a favorite tap: that brings the same overwrite back through the star.
- Remove the star sheet's "new name": rejected by the user; naming a favorite while entering a transaction stays.
- Drop the description of older transactions on Edit: it would silently change their title in the list; they keep
  it until the field is removed from the model and the format.
- Save the favorite in a fire-and-forget task after the sheet closes (as the upsert did): a failure could then reach
  only the log, while the favorite is now something the user explicitly asked for.

**Consequence:**
- New transactions have no description. A list row then shows its category as the title. A Repeat rule
  saved from the form is unnamed, and shows its category's name in the list and in reminders.
- `Favorite.descriptionKey`, `init?(transaction:order:)` and `apply(_:)` remain only for `FavoriteSeeder`, which
  seeds favorites from old transactions' descriptions on the first hydration of an empty store. Remove them with
  the field.
- Recurring occurrences still write their rule's name into `description` (Recurring); that also goes with the field.
