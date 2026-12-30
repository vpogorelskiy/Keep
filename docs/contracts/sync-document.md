# Contract: the synced Automerge document (`.keep`)

Every platform that opens a space (the user's data file, shared or not) reads and writes this file, so its layout is a contract.
The iOS code is the source of truth; keep this page in step with it. `SyncDocumentContractTests`
(`shared/Packages/Services/AutomergeStore/Tests/`) build a document from this layout with raw Automerge calls and
check what the writer stores; another platform can port them. They also run on Android, where the shared Swift code
builds with Skip, and `CrossPlatformRoundTripTests` there read a file written on iOS and merge one written on Android
(ADR `ios/doc/decisions/0077-automerge-core-on-android.md`). How the file is stored (iCloud Drive, Google Drive)
doesn't change the format (iOS decision `ios/doc/decisions/0073-storage-provider-seam.md`).

| Topic | iOS source |
|---|---|
| Root collections | `shared/Packages/Services/StorageApi/Sources/StorageApi/DocumentCollection.swift` |
| Field groups, sets, derived fields | `shared/Packages/Services/AutomergeStore/Sources/AutomergeStore/Document/DocumentSchema.swift` |
| Deletes | `shared/Packages/Services/AutomergeStore/Sources/AutomergeStore/Document/Tombstones.swift` |
| Money | `CoreDomain.Amount` (decision `ios/doc/decisions/0014-money-amount-int64.md`) |
| Budget lines | `CoreDomain.BudgetLine` |
| Merchant categories, merchant ids | `CoreDomain` `MerchantCategory`, `MerchantKey` (decision `ios/doc/decisions/0053-merchant-categories-in-the-document.md`) |
| Recurring rules, occurrence ids | `CoreDomain` `RecurringRule`, `RecurrenceSchedule`, `CalendarDay`, `OccurrenceID` (decision `ios/doc/decisions/0041-recurring-rules.md`) |

## Layout

- One Automerge document per space, stored as a single file (extension `.keep`), synced through the
  user's cloud drive. Not a package or folder (decision 0013).
- **File type:** extension `.keep`. On Apple platforms the type identifier is `com.vpogorelskiy.keep-document`;
  Android and Google Drive match files mainly by MIME type. The Android app creates a space as
  `application/octet-stream` and lets the user open a document of any type: providers report different types for `.keep`.
  Nothing about the file's content depends on the extension.
- Root maps, one per collection, keyed by entity id: `Account`, `BudgetLine`, `MerchantCategory`,
  `RecurringRule`, `SpendingCategory`, `Transaction`. These keys are part of the format and never change.
- Each entity is a nested map with one key per field. Scalars are Automerge values: strings, timestamps,
  and money as `Int` (see Money).
- **Atomic groups:** fields that must change together are stored as one nested map replaced as a whole:
  - `Transaction.routing`: `type`, `fromAmount`, `toAmount`, `fromAccountId`, `toAccountId`;
  - `SpendingCategory.placement`: `parentCategoryId`, `type`;
  - `BudgetLine.value`: `amount`, `currencyCode`;
  - `MerchantCategory.value`: `merchant`, `categoryId`.
  - `RecurringRule.routing`: `type`, `amount`, `accountId`;
  - `RecurringRule.schedule`: `frequency`, `interval`, `startDate`, `endDate`.
- **Sets:** `Transaction.tags`, `RecurringRule.tags` and `RecurringRule.skippedDates` are stored as sets
  (`{ "<value>": true }`), not ordered lists.
- **Tag names:** writers store each tag normalized: whitespace and newlines trimmed, lowercased with the
  root locale's full Unicode rules (Kotlin `lowercase(Locale.ROOT)`: "İ" becomes "i" + U+0307, a final
  "Σ" becomes "ς"), then Unicode NFC; an empty result is not a tag. So "  Café\n" is stored as `café`. Readers keep tags as stored (a tag another app wrote unnormalized is
  shown as is until the user renames it; a rename onto a name another tag already has is refused, tags
  are never merged, ADR 0040). There is no tag entity: the tag list is the distinct tags of
  transactions, a split counting once (iOS: `TagName`, decision `ios/doc/decisions/0040-derived-tag-list.md`).
- **Splits:** a split has no record of its own. Each part is a `Transaction` with the split's `groupId`
  (string, a random UUID per split; absent on other transactions), its own `categoryId` and amount, and
  the same `type`, accounts, `date`, `description`, `notes` and `tags` as the other parts. Writers store
  those shared fields on every part. When parts disagree (concurrent edits), readers take type, accounts
  and date from the earliest-created part (`createdAt`, then id), the longest `description` and `notes`
  (a tie goes to the earliest part) and the union of the tags. Totals and balances count every part;
  apps may show the parts as one row (iOS: decision `ios/doc/decisions/0067-splits-are-their-parts.md`).
  Documents from builds before KEEP-173 can hold a parent record (no `groupId`, the total) and parts
  with a `parentId` key: they are not converted, and readers ignore `parentId` and `childrenIds`.
- **Derived fields are not stored:** `Account.transactionsBalance` (from transactions). Readers recompute it.
- **Deletes:** the root map `Tombstones` holds `"<Collection>/<id>"` → deletion time. Writes to a
  tombstoned id are refused and reads skip it, so a delete wins over a concurrent edit. Read every
  conflicting `Tombstones` map (old documents can have one per device). The same applies to the
  `RecurringRule`, `BudgetLine` and `MerchantCategory` root maps (see their sections).
- **Account types:** `Account.type` is one of `cash`, `bankAccount`, `savings`, `eWallet`,
  `creditCard`, `loan`, `investment`, `other`. `debitCard` is retired and reads as `bankAccount`; any
  value a reader doesn't know reads as `other`, so an account never fails to load because of its type
  (iOS: `AccountType.init(storedValue:)`).
- **Restoring a deleted entity** removes its tombstone entry and writes the entity again under the same
  id. iOS does this when re-seeding defaults and when the user taps Undo after deleting a category
  (decision `ios/doc/decisions/0027-category-deletion-undo.md`). A peer that merged the delete sees the
  entity reappear; readers must not treat a missing tombstone as "never deleted".
- **Default categories and accounts:** an app may seed a new space with defaults under fixed ids (iOS:
  `shared/Packages/Services/SQLiteStore/Sources/SQLiteStore/Resources/DefaultCategories.json` and
  `DefaultAccounts.json`; names per language, the same ids on every platform). Their display order (the
  file order) is app data, not part of the document: categories carry no order field, and a manual order
  is the device's own.
- **`SpendingCategory` fields:** `name`, `icon`, `placement` (above). The legacy `color` field is gone:
  iOS doesn't read it, and saving a category removes the key (field-level diffs delete keys the entity
  no longer has). Categories not edited since may still carry it; readers ignore it.
- **Format version:** the root key `formatVersion` (`Int`) is written into new documents (currently `1`).
  A document without it is version 1. A reader must never write the key into an existing file. iOS checks
  it for files opened from outside the app and doesn't open a higher version (it shows "Update Keep to Open
  This Space"); the linked or local file isn't checked when it opens yet
  (decision `ios/doc/decisions/0038-shared-access-incoming-files-classified-never-merged.md`).
- **Unknown root keys are ignored** (e.g. a legacy `Favorite` map: favorites are local-only since
  decision 0015).
- **Projects are retired** (iOS decision `ios/doc/decisions/0047-remove-projects.md`). Older files can
  hold a `Project` root map and `Project/<id>` tombstones, and builds from before the removal create the
  empty map when it is missing. Writers don't create the map in new documents and never write to it;
  readers ignore it, its tombstones and changes to either. A transaction's legacy `projectId` field is
  ignored on read; saving the transaction removes the key (as with the category `color` field).
- **Drafts aren't in the document.** Transactions waiting for review (saved by Siri, or a due
  occurrence of a recurring rule) are kept on the device that made them (iOS decisions 0037, 0041).
  Writers don't set `isDraft` to `true`. A legacy `isDraft: true` from test builds may still be present:
  iOS loads such a transaction but leaves it out of lists and balances; other readers should do the same.

## Recurring rules

The root map `RecurringRule` holds the **shared** recurring rules, keyed by rule id (iOS decision 0041).
**Private** rules (one device only) and each device's reminder settings never enter the document.

Which rules are shared follows "Create as": a rule with `addAutomatically` (Create as Transaction) is
shared, a draft rule (Create as Draft) is private. So every rule in the document has
`addAutomatically: true`, an account, a category and an amount, and a draft rule is never in the
document: writers must not save one there. (iOS doesn't check the flag on rules it reads: one with
`addAutomatically: false` anyway makes drafts. A rule without `routing.accountId` or `categoryId`
doesn't load: iOS logs and skips it.)

Every rule, private or shared, has a category. Only a private draft rule may have Any account (no
account: picked when confirming) and Any amount; an amount needs an account, whose currency it is in,
so a rule without an account has no amount.

| Field | Type | Meaning |
|---|---|---|
| `id` | string | The rule id (also the map key) |
| `routing.type` | string | `expense` or `income` |
| `routing.amount` | `Int` | Money (see Money). Always written: every rule here is automatic, which needs a fixed amount (Any amount is for private draft rules only) |
| `routing.accountId` | string | The account an expense leaves or an income arrives in. Always written (Any account is for private draft rules only) |
| `categoryId` | string | The occurrences' category. Always written |
| `description` | string | The rule's name, also its occurrences' description (empty = none) |
| `tags` | set of strings | Copied to occurrences |
| `createdBy` | string, optional | Sharing name of the member who made the rule; automatic transactions carry it |
| `schedule.frequency` | string | `daily`, `weekly`, `monthly` or `yearly` |
| `schedule.interval` | `Int` | Repeat every `interval` units, 1 to 999. A value outside that range loads as unsupported (listed, never scheduled); writers must not save one |
| `schedule.startDate` | day | The first occurrence |
| `schedule.endDate` | day, optional | The last day an occurrence may fall on, inclusive |
| `generateFrom` | day | No occurrence before this day is generated |
| `addAutomatically` | bool | Always `true` here (see above): occurrences are normal transactions instead of drafts. Requires an account and a fixed amount |
| `skippedDates` | set of days | Days whose draft was deleted ("Skip"): never generated again |
| `createdAt`, `updatedAt` | timestamp | `createdAt`'s time of day is the occurrences' time of day |

- **Days** are calendar days without time or time zone, stored as strings `yyyy-MM-dd` (four-digit
  year). A rule falls on the same days wherever the device is.
- **Schedule:** occurrence n (0 is the start) is `startDate` + n × `interval` days (daily), weeks
  (weekly), months (monthly) or years (yearly), always counted from the start, never from the previous
  occurrence. A day past the end of a month is clamped to its last day: monthly from 31 Jan gives
  28/29 Feb, then 31 Mar; yearly from 29 Feb gives 28 Feb in common years. The schedule ends at
  9999-12-31: a later day has no four-digit-year form (and so no occurrence id) and isn't generated.
- **Ended:** a rule whose `endDate` is before today generates nothing.
- **Generation** (every device that has the rule): the due days in
  [max(`generateFrom`, `startDate`), min(today, `endDate`)], the latest 12 only. A day is skipped when it
  is in `skippedDates`, when a transaction (or local draft) with its occurrence id exists, or when that id
  is tombstoned (`Tombstones` key `Transaction/<id>`). Otherwise the device saves a local draft, or, for
  `addAutomatically`, a transaction with the occurrence id.
- **`generateFrom`** is set to the creation day for a new rule, and moved forward when an edit changes
  the schedule or any field of the occurrence id (type, amount, account, category), so past due days
  aren't created again under new ids. Writers must do the same.
- **Unknown values:** a `type` or `frequency` a reader doesn't know (e.g. a `transfer`, or a frequency
  from a newer app), an `interval` outside 1...999, or a start, end or `generateFrom` that isn't a valid
  day must not drop the rule: it loads as unsupported, keeps the stored values unchanged on save (the
  raw strings of unreadable days included) and generates nothing. iOS lists it without a next date and
  lets the user delete it, not edit it. A skipped day that isn't valid is ignored (iOS logs it and leaves
  it out when it saves the rule again).
- **Untrusted numbers:** bound `interval` before computing with it (a huge value would overflow day
  arithmetic).
- **Deletes:** the tombstone `RecurringRule/<id>`. Transactions a rule already added stay.
- **Conflicting root maps:** documents made before this collection existed don't have the map, so two
  devices may each create it offline. A merge then keeps both maps as conflicting values of the root key
  `RecurringRule`. Readers must read every conflicting map (the visible one wins for an id in several);
  writers write to the visible one. Same as `Tombstones`. There is no format version bump.
- **Moving a rule** between private and shared keeps its id: private → shared removes a tombstone of
  that id, if any, and writes the rule; shared → private tombstones it.

### Occurrence ids

A rule's occurrence on a day (its draft, or the transaction it becomes) has a deterministic id built
from the payment, not from the rule, so every device and every member computes the same one and
concurrent generation merges into one transaction. Reproduce it exactly:

1. Build the name `"<day>|<type>|<amount>|<accountId>|<categoryId>"`:
   - `day`: the occurrence day, `yyyy-MM-dd`;
   - `type`: the stored `routing.type` (`expense` / `income`);
   - `amount`: the stored integer `routing.amount` (ten-thousandths, base 10, `-` for negatives, no
     padding or separators), or the empty string for Any amount;
   - `accountId`: `routing.accountId` as stored, or the empty string for Any account (private draft
     rules only, which then have Any amount too);
   - `categoryId`: as stored (every rule has one).
2. Compute a name-based UUID version 5 (RFC 4122 §4.3, SHA-1) over the UTF-8 bytes of the name in the
   namespace `6F1C2B0E-4D8A-5E3B-9C71-2A5D8E4F7B10`.
3. Write it in the canonical 8-4-4-4-12 hexadecimal form, **uppercase**.

Test vectors (same as Python `str(uuid.uuid5(namespace, name)).upper()`):

| Name | Id |
|---|---|
| `2026-11-16\|expense\|9000000\|acc-1\|cat-1` | `9EA5472C-D556-58AD-98D4-C2265E0AC583` |
| `2026-11-16\|expense\|\|acc-1\|cat-1` (Any amount: empty) | `CA3E0658-922F-5A22-ADF3-9B872D549937` |
| `2026-11-16\|expense\|\|\|cat-1` (Any account and Any amount: both empty) | `8C789703-93B6-50FD-9D2A-7820CC7A7714` |

The rule's id, name and tags, and the amount and account chosen when confirming a draft, are not part
of the id.
Two truly identical payments on one day therefore merge into one transaction (accepted).

**Ids of saved transactions:** Add or Copy with Repeat: the saved transaction gets the occurrence id of
the rule's start day (or a fresh id when that id was deleted before, and the day is then skipped). Edit
keeps the transaction's own id. Confirming a draft saves it under the draft's occurrence id, or under a
fresh id when that id was deleted before, and the draft's day is then added to the rule's
`skippedDates`. A draft confirmed as a split saves its first part under that id; the other parts and the
`groupId` get fresh ids. A deleted (tombstoned) id refuses every later write, so writers must check
the tombstone before saving under an occurrence id.

**An automatic occurrence** is a normal `Transaction` with the occurrence id, the rule's type, amount
(`fromAmount` + `fromAccountId` for an expense, `toAmount` + `toAccountId` for an income), category,
description and tags, `createdBy` = the rule's `createdBy`, and `date`, `createdAt` and `updatedAt` all
the due day at the time of day of the rule's `createdAt` in the device's time zone. Devices that create it
before syncing then write the same content, and the merge keeps one transaction.

## Budget lines

The root map `BudgetLine` holds the Space's monthly budget plan: one entity per line, keyed by line id.
The same plan applies to every month; there is no stored total (it's the sum of the lines).

| Field | Type | Meaning |
|---|---|---|
| `id` | string | The line id (also the map key) |
| `kind` | string | `income` (expected monthly income), `category` (planned spending for one category) or `other` (all expenses outside the planned categories) |
| `categoryId` | string, optional | The category of a `category` line; missing for the others |
| `value.amount` | `Int` | Money (see Money), the monthly amount |
| `value.currencyCode` | string | ISO currency code the amount was entered in |

- **Deterministic ids:** the `income` line has id `income`, the `other` line `other`, and a `category`
  line the id of its category. Two devices that set the same line offline write the same entity, and the
  merge keeps one `value` (amount and currency together); edits of different lines merge.
- **Unknown kinds:** a reader skips a line whose `kind` it doesn't know (a newer app may add kinds) and
  must not delete it.
- **A line whose category is missing** (deleted, or tombstoned by another device) stays in the document;
  readers ignore it and count its spending as `other`. iOS deletes the lines of a category, and of
  its subcategories, as part of deleting the category, before the category itself is removed;
  Undo restores them.
- **Deletes:** removing a line tombstones `BudgetLine/<id>`; deleting the plan tombstones every line.
  Setting a removed line again removes its tombstone first, then writes it (see Restoring a deleted entity).
- **Conflicting root maps:** documents made before this collection existed don't have the map, so two
  devices may each create it offline. A merge then keeps both maps as conflicting values of the root key
  `BudgetLine`. Readers must read every conflicting map (the visible one wins for an id in several);
  writers write to the visible one, and a delete removes the id from every map. Same as `Tombstones`.
  There is no format version bump.

## Icons

`SpendingCategory.icon` and `Account.icon` are optional strings naming the icon the user picked. (The
legacy `Project.icon` held SF Symbol names; Projects are retired, see Layout.)

**Today (iOS):** writers store a bare id from the colorful icon catalogue (`"salad"`, `"bank-cards"`;
`shared/Packages/Core/Icons`, `IconCatalog.json`, ADR 0022) or leave the field out. Every write path does
this: the icon picker, the default categories and accounts (checked by `validate_icons`), account
types; CSV import sets no icon. Ids from before the catalogue (sticker and `colorful-*` ids, SF Symbol
names from the first picker) were never released; test data was reset (ADR 0022). The iOS renderer
(`CatalogOrSystemIcon`) still also accepts an SF Symbol name and then a custom symbol (a Phosphor glyph id
such as `glyph.shopping-cart.fill`, or the split symbol), for its own fallbacks (a transaction without a
category, a split, a Siri draft), not for stored values.

**Proposal (KEEP-115, not implemented yet):** one platform-neutral namespace for stored icons.

- **Stored values are catalogue ids only.** The catalogue (ids, images, names and keywords per locale)
  ships with every app; Android reads the same `IconCatalog.json` and images. Writers never store an SF
  Symbol name, a glyph id (`design/icons/icons.json`, app chrome only) or a platform asset name.
- **Readers resolve any other value to a placeholder, never fail and never rewrite it:** a category
  shows the catalogue's placeholder (`folder`), an account its type's icon (`AccountType.iconId`). That
  covers an id from a newer catalogue, a removed id and a legacy SF Symbol name alike. The stored value
  is kept, so a newer app that knows the id still shows it, and it is replaced only when the user picks
  a new icon. Log an unknown id once per launch.
- **No alias table and no migration for SF Symbol names:** no released build wrote them (above). If a
  file with such names turns up, add a read-side alias table (SF name → catalogue id, the same in every
  app) rather than rewriting stored data. Removing a catalogue icon after release needs the same kind
  of alias (ADR 0022).
- **iOS change when this is adopted:** `CatalogOrSystemIcon` drops the SF Symbol lookup for stored ids;
  its code-side fallbacks (transaction type, split, Siri draft) use glyph ids from
  `design/icons/icons.json` and are drawn as glyphs.

## Merchant categories

The root map `MerchantCategory` holds the category to fill in for the next Apple Pay payment at a
merchant, learned when someone confirms a payment there with a new category and agrees to always use
it (iOS decision 0053). One entity per merchant, keyed by its merchant id. The Space shares them: the
last one agreed to wins.

| Field | Type | Meaning |
|---|---|---|
| `id` | string | The merchant id (also the map key), see below |
| `value.merchant` | string | The merchant as the payment terminal sent it in the last confirmation (shown to the user; not normalized) |
| `value.categoryId` | string | The `SpendingCategory` to fill in |

- **Merchant id:** lowercase hex SHA-256 of the UTF-8 bytes of the normalized merchant. Normalizing:
  1. split on whitespace and newlines (Unicode `Zs` and U+0009–U+000D, U+0085, U+2028, U+2029), drop
     empty parts and join with one space U+0020 (trims and collapses runs);
  2. lowercase with the root locale's full Unicode rules (Kotlin `lowercase(Locale.ROOT)`, as for tag
     names: "İ" becomes "i" + U+0307, a final "Σ" becomes "ς");
  3. Unicode NFC.

  A merchant that is empty after step 1 has no id and isn't stored. Two devices that learn the same
  merchant offline write the same entity, and the merge keeps one `value`. Test vectors (`Lidl`,
  `Pet Zone Sm` and `Mp459 Mm Sremska Mitrovic` are what Wallet sent on a device; the `Pet Zone Sm` row
  adds spaces to show the trimming):

  | Merchant (Swift escapes) | Normalized | Id |
  |---|---|---|
  | `Lidl` | `lidl` | `712739d2658cd5ca8abba130cb35e9015aa0df2fbc0013a931aa854589146aee` |
  | `  Pet  Zone Sm ` | `pet zone sm` | `d1c29599bf4024610ca7bef4d5fc6d6f489c690e2942db994105ec989bd4ad55` |
  | `Mp459 Mm Sremska Mitrovic` | `mp459 mm sremska mitrovic` | `b8ff9c562b2b95c4eeeae55f08362fe95fdb33747ef96cc36cf60f02b9544fc3` |
  | `Cafe\u{301}\tBar\n` | `café bar` (NFC) | `77c27f218ef2e6654d9bff5b9464a291f8acf8b288423ec55755d5d740df190b` |
  | `МАКСИ\u{A0}Нови Сад` | `макси нови сад` | `296765f7eaba69f12b0aa9cf8c932418f4e635a8d42723e9d772f7c9e288f4df` |
  | `İSTANBUL ΟΔΟΣ` | `i\u{307}stanbul οδος` | `c291de8bd6f0cc8a649e9f6442dfd91de197c6db14b733cb5ec535091e0b1a70` |

- **Few writes:** writers write only when the category changes (a confirmation with the same category
  writes nothing, and iOS doesn't ask).
- **A mapping whose category is missing** (deleted, or tombstoned by another device) stays in the
  document and reads as no mapping; writers don't clean it up, so restoring the category (Undo) brings
  the mapping back. Deleting a category doesn't move its mappings to another category.
- **Deletes:** removing a mapping tombstones `MerchantCategory/<id>`. Learning the merchant again
  removes the tombstone first, then writes (see Restoring a deleted entity).
- **Conflicting root maps:** as for `BudgetLine`: documents made before this collection may get the map
  on two devices offline; readers read every conflicting map (the visible one wins for an id in several),
  writers write to the visible one, a delete removes the id from every map. No format version bump.

## Money

Amounts are integers in ten-thousandths of a unit (scale 10⁻⁴) for every currency, so `12.5` is stored
as `125000`. Rounding to a currency's own precision happens at input and display only. Exchange rates
are not stored in the document.

## Writes

- Field-level diffs: only changed fields are written.
- A failed or cancelled open never writes to the file.
- Saves append changes and compact periodically (iOS: `IncrementalDocumentEncoder`).

### Writers without atomic or conditional writes

Some storage can't write a file only if nobody changed it, or replace it in one step: Android's Storage Access Framework,
and most sync folders. Every app that writes a space file there must (Keep on Android: `DocumentSpaceFile`, ADR
`ios/doc/decisions/0086-android-shared-file-through-the-storage-access-framework.md`):

1. **Read, merge, write.** Read the file right before writing. If its bytes aren't the ones last merged, merge them and
   start again. Don't rely on the modification date or size to tell: providers round them, omit them or lag behind.
2. **Write the whole file.** Never patch or append in place, and never leave out changes the file had.
3. **Keep a copy of what was written** in the app's own storage, saved before the shared file, until the space is left.
   Leaving one space must not remove another one's copy. Merge the copy the next time the file opens, if both share
   history (at least one common change). Without shared history the file is another space now, and the copy is dropped. A
   copy that can't be read or merged is moved aside, not written over.
4. **Leave an unreadable file alone.** It may be another app's write in progress: read it again after a moment. Only a file
   that is the exact start of what this device was writing may be written over; that is its own interrupted write. When a
   newer copy that begins differently (a compacted one) replaces the copy meanwhile, keep the bytes being written as well.
   **An empty file is unreadable, never an empty space:** it is what an interrupted write leaves first. Check for it:
   Automerge libraries read no bytes as a new document.
5. **Don't write back what the file already has.** After merging, write only if the file lacks a change of this device.
   Otherwise two devices keep answering each other's writes.

What this guarantees: every change is merged into every device's document once each device has opened or checked the file
after the others wrote it. What it doesn't: a change can be missing from the file for a while when two devices write at
the same moment, until the overwritten device merges its copy back.

The file's extension is `.keep`. Providers don't know a media type for it: create it as `application/octet-stream`, let the
user pick from all files, and check the contents.

---

© 2026 Vyacheslav Pogorelskiy. Licensed under [CC BY 4.0](LICENSE) (full text in this folder).
