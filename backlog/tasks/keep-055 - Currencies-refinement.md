---
id: KEEP-055
title: Currencies refinement
status: To Do
assignee: []
created_date: '2026-11-08T16:26:00Z'
updated_date: '2026-12-16T20:27:00Z'
labels:
  - tech
milestone: m-5
dependencies:
  - KEEP-018
references:
  - 'PR #33 (private history)'
documentation:
  - ios/doc/decisions/0029-currency-pins-and-custom-rates-device-only.md
priority: low
type: chore
project: ios
ordinal: 50000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Advisory findings from the multi-agent review of PR #33 (KEEP-018) that were not fixed there. None is a known user-facing bug today; they make the Currencies code harder to get wrong and its tests stronger. Each item below is independent, so drop any that stop being worth doing.

Rate storage and the bundled-rates work are in KEEP-054; if that lands first, re-check the items about rate types.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Error handling: CurrencyDetailsViewModel.loadMarketRate logs a failed load instead of using try?, so it can't be mistaken for a missing rate
- [ ] #2 Error handling: CurrencyAccountsProviding lets callers tell a failed load from no accounts (AccountsCurrencyAccountsProvider returns [] on failure today)
- [ ] #3 Types: the rate direction is carried by the type instead of comments (basePerUnit on Currency, or small RatePerBase / BasePerUnit types), so the two directions can't be mixed up
- [ ] #4 Types: currency codes are normalized once at the boundary instead of .uppercased() across store, use cases and view models, and the "BASE/CODE" and "id|CODE" keys come from a small key type
- [ ] #5 Types: seenAccountCurrencies no longer grows forever (entries for deleted accounts are pruned)
- [ ] #6 Types: CurrencyPreferencesStoreProtocol is split into pins and custom rates, so each Deps and mock is smaller
- [ ] #7 Types: a default currency change can't skip the pin and the notification (notifyDefaultCurrencyChanged is temporal coupling; the public defaultCurrencyId setter bypasses it)
- [ ] #8 Types: ObserveCurrenciesUseCaseImplDeps is Sendable like its siblings, and the picker + defaultCurrency section combination is no longer representable in CurrencyListSection / subtitle(for:in:)
- [ ] #9 SwiftUI: CurrenciesScreen uses .task instead of an unstored Task in onAppear, and account counts no longer load twice on first appearance
- [ ] #10 Concurrency: CurrencyPreferencesStore publishes pin changes in order when pinAccountCurrencies and setPinned run concurrently
- [ ] #11 Tests: CurrenciesViewModelTests replace the settle() sleeps with waitUntil (TestSupport)
- [ ] #12 Tests: CurrenciesViewModelTests cover the load error path, pinned order following pin order, and All Currencies ordering
- [ ] #13 Tests: CurrencyDetailsViewModelTests cover unpinning
- [ ] #14 Tests: testPublisherEmitsAfterChanges asserts the emitted sequence, not only the last value
- [ ] #15 Tests: SetDefaultCurrencyUseCaseTests assert that the pins re-emit and the custom-rate publisher fires, and name the case where the old default stays pinned
- [ ] #16 Docs: the UITestLaunchConfigurator comment lists everything it resets (default, pins, auto-pin bookkeeping, custom rates)
- [ ] #17 Tests: CurrenciesUITests assert position (pinned above a non-pinned row) rather than only isHittable in testOpenCurrenciesShowsFirstLaunchPinsOnTop and testSwipeToPinMovesCurrencyToTop
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot and the UI suite passes (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
