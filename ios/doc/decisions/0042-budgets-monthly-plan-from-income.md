# 0042. Budgets: a monthly plan from income, stored as lines (2026-11-17, KEEP-076)

Status: Accepted

**Decision:** A Space has at most one budget plan, and the same plan applies to every month. It is a
set of `BudgetLine`s in a new synced root collection `BudgetLine`:

- **Kinds:** `income` (the expected monthly income), `category` (a planned amount for one category),
  `other` ("Everything else": every expense outside the planned categories). Savings is derived:
  income − category lines − Everything else. The total is never stored.
- **Deterministic ids:** `"income"`, `"other"`, and the category id for a category line. Two devices that
  set the same line offline write the same entity, so the merge keeps one value (chosen deterministically by
  Automerge, not by time) instead of duplicating it; edits of different lines merge.
- **Fields:** `kind` and `categoryId` never change for an id; `amount` (`Amount`, ten-thousandths) and
  `currencyCode` form the atomic group `value`, so a reader never sees one without the other.
- **Currency:** a line keeps the currency it was entered in. The editor and the Budget tab show amounts
  in the effective default currency (today the default currency chosen in Settings (`defaultCurrencyId`); the Space's once KEEP-097 lands), converting
  other currencies with `CurrencyConversion` (cross rate). Saving writes edited lines in the current
  default currency and leaves unchanged lines as they are.
- **Deletes:** a removed line is tombstoned (`BudgetLine/<id>`); setting it again restores it. Deleting
  a category deletes the lines of the category and its subcategories in the same operation, and Undo
  restores them (as decision 0027 does for categories). A line whose category is missing (a remote
  delete) is hidden and its spending counts in Everything else; it is not deleted.
- **Conflicting root maps:** existing files have no `BudgetLine` map, so two devices may each create it
  offline. Readers merge every conflicting `BudgetLine` map (the visible map wins per id), using
  `DocumentSchema.collectionMaps`, which later collections can reuse.
- **Calculation** (`BudgetMonthSummaryBuilder`, from the store's per-category SQL totals): the Overview
  donut's set (split parents skipped, transfers ignored, drafts excluded); each expense counts once, in the
  most specific planned category on its path, else Everything else. Figures are rounded to whole units
  and states compare the rounded values: over when spent > planned; warning (`money.warning`) when below
  the plan, at 80 % or more and ahead of the month's pace (current month only); normal otherwise, so a
  fully paid line ("$0 left") is not a warning.
- **UI:** a Budget tab takes the Accounts tab's slot (Accounts moves unchanged to Settings › Manage);
  the plan editor is a root-owned sheet opened from the tab. Creating a plan is Premium
  (`PremiumFeature.budgets`); the month's results without a plan are shown to everyone. Overview is
  unchanged.

**Why:** the user plans from income, like splitting one transaction across categories, with an
unplanned reserve and savings as the remainder (product decision in KEEP-076, after comparing other
budgeting apps on the market). Lines with deterministic ids make concurrent family edits merge cleanly, and a
new root collection is invisible to older app versions, which ignore unknown root keys.

**Rejected alternatives:**
- A `monthlyLimit` field on `SpendingCategory`: older builds delete keys they don't know when they save a
  category (field-level diffs), and the income and Everything else lines would have nowhere to live.
- One `BudgetPlan` object holding all rows: concurrent edits of different rows would overwrite each other.
- Random line ids: two devices adding the same category offline would create duplicates.
- A stored total limit: it could contradict the lines.
- Zero-based budgeting of money already received: too much to learn for a fast-entry app.
- A plan currency of its own: a second currency concept for the user.
- Per-month plans, yearly lines, rollover and notifications: follow-ups (KEEP-098, KEEP-099; drafts).

**Consequences:** `formatVersion` stays 1. The local `budget_line` table is part of SQLite migration v1, which hasn't reached the App Store yet; TestFlight installs from before it reinstall the app instead of migrating. A change to which transactions the Overview donut counts
(decision 0026) should be mirrored in `GetBudgetMonthSummaryUseCaseImpl`'s predicates. A missing
exchange rate converts 1:1 and is logged (as Overview does); fixing that for both is a follow-up.

**Update (KEEP-173, 2026-12-13):** splits have no parent record any more (ADR 0067), so there is nothing to skip: every non-draft part counts once, in its own category.
