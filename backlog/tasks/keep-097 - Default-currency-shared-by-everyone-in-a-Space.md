---
id: KEEP-097
title: Default currency shared by everyone in a Space
status: To Do
assignee: []
created_date: '2026-11-17T08:53:00Z'
updated_date: '2026-11-19T17:24:00Z'
labels:
  - sync
  - data
milestone: m-5
dependencies: []
references:
  - KEEP-076
  - ios/doc/decisions/0024-accounts-net-worth-default-currency.md
  - ios/doc/decisions/0029-currency-pins-and-custom-rates-device-only.md
  - docs/contracts/sync-document.md
priority: medium
type: feature
project: ios
ordinal: 82000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Today the default currency is per device (UserDefaults `defaultCurrencyId`). Members of a shared Space can therefore see totals, net worth and budgets in different currencies. This task makes the default currency a property of the Space. Research done in KEEP-076 (notes 2026-11-16); summary below.

### Today
- About 12 readers of `defaultCurrencyId`:
  - Overview `CurrencyConverter`, the Transactions list (day totals, `convertToDefault`), Accounts net worth (`AccountsSummary` via the base-independent `CurrencyConversion`).
  - Currencies and Settings UI, CSV import fallback (`Container+AppUI`), hydration seeds for default accounts.
- Writers: `SetDefaultCurrencyUseCase` and `SetupDefaultCurrencyIfNeededUseCase` (first launch).
- Rates are device-only (Caches/currencies.json), expressed per 1 unit of the default currency, and cached **without their base**. Overview and the Transactions list divide by `rate[src]`, assuming the cache's base equals the current default. After a default change made offline, those totals are silently wrong until the next successful refresh (a latent bug, fix it here).
- The document has no per-Space settings; `DocumentChangeExtractor` turns any unknown root patch into `.all` (a full rebuild).

### Proposed design
1. **Document:** a root scalar `defaultCurrencyCode` (ISO code, last writer wins). Not a new root map, which would hit the lost-map problem when two devices create it offline. Documented in `sync-document.md` with the missing-key rule; no `formatVersion` bump.
2. **Storage:**
   - A StorageApi read/write/publisher.
   - `DocumentChangeExtractor` reports the key instead of `.all`.
   - `RebuildDocumentWriting` and `DocumentRecoveryService` carry it.
   - Seeded in `makeEmptyDocument` and `configureSharedFile`.
   - `BudgetFileInspector` (renamed by the Space rename task) reads it, so the Join sheet can say "This Space uses EUR".
3. **One effective-default source** (the Space value, else the local value) used by every reader. `SetDefaultCurrencyUseCase` writes the document. An observer of remote changes re-pins the currency, posts `notifyDefaultCurrencyChanged`, and refreshes or rebases the rates.
4. **Existing files without the key:** unset. Write it on the first explicit change or when sharing starts, never automatically on open (members would race).
5. **Rates:**
   - Store the cache's base and rebase locally (`rate'[X] = rate[X] / rate[newBase]`), or move Overview and Transactions to `CurrencyConversion` (the ADR 0024 cleanup).
   - Custom rates keyed by the old base go inactive; revisit ADR 0029.
6. **UI:** "for everyone in this Space" wording plus a confirmation when shared; a notice when another member changed it; the Join sheet currency; UI tests and the `UITestLaunchConfigurator` reset.
7. **ADR** amending 0024 and 0029.

### Risks
- A concurrent change by two members keeps one value silently.
- Older app versions fully rebuild on each merged change of the key (rare).
- The CSV import fallback and the new-account default follow the Space.

### Relation to KEEP-076
Budgets reads the effective default through one dependency, so it works before and after this task.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The Space's default currency is stored in the synced document and documented in sync-document.md; files without it keep each device's local default until it is set
- [ ] #2 Every reader of the default currency uses one effective-default source; changing it on one device updates other members after sync
- [ ] #3 Totals never use rates of a different base: rates are rebased or conversions are base-independent, also after an offline change
- [ ] #4 Settings and Currencies say the currency applies to everyone in the Space and confirm the change when shared; the Join sheet shows the Space currency
- [ ] #5 ADR written (amending 0024/0029); unit tests cover the missing key, remote change, rebasing and recovery rebuild
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
