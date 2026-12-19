# 0014. Money amounts are `Amount` (Int64 ten-thousandths), not `Double`

Status: Accepted

**Decision:** All persisted money amounts (`Transaction.fromAmount/toAmount`, `Favorite.amount`, `Account.initialBalance/transactionsBalance`, `Money.amount`, `AddTransactionPrefill`) are `CoreDomain.Amount`: an `Int64` count of 10⁻⁴ units with a **fixed scale for every currency**. It encodes (Codable) as a plain integer, so Automerge stores `.Int` scalars and SwiftData stores `Int64` columns (`fromAmountRaw`, `amountRaw`, `initialBalanceRaw`, … with computed `Amount` accessors). Rounding to a currency's own precision (`Amount.fractionDigits(currencyCode:)`, ISO 4217 via ICU: JPY 0, USD 2, KWD 3, CLF 4) happens at input and display, not in storage. `CurrencyFormatter` takes `Decimal` (`amount.decimal`). Converted totals are summed as `Decimal` and rounded once; exchange rates stay `Double` and become decimals via `Decimal(shortest:)`.

**Why:** `Double` running sums drift (`AccountBalanceSyncService` adds deltas for the account's lifetime) and equality checks (group parent = sum of children) fail by ~1e-15. The input rounding was hard-coded to 2 decimals, which is wrong for 0- and 3-decimal currencies. No released build had `Double` amounts, so the type changed in place with no migration (old dev stores are wiped and rehydrated by `SwiftDataContainerFactory`).

**Rejected alternatives:**
- Minor units with a per-currency scale: transactions and favorites have no currency of their own, and an account's currency can be edited, which would silently rescale every stored integer (and a favorite can lose its account).
- `Decimal` storage: SwiftData has no reliable native Decimal column, Automerge has no decimal scalar, and SQLite would need `TEXT` (no exact `SUM`/ordering).
- Scale 10⁻⁸ (crypto): caps at ~9.2×10¹⁰ units, reachable by IRR/VND balances.

**Consequence:** Never build an `Amount` from a computed `Double` except at an API boundary (`Amount(approximately:)` for Siri); parse text with `Amount(string:)` / `TransactionValidation.parsedAmount`. Every external input goes through one of these, and all three are failable: they reject trailing garbage, non-finite values and magnitudes above `Amount.maxInputMagnitude` (10¹² units). `init(_: Decimal)` clamps instead, so use it only for computed values. `+`/`-`/`magnitude` saturate at the `Int64` limit rather than trapping, as a backstop against a corrupt stored value. Literals (`12.5 as Amount`) are exact. A future SQLite store should use `INTEGER` columns (exact `SUM`, which errors on overflow instead of wrapping; never `REAL`/`NUMERIC`/`TOTAL()`).
