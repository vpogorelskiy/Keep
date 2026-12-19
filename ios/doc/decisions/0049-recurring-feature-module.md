# 0049. Recurring is its own feature module; Transactions reaches it through RecurringApi (2026-11-30)

Status: Accepted (KEEP-100). Moves the code of 0041; the decisions of 0041 are unchanged.

**Decision:**
- **Two packages,** like every feature: `Recurring` (the rule use cases, the occurrence generator
  `RecurringOccurrencesRunner` + `RecurringOccurrencesService`, the draft reconciler, the reminder
  scheduler, `SaveTransactionWithRepeatUseCaseImpl`, Settings › Manage › Recurring, the rule form, the
  Repeat sheet and its strings) and `RecurringApi` (the protocols that were in
  `TransactionsApi/Domain/Recurring`, `RepeatSettings`, `RecurringViewsFactory`, `RepeatFormatting`'s
  frequency texts). RecurringApi depends on Core packages only.
- **Directions:** Transactions → RecurringApi (the ↻ control, the drafts row, the Repeat sheet);
  Recurring → TransactionsApi (the generator and Save with Repeat create and update transactions
  through `Create/Update/GetTransactionsUseCase`, and catch `TransactionError`, which moved to
  TransactionsApi with its messages left in Transactions). Neither imports the other's main package.
- **The Repeat sheet belongs to Recurring** (`RepeatSettingsSection` serves it and the rule form):
  `RecurringViewsFactory.buildRepeatSheet(settings:startDate:onApply:)`, built when ↻ is tapped and
  handed to Transactions through `TransactionsViewsFactoryImplDeps`.
- **`SaveTransactionWithRepeatUseCase` stays one use case,** now in Recurring: it already needed only
  TransactionsApi use cases and repositories, so the transaction-then-rule-then-reminder order and its
  outcomes didn't change.
- **Registrations:** the rule and reminder use cases and `recurringRulesFeedback` are in
  `Container+Recurring`; the runner, `generateRecurringOccurrencesUseCase`,
  `saveTransactionWithRepeatUseCase` and `recurringViewsFactory` are in `Container+AppUI`, because they
  need Transactions' use cases or other features' (as the service and the scheduler already were).
  `TransactionsViewModel` gets `GetRecurringRulesUseCase` through its init instead of `@LazyInjected`.
- **Shared UI:** the rule form's amount sheet and Split's Receipt Total / Add Category use one
  `AmountKeypadSheet` in CoreUI (accessibility identifiers unchanged, `UITestIdentifiers.AmountSheet`).
- **Shared strings:** texts both packages show (Repeat, "Couldn't save the repeat / the reminder", Daily
  … Yearly, Every n days … years) are in `Strings.Common` (`repeat…`); the drafts row's are in
  `Strings.Transactions`. All translations were moved, not retranslated.

**Why:** Recurring was about a third of Transactions (screens, strings, a background service) and
depended on CoreDomain repositories and the store rather than Transactions' internals. Favorites, also
transaction templates reached from Settings, was already its own module. A module of its own keeps
Transactions reviewable and makes the boundary (the four integration points above) explicit.

**Rejected alternatives:**
- *Split `SaveTransactionWithRepeatUseCase`* (Transactions saves the transaction, a Recurring use case
  creates the rule): two calls the form would have to order and recover between, for no gain, since the
  use case only needs TransactionsApi.
- *Transactions keeps the Repeat sheet:* the rule form uses the same section, so Recurring would need
  Transactions' main package, or the section would be duplicated.
- *Amount sheet:* a third copy in Recurring (Budgets already has its own), or
  `TransactionsViewsFactory.buildAmountSheet` through Deps (one feature's factory serving another's form
  internals).
- *Shared strings:* a copy in each catalog (they drift), or a formatter protocol wired by AppUI into two
  Transactions view models (plumbing for two calls).
