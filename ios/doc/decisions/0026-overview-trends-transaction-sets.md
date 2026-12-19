# 0026. Overview trends: which transactions count (2026-11-03)

Status: Accepted (2026-11-03)

**Decision:** The Overview line chart uses two transaction sets. Income, Expense and Cash flow follow the donut's rules: group parents are skipped and their children count (`isParentTransaction(false)`), and transfers are ignored. Balance follows the account balance rules (`AccountBalanceSyncService`): drafts and group children are skipped, the parent counts, only accounts with `isIncludedInTotal` count, and a transfer moves money between accounts. A past balance is today's total minus every later balance change, so future-dated transactions already in the balance are handled. Pure builders: `CategoryBreakdown` (8-slice cap, Other, largest-remainder percentages) and `TrendsData` in `Overview/Domain`.

**Why:** Trends must match the donut and the Accounts total, which already use these two rules.

**Rejected alternatives:** Rebuilding balances forward from `initialBalance`, which would ignore the stored `transactionsBalance` and drift from the Accounts screen.

**Consequence:** A change to how account balances apply transactions (`AccountBalanceSyncService`) or to which transactions the donut counts must be mirrored in `CurrencyConverter.totalBalanceDelta` and `OverviewViewModel.loadTrends`, or the Balance line and the Accounts total will disagree.

**Update (KEEP-045, ADR 0039):** Both sets are now summed by the local store in SQL: flows from
`CategoryTotals` per bucket, balances as `initialBalance` plus `TransactionRepository.getAccountBalances(asOf:)`
at each bucket's end (the same `TransactionQueries.balances` the Accounts screen reads, so they can't
drift). The rejected forward rebuild is what this does now; its reason no longer holds because the
balance is computed, not stored. `CurrencyConverter.totalBalanceDelta` and the walk back from today are
gone; the rules live in `TransactionQueries` (checked against the in-memory defaults in
`TransactionAggregateTests`).
