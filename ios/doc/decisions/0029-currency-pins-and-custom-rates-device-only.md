# 0029. Currency pins and custom rates are device-only preferences (2026-11-05)

Status: Accepted

**Decision:** Pinned currencies, the bookkeeping for auto-pinning and custom exchange rates live in
UserDefaults (`CurrencyPreferencesStore`, Currencies package), not in the synced document.

- Pins are an ordered list of codes; the default currency is always shown first and can't be
  unpinned. First-launch pins (local currency, EUR, USD, regional extras, at most 5) are seeded once
  by `SetupDefaultCurrencyIfNeededUseCase`; installs that predate pinning get them seeded from their
  current default.
- Auto-pin: `AccountCurrencyPinsService` (AppUI, started from `AppLaunchTasks.run()`) observes all
  accounts and passes their currencies to `PinAccountCurrenciesUseCase`. It remembers
  "accountId|CODE" pairs, so an account arriving through sync pins its currency once, and a manual
  Unpin sticks until a new account (or a currency change) uses that currency.
- Custom rates are stored as "units of the default per 1 unit of the currency" keyed by the default
  currency ("RSD/EUR"), and applied on top of the fetched rates by `GetCurrenciesUseCase` and
  `ObserveCurrenciesUseCase`, so every conversion uses them. A custom rate for another default is
  ignored. The store keeps the fetched rates untouched, which is how details show today's rate next
  to a custom one.
- A currency the rates service doesn't return is stored with rate 0 (`Currency.hasRate == false`),
  shown as "No rate"; converters already treat a non-positive rate as missing.
- `SetDefaultCurrencyUseCase` is the one path for changing the default (Settings picker and
  Currency details): store, pin, refresh rates.

**Why:** Pins and custom rates are personal (one family member travels, another doesn't), they
need no merge rules, and the sync contract stays unchanged. Overriding on read instead of writing
into the rates cache means the daily refresh can't silently overwrite a custom rate, which was the
old behavior.

**Rejected alternatives:**
- Pins and custom rates in the synced document: shared state for a personal preference, plus a
  contract change and merge rules for the Android port.
- Auto-pin from the account form's Save: misses accounts created on another device and arriving
  through sync.
- Deriving pins on every read as "account currencies minus unpinned": a manual Unpin would have to be
  remembered forever and a new account in that currency could never pin it again.
- Making `Currency.exchangeRate` optional for missing rates: ripples through Transactions and
  Overview converters for no behavior change, since they already treat `<= 0` as missing.

**Consequence:** Reinstalling or a new device starts with first-launch pins plus account currencies.
Custom rates don't reach family members. Changing the default makes custom rates for the old default
inactive (they come back if that default is chosen again).

**Update (2026-12-04, KEEP-119):** `AccountCurrencyPinsService` is gone. `PinAccountCurrenciesUseCase` (Currencies)
observes the accounts itself through `ObserveAccountsUseCase`; the behavior is the same.
