# 0041. Recurring rules: private or shared, local drafts, payment-based occurrence ids (2026-11-16)

Status: Accepted (KEEP-077). Refines 0037 (drafts also come from recurring rules). The code moved to
the Recurring / RecurringApi packages in 0049 (KEEP-100).

**Decision:**
- **A recurring rule** (`RecurringRule`, CoreDomain) is the template of a repeating expense or income
  (no transfers, no splits, no note or project): type, optional amount (nil = Any amount), optional
  account (nil = Any account), category (required), name (the occurrences' description), tags,
  `createdBy`; a schedule (`frequency`
  daily/weekly/monthly/yearly, `interval` 1...999 (`RecurrenceSchedule.maximumInterval`), `startDate`, optional `endDate`, in calendar days
  `yyyy-MM-dd`); `generateFrom`, `addAutomatically`, `skippedDates`. Occurrence n is
  start + n × interval, always counted from the start (`RecurrenceSchedule`: 31 Jan monthly → 28/29 Feb
  → 31 Mar). A rule whose end date is before today is **ended**: listed under Ended, nothing generated;
  a later end date brings it back without backfilling. There is no pause: to stop a rule, delete it.
- **Private or shared.** Each rule has a scope. **Private** rules live only on this device, in the
  local-only table `recurring_rule_local`, written without `SyncWriteGate`, never in the document. A
  full rebuild and moving the space between local and iCloud storage keep them; Erase all data,
  opening another file and opening a space copy delete them (and all reminder settings), as with
  drafts. **Shared** rules are in the document's
  `RecurringRule` collection and its mirror `recurring_rule` (synced, rebuildable), written like any
  synced entity (store, publisher, document, through `SyncWriteGate`). One `RecurringRuleRepository`
  hides both tables; its publisher reads both.
- **The scope follows "Create as", one choice** (`RecurringRuleScopePolicy`, in every storage mode):
  **Draft** ⇒ private (this iPhone; each occurrence waits as a draft), **Transaction**
  (`addAutomatically`) ⇒ shared (the space; added on its own, with a fixed amount, checked by
  `RecurringRule.validate()`). There is no separate "Who sees it" choice, and the Recurring list has no
  shared marker ("· Automatic" in a row's subtitle already says it). Both save use cases set the scope
  from Create as, and `RecurringRule.validate()` (run by the repository on every save, and by fixtures)
  refuses a rule whose scope doesn't match: a shared rule is always automatic, a draft rule always
  private. Rules read from the document aren't validated. Switching Create as on an existing rule moves
  it and keeps its id (so its occurrence ids, drafts and reminder setting stay attached): Draft → Transaction writes it to the document (removing an old tombstone of that id
  first), without asking; Transaction → Draft asks first ("Make “Rent” a draft?") because it tombstones
  the rule and other devices drop it and its drafts. A move interrupted halfway leaves the rule in both
  tables; reads show the shared row and the next reconcile removes the private copy.
- **What a rule needs** (`RecurringRule.validate()`, the forms' ✓): a **category, always**. A **draft
  rule** may have **Any account** and **Any amount**, but **an amount needs an account**: the account
  gives the amount its currency, so Any account means Any amount too. Its drafts then have no account
  (and amount 0), like a Siri draft whose account wasn't recognized: listed with an empty amount, and
  confirming opens Edit draft. A **Transaction rule** needs its account, category and amount. On the
  Repeat sheet of Add/Edit/Copy the rule takes the transaction's type, category and name; "Keep from
  this transaction" switches decide the rest: Account, Amount (disabled and off while Account is off)
  and Tags for Draft, only Tags for Transaction (which always keeps the account and amount). The rule
  form (Settings) edits the values directly: ⓧ on the Account row clears it to Any account (and clears
  the amount); without an account the Amount row is disabled ("Choose an account to enter an amount.").
- **Pending occurrences are local drafts** (refines 0037): a `draft` row with the occurrence id and two
  extra columns, `recurringRuleId` and `occurrenceDay`, on every device that has the rule. They use the
  drafts section, Edit draft and the leading-swipe confirm (`ConfirmDraftUseCase`, idempotent per id).
  Confirming saves a transaction with the occurrence id; other devices drop their draft when it arrives.
  When that id was deleted before (confirmed and deleted on another device), the confirm saves under a
  fresh id and adds the day to the rule's `skippedDates`, since the document refuses writes to a
  tombstoned id and the user's transaction would be lost.
  Deleting one (the swipe reads **Skip**) adds the day to the rule's `skippedDates`, which syncs for a
  shared rule, so no device generates that day again. A split confirmed from a draft takes the draft's
  id (or a fresh one, as above) and is not a skip. A rule deleted or made private elsewhere: its drafts are deleted by
  `recurringRuleId`.
- **Occurrence ids are built from the payment, not the rule:** UUIDv5 in the namespace
  `6F1C2B0E-4D8A-5E3B-9C71-2A5D8E4F7B10` over `"<yyyy-MM-dd>|<type>|<amount>|<accountId>|<categoryId>"`
  (amount the integer `Amount.rawValue`, empty for Any amount; accountId empty for Any account),
  uppercase (`OccurrenceID`; exact format in `docs/contracts/sync-document.md`). The same payment on the
  same day gets the same id on every device, and identical private rules of two members merge into one
  transaction. The name, tags and the amount and account chosen when confirming are not part of it. Add or Copy with
  Repeat: the saved transaction gets the occurrence id of the rule's start day, so no device generates it
  again (or a fresh id when that id was deleted before, and the day is then skipped). Edit keeps the
  transaction's own id.
- **The generator** (`RecurringOccurrencesRunner`, serialized: one run at a time) creates, per supported
  and not ended rule, the due days in [max(`generateFrom`, `startDate`), min(today, `endDate`)], **the
  latest 12 only** (catch-up after the app wasn't opened). A day is skipped when it is in `skippedDates`,
  a draft or a transaction with its id exists, or the id is tombstoned (`SyncableStorageProtocol.isDeleted`).
  Then the reconcile pass deletes recurring drafts that are no longer due (rule gone, confirmed,
  skipped, confirmed then deleted) and reminder settings of rules that are gone.
- **`generateFrom`** keeps a rule from creating the past: a new rule starts at the day it was made; a
  rule made from **Edit** with Repeat starts at max(the day after the edited transaction, today), and the
  edited transaction keeps its id. Editing the schedule (frequency, interval, start) or **any field of
  the occurrence id** (type, amount, account, category) moves it to the edited schedule's first day from
  today on (tomorrow when the old rule was already due today), since otherwise past due days would come
  back under new ids. Edits change future occurrences only; existing drafts and transactions stay.
- **Triggers** (`RecurringOccurrencesService`, started from `AppLaunchTasks`): launch, once the store is
  hydrated; foreground; day change while open; merges that touched `RecurringRule` or `Transaction`
  (`LocalStoreHydrationService.storeChangesPublisher`); a saved rule; a reminder tap. Bursts are
  coalesced. **No background generation.** Without an open document, shared rules wait for the next run;
  private drafts still generate.
- **Add automatically** (shared rules only) creates a normal transaction with the occurrence id,
  `createdBy` = the rule's `createdBy`, dated on the due day at the time of day of the rule's
  `createdAt`, so every device writes the same content. The first device of any member that runs the
  generator on or after the due day creates it; the others find it after sync, or write the identical
  transaction before syncing and the merge keeps one. When it isn't valid (its account or category is
  gone) a draft is saved instead.
- **Document:** a new root map `RecurringRule` with the groups `routing` (`type`, `amount`, `accountId`)
  and `schedule` (`frequency`, `interval`, `startDate`, `endDate`) and the sets `tags` and
  `skippedDates`; deletes are tombstones. Existing documents don't have the map, so two devices can each
  create it offline: reads merge every conflicting `RecurringRule` map (the visible one wins for an id in
  several), as `Tombstones` does (`CollectionLayout.mergesConflictingMaps`), and the change extractor
  also reports ids held only in a losing map. Every rule in it is automatic, so it always has
  `accountId`, `categoryId` and `amount`; a rule without an account or category doesn't decode (logged,
  skipped). In the store, `recurring_rule.accountId` is NOT NULL, `recurring_rule_local.accountId`
  nullable (Any account), `categoryId` NOT NULL in both. No format version bump. Unknown `type` or `frequency`
  values, an `interval` outside 1...999 and a start, end or `generateFrom` that isn't a valid day load as
  unsupported: the rule is listed without a next date, can be deleted but not edited, round-trips
  unchanged (store, document and recovery keep the raw strings of unreadable days) and isn't generated.
  Dropping it instead would let a recovery rebuild erase another member's rule.
- **Changes from other devices are applied incrementally**: `LocalStoreChangeApplier` re-reads the
  changed rules, created and deleted ones included, instead of the full-rebuild fallback that account and
  category creates and deletes use. Nothing refers to a rule that `ReferenceRepair` would have to fix,
  and a rebuild costs a full document read (about 13 s at 12.7k transactions, ADR 0039).
  `DocumentRecoveryService` writes shared rules back into a rebuilt document; private rules stay local.
- **Reminders are per device:** the local-only table `recurring_reminder` (`ruleId`, `isEnabled`,
  `timeMinutes`, default 9:00), for private and shared rules. `RecurringReminderScheduler` keeps at most
  60 pending notifications (iOS keeps 64): the next up to 7 occurrences of each reminded rule (not
  skipped, not past the end date), soonest first, "Rent is due today" (the name, else the category,
  else Expense/Income; never the amount). Several per rule keep a
  rule reminding while the app stays closed: rescheduling only happens when the app runs. A tap runs the generator, then opens the draft, else the transaction.

**Why:**
- Recurring payments (rent, subscriptions, salary) are a standard feature of competing trackers
  (KEEP-072).
- Private rules: a reminder to log one's own coffee subscription is personal, like a Siri draft; other
  members shouldn't see it. Shared rules: an automatic rent payment must exist once for everyone, so it
  must be in the document.
- One choice instead of two: drafts stay personal (0037), so a draft rule is personal too, and no
  member's pending draft vanishes because another member confirmed or skipped that day. It is also one
  row less to explain and one sync path less (a shared rule makes a draft only when its transaction
  isn't valid any more).
- Drafts stay out of the document (0037): unconfirmed occurrences would show up on every member's
  device. Keeping pending occurrences as drafts reuses the existing list section, form, confirm swipe
  and idempotent confirm.
- Payment-based ids make concurrent generation on two devices, and the same payment set up privately
  by two members, merge into one transaction instead of duplicating, without any coordination.
- Two tables keep ADR 0039's split: synced tables are rebuilt from the document, local-only ones are
  kept. A mixed table would need every rebuild and migration path to spare some rows, the problem 0037
  avoided for drafts.

**Rejected alternatives:**
- **Occurrence ids from the rule id + day:** two members with identical private rules would both add
  the payment; a rule recreated after a delete would repeat confirmed days.
- **Pending occurrences in the document** (as `isDraft` transactions): reverses 0037; every member sees
  everyone's unconfirmed drafts.
- **Computed pending rows, never stored:** confirm, skip, Edit draft, reminders opening "the draft" and
  the drafts section would each need a second code path.
- **Synced-only rules:** a personal reminder would be visible to the whole family.
- **A separate "Who sees it" choice** (Only this iPhone / Everyone in the space, iCloud only, locked
  to Everyone for automatic rules): a shared draft rule gives every member its own draft of each
  occurrence, and when one member confirms or skips it the others' drafts vanish without them acting on
  it. It also needed a second row, a list marker and different behaviour per storage mode. Lost case: a
  shared rule whose occurrences wait for review.
- **Automatic private rules:** two members' devices could create the same transaction with different
  content, and the transaction would appear for everyone from a rule only one device knows.
- **Accepting shared draft rules** (from an older build or another platform, made private when next
  saved): no build wrote one, since nothing shipped before this rule, and keeping them valid would leave
  a second kind of shared rule in `validate()`, the form and every reader.
- **Any account with a fixed amount** (the amount in the currency the user confirms with): the same
  number means different money in different currencies, and the occurrence id would hash it without
  its currency. An amount without an account is refused instead.
- **A rule without a category** (as before): its occurrences would fall outside every category total,
  and the occurrence id had a special empty-category case. Every transaction form already asks for one.
- **"Use this amount" as the Repeat sheet's only switch:** it couldn't make a draft rule without the
  transaction's account or tags; the Keep switches cover all three with the same pattern.
- **One rules table with a `scope` column:** rebuilds and migrations would have to spare private rows.
- **Reminder settings in UserDefaults:** they are per rule and must go with Erase all data and a file
  change, like the other local-only tables.
- **Rules in Favorites ("Make recurring"):** a second entry point to design and explain; Settings ›
  Manage › Recurring is the only one for now.
- **Restoring a rule's recurrence on Edit or Copy of one of its transactions:** ↻ always starts off;
  nothing is read back from rules, so a copy can't silently create a second rule.
- **A daily "log your expenses" reminder:** no evidence it helps, and vendor surveys show 37–42% would
  turn notifications off at 2–5 per week.
- **A transaction-style rule form** (keypad, capsule type control): a plain table form fits all fields
  on one screen and doesn't suggest a transaction is being added.
- **Pause:** delete the rule instead; the end date covers "stop after".

**Consequence:**
- **Accepted merge risk:** two truly identical payments (same day, type, amount, account and category)
  made by rules merge into one transaction. Two Any-account Any-amount draft rules of the same type and
  category on the same day also share an id: their drafts are one on this device (they are private).
- **Concurrent edit of an automatic transaction:** an edit made on one copy can be lost if another
  device created the same occurrence before syncing. It is never duplicated.
- Concurrent edit and delete of a shared rule: the tombstone wins. Concurrent schedule edits: one
  `schedule` group wins whole.
- A store that can't be opened is recreated empty (0039): shared rules come back from the document;
  private rules and reminder settings are lost, like favorites and drafts.
- Edits that arrive only inside a losing `RecurringRule` root map, with no other patches, aren't
  reported until the next change touches the collection.
- Opening a space copy (`OpenSpaceCopyUseCaseImpl`) deletes the previous space's local-only data: drafts,
  private rules and every reminder setting of the previous space are deleted; a failure there is
  logged and doesn't fail the open. Reminders are then rescheduled from the copy's shared rules.
- Other platforms must reproduce the occurrence id, the schedule arithmetic and the generation bounds
  exactly, and keep unknown `type` / `frequency` values and unreadable days unchanged
  (`docs/contracts/sync-document.md`).
