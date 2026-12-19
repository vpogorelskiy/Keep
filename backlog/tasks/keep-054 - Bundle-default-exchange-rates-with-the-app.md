---
id: KEEP-054
title: Bundle default exchange rates with the app
status: To Do
assignee: []
created_date: '2026-11-08T15:57:00Z'
updated_date: '2026-12-16T20:27:00Z'
labels:
  - data
milestone: m-5
dependencies:
  - KEEP-018
references:
  - 'PR #33 (private history)'
documentation:
  - ios/doc/decisions/0029-currency-pins-and-custom-rates-device-only.md
  - https://www.exchangerate-api.com/terms
  - https://www.exchangerate-api.com/docs/free
priority: medium
type: feature
project: ios
ordinal: 49000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Ship a USD-based exchange-rates.json with the app so conversions use outdated rates instead of 1:1 when rates can't be downloaded (offline first launch, API failure). Today currencies.json has every rate at 1.0, so the Currencies list reads "1 EUR = 1.00 USD" and totals are converted 1:1 until the first successful download.

Decided (PR #33 review discussion, KEEP-018):
- A separate file, exchange-rates.json (base, date, rates) next to currencies.json in the Assets package, so the release pipeline never touches the curated currency list. A copy stays committed so debug builds and tests work.
- Source: the same ExchangeRate-API Open Access endpoint the app calls at launch. The bundled file is treated as a cache of data retrieved from the API (their Data Caching Policy: "Users are given permission to store & re-use any data retrieved from our API", "caching is for customer end-use only"). It's used exactly like the rates fetched at launch, with no way in the app to export or download them, and is normally overwritten seconds after first launch. Record this reasoning in an ADR.
- No error UI when a background rate download fails: log only, the last-update date shows how old the rates are.

Depends on KEEP-018 because it builds on its rate storage (CurrenciesStore, custom rates per base, Currency.hasRate). Decision record of that storage: ios/doc/decisions/0029.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 exchange-rates.json (USD base, date, rates for the supported currencies) is committed in the Assets package, separate from currencies.json, with a script in scripts/ that regenerates it from the Open Access endpoint
- [ ] #2 With no downloaded rates (offline first launch), rates are the bundled ones converted to the user's default currency; no currency that has a bundled rate is treated as 1:1
- [ ] #3 A currency missing from a downloaded response keeps its bundled rate, converted to the default; "No rate" appears only when neither source has one
- [ ] #4 Changing the default currency recalculates the stored rates locally (new[x] = old[x] / old[newDefault]) before the background refresh, so conversions are right offline and a failed refresh leaves nothing on the old base
- [ ] #5 Rate footers show the bundled file's date until the first successful download, and the first launch still downloads fresh rates
- [ ] #6 After an app update, a cached rates file older than the bundled one is replaced by the bundled rates
- [ ] #7 fastlane beta and release fetch a fresh exchange-rates.json and include it in the build without leaving the repo dirty; a failed fetch falls back to the committed file with a visible warning in the lane output
- [ ] #8 The "Rates By Exchange Rate API" attribution link is on every Currencies screen that shows rates, including the management list
- [ ] #9 A failed background rate download shows no error to the user and is logged
- [ ] #10 Unit tests cover conversion from the USD base, the missing-rate fallback, local recalculation on a default change and the cached-vs-bundled date comparison
- [ ] #11 An ADR records the bundled-rates decision and the terms reasoning, including the alternatives considered
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot and the UI suite passes (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
