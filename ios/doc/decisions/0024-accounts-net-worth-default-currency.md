# 0024. Accounts net worth is converted to the default currency (2026-11-03, Calm Native B6)

Status: Accepted

**Decision:** The Accounts tab's net worth, Assets / Liabilities and group subtotals are computed by
`AccountsSummary` (Accounts package) in the default currency, converting each balance with
`CurrencyConversion` (CoreDomain, shared with Transactions) and the stored `Currency.exchangeRate`
values; a missing or non-positive rate converts 1:1. Account rows keep their own
currency. Assets and Liabilities follow the sign of each balance, not the account type (an overpaid
credit card is an asset). Net worth counts only accounts with `isIncludedInTotal`; group subtotals add
up every account shown in the group. The rates reach `AccountsViewModel` through
`AccountsViewModelDeps` (with CurrenciesApi use cases and analytics); `AccountsViewsFactoryImpl` takes the
same Deps and passes them on, so `accountsViewsFactory` is registered in `Container+AppUI.swift`.

**Why:** With accounts in several currencies the old plain sum (`GetTotalBalanceUseCase`) added
dollars to euros. The rates are already stored offline and used the same way by Transactions and
Overview.

**Rejected alternatives:**
- Net worth per currency: several big numbers instead of one overall position.
- Adding a credit limit to `Account` for the mockup's "Limit $5,000" subtitle: a model and sync change
  for one label; dropped.
- Assets / Liabilities by account type (credit and loans as liabilities): wrong for overpaid cards and
  overdrawn bank accounts.

**Consequence:** Net worth is only as current as the stored rates (refreshed at launch). Overview and
the Transactions list still convert with their own "divide by the rate" helpers; moving them to
`CurrencyConversion` is a candidate cleanup.
