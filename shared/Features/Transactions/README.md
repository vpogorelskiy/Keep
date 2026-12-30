# Transactions

Domain and presentation layer for transaction management. The most complex feature module — it has cross-feature deps (Accounts, Categories, Currencies), a draft transaction system (drafts come from Siri and from recurring rules), voice input prefill, the Add Transaction sheet with its in-place split mode and ↻ Repeat control, and a grouped/sectioned list with currency conversion. Recurring rules, their generator, reminders, screens and the Repeat sheet are in the Recurring package (`../Recurring/README.md`), reached through RecurringApi.

## Targets

| Target | Purpose |
|--------|---------|
| `TransactionsApi` | Public protocols and factory API — zero external dependencies |
| `Transactions` | Implementations, ViewModels, Views |
| `TransactionsTests` | Unit tests |

## Dependencies

```
TransactionsApi:  CoreDomain, CoreUI
Transactions:     TransactionsApi, CoreDomain, CoreUI, CoreUtilities, Assets,
                  PreviewMocks (Debug previews), StorageApi, AccountsApi, CategoriesApi, CurrenciesApi,
                  FavoritesApi, RecurringApi, TagsApi, WalletPaymentsApi, Factory
```

**Note:** other features are imported as **Api products only** (`AccountsApi`, `CategoriesApi`, `CurrenciesApi`, `RecurringApi`, …). The concrete use cases are injected from Integration via `TransactionsViewsFactoryImplDeps`.

**Android (ADR 0076):** with `KEEP_ANDROID=1` the manifest builds the same sources without the tests, so every new file
must compile there. What differs: deleting offers Undo (`RestoreTransactionsUseCase`, `RestoreTransactionsUseCaseImpl`),
a row has a long-press menu with the swipe actions (`TransactionRowAction`) and no Favorite, and the form gets no
`recurringViewsFactory`, which hides ↻. Workarounds for SkipUI are helpers in `CoreUI/Compatibility`.

## Public API (`TransactionsApi`)

### Use case protocols

| Protocol | Signature |
|----------|-----------|
| `GetTransactionsUseCase` | `execute(predicates:) async throws -> [Transaction]` |
| `GetTransactionSummaryUseCase` | `execute(predicates:relativeTo:) async throws -> TransactionSummary` (count + per-currency totals, summed in SQL) |
| `GetCategoryTotalsUseCase` | `execute(predicates:) async throws -> [CategoryTotals]` (per category and account, summed in SQL; Overview) |
| `GetAccountBalancesUseCase` | `execute(asOf:) async throws -> [String: Amount]` (transactions balance per account at a moment; Overview) |
| `ObserveTransactionsUseCase` | `execute() -> AsyncStream<[Transaction]>`: the current transactions, then each change (ADR 0074) |
| `CreateTransactionUseCase` | `execute(transaction:) async throws` |
| `UpdateTransactionUseCase` | `execute(transaction:) async throws` |
| `DeleteTransactionUseCase` | `execute(id: String) async throws` (one transaction, or one part of a split); `execute(groupId:) async throws` (every part of a split, one batch) |
| `SaveGroupTransactionUseCase` | `execute(groupId:parts:isEditing:) async throws`: a split's parts with the `groupId` stamped on each; edit updates, creates and deletes parts in one batch (ADR 0067) |
| `RestoreTransactionsUseCase` | `execute(_:) async throws`: saves deleted transactions again under new ids; a split's parts keep their `groupId` (Undo, offered on Android only) |
| Drafts: `GetDraftsUseCase`, `ObserveDraftsUseCase`, `SaveDraftUseCase`, `UpdatePendingDraftUseCase`, `ConfirmDraftUseCase`, `DeleteDraftUseCase` | `ConfirmDraftUseCase` saves under a fresh id when the draft's id was deleted before, and skips the day only after the save (`recordConfirmation(ofDraftId:savedAs:)`, also for a split); `DeleteDraftUseCase.execute(id:)` skips a recurring draft's day first; `execute(confirmedDraftId:)` removes a draft saved another way (a split) without a skip |
| `DraftBadgeUpdating` | `start()`: keeps the app icon's badge equal to the number of drafts (ADR 0069). `DraftBadgeUpdater` (Domain) follows `ObserveDraftsUseCase`, writes one count at a time through `AppBadgeSetting` (CoreUtilities) and sets it again when the app becomes active; Integration registers it and `AppLaunchTasks` starts it |
| Apple Pay merchants: `LearnMerchantCategoryUseCase` | `proposal(merchant:categoryId:)` says whether remembering a category would change the merchant's mapping (none yet, or another one); `remember(_:)` saves it (ADR 0053). The form asks after saving an Apple Pay draft (`WalletPaymentQuestions`) |

`TransactionError` (what Create/Update refuse) is in TransactionsApi; its localized messages are here.

### Recurring (RecurringApi, ADR 0041, 0049)

The form saves with Repeat through `SaveTransactionWithRepeatUseCase`, runs the generator after a new
rule (`RecurringOccurrencesRunning.runNow()`), shows the Repeat sheet
(`RecurringViewsFactory.buildRepeatSheet`, which asks for the reminder permission itself) and the ↻ title (`RepeatFormatting.frequencyText`); the list reads the rules of recurring drafts
(`GetRecurringRulesUseCase`). All of them come from Integration through `TransactionsViewsFactoryImplDeps`.
`DeleteDraftUseCase` and `ConfirmDraftUseCase` write the rule's skipped days through
`RecurringRuleRepository` (CoreDomain) directly.

### Views Factory

```swift
public protocol TransactionsViewsFactory {
    func buildTransactionsListView() -> AnyView
    func buildAddTransactionView(prefill: AddTransactionPrefill?) -> TransactionFormViewResult
    func buildEditTransactionView(id: String) -> AnyView
    func buildEditDraftView(id: String) -> AnyView
    func buildCopyTransactionView(id: String) -> AnyView
    func buildTransactionsListView(categoryIds: Set<String>?, initialSelectedPeriod: SelectedPeriod?) -> AnyView
}

// Form context — lets router modifiers drive category/account pickers and start a split
public protocol TransactionFormContext: AnyObject { ...; func beginSplit() }
// Category picker for the split sheets, supplied by Integration through TransactionsViewsFactoryImplDeps
public protocol SplitCategoryPickerProviding { func categoryPicker(type:onSelect:) -> AnyView }
public struct TransactionFormViewResult { var view: AnyView; var context: TransactionFormContext }
```

### Navigation actions

In `TransactionsApi` (`Presentation/`), with `AddTransactionActions` and `SplitTransactionActions` of the form.

```swift
enum TransactionsNavigationActions: ViewAction {
    case addTransaction
    case editTransaction(id: String)
    case editDraft(id: String)
    case copyTransaction(id: String)
    case startVoiceInput
    case addFavorite(transactionId: String)
}
```

## DI registrations (`Container+Transactions.swift`)

Registers the use case protocols against their `*Impl` types. **Does not** register `transactionsViewsFactory` — that lives in Integration's `Container+Transactions.swift` because it requires cross-feature deps.

## Cross-feature deps pattern

`TransactionsViewsFactoryImpl` requires `GetAccountsUseCase`, `GetCategoriesUseCase`, `GetCurrenciesUseCase`. These come from other feature modules, so they are injected via `TransactionsViewsFactoryImplDeps` protocol (defined in `TransactionsApi`). Integration supplies the concrete conformance in its `Container+Transactions.swift`.

## Key files

Sources are grouped by screen under `UI/`: `List/` (the transactions list), `Add/` (the Add Transaction sheet and its coordinator), with `Plain/`, `Split/` and `Common/` (shared by both forms) inside it. Each folder holds views and view models together.

| File | What it does |
|------|-------------|
| `TransactionsViewModel.swift` | List state, period grouping, draft section, search (in the store), currency conversion. The rows are `listItems`: the fetched transactions with each split's parts merged into one row by `SplitRowMerger` (`SplitRowMerger.swift`; not with a category filter, and in search only when every part matched; ADR 0067). Period totals come from the store's summary of the list's (or the search's) predicates; only the day totals of the shown rows are summed in memory. Loads and searches replace the running one, and a result is dropped when the period, query or a newer load changed meanwhile |
| `UI/Add/AddTransactionSheet.swift` | The Add Transaction sheet (Calm Native): header, Save and favorite button, every sheet and alert (date, tags, favorites, Repeat, the split input sheet, the Apple Pay questions), the note overlay, the post-save flow and the voice outline timer. It shows `AddTransactionPlainForm` or `AddTransactionSplitForm`, each built with its own view model, in a `ViewThatFits`: as it is, or in a `ScrollView` when the screen is too short (iPhone SE). `FittingForm` lets a few points of overflow count as fitting. Previews: `AddTransactionSheetPreviews.swift` |
| `AddTransactionSheetViewModel.swift` (+`+Mode`) | The sheet's coordinator: owns the form view models, switches between them, loads what is edited, handles the date, implements `TransactionFormContext` for the router. `start()` runs from the sheet's `.task`: it loads and follows accounts, categories and favorites, and runs again when a pushed picker closes. A load the picker cancelled is repeated, a finished one isn't |
| `TransactionFormDetails.swift` | The fields both forms share (date, account, tags, note, name) and the accounts, categories and tags they are picked from. One instance, so nothing is copied between the forms, and both derive their `state` from it |
| `PlainFormViewModel.swift` (+`+Repeat`) | Expense, Income or Transfer: amounts, category, favorites (a favorite picked or named with the star is saved after the transaction, ADR 0066), Repeat, validation, save. Lives as long as the sheet, so an abandoned split returns to it unchanged |
| `UI/Add/Split/SplitFormViewModel.swift` | The split form: drives a `SplitSession`, validates, saves its parts under one `groupId`. Exists only while the sheet splits |
| `TransactionFormLoader.swift`, `WalletPaymentQuestions.swift`, `TransactionFormBuilder.swift` | Helpers of the above: what the sheet opens on (plain transaction, draft, or a saved split's parts by `groupId`); the card and merchant questions after an Apple Pay draft; the transactions to save, pure |
| `UI/Add/Split/SplitSession.swift` | Split model, pure value types: `SplitSession` (split mode from tap to save/cancel, Add → Split entry table), `SplitBreakdown` (total + `SplitPart`s, remainder/overage), `SplitInput` (the value being typed). Display state: `SplitViewState` / `SplitInputViewState` in `SplitViewState.swift`, built from a session by the pure `SplitViewStateBuilder` |
| `UI/Add/Split/SplitAmountSheet.swift` | Receipt Total / Add Category on CoreUI's `AmountKeypadSheet` (keypad strings: `AmountInputBuffer`, CoreUI) |
| `TransactionSectionViewModel.swift` | Section header, daily total, row list; supports draft section rendering |
| `TransactionValidation.swift` | Validates form input; distinguishes draft vs non-draft validity |
| `CreateTransactionUseCaseImpl.swift` | Validates, then writes; localizes `TransactionError` (TransactionsApi) |
| `TransactionsViewsFactoryImpl.swift` | Builds all views; takes `deps: TransactionsViewsFactoryImplDeps` |
| `UI/List/DraftRowOrigin.swift` | Draft row glyph and subtitle (↻ / mic): "Weekly", "Interpreting…" |

## Known constraints / gotchas

- **Draft transactions**: Siri and recurring rules create them (local-only, ADRs 0037, 0041); the form never does. `editDraft` opens the normal form and saving confirms the draft; ↻ is hidden there. Deleting a recurring draft ("Skip") records the skip on its rule.
- **Recurring rules** live in the Recurring package; occurrence ids come from the payment (`OccurrenceID`), so a transaction saved under one stops the generator from drafting that day. Details: ADR 0041, `docs/contracts/sync-document.md`.
- **Splits** are a mode of the Add Transaction sheet with a form and view model of their own (decision 0021): saved through `SaveGroupTransactionUseCase` as parts sharing a `groupId`, with no parent record (ADR 0067); Save needs remainder 0, nothing corrects a mismatch. Editing a saved split (`editGroup`, with a part's id or the split row's id, which is the `groupId`) opens the same form in split mode. Tags, description and note are saved on every part; when parts disagree, the form shows the longest description and note and the union of the tags (`Transaction.mergedSplit`, TransactionsApi).
- **`AddTransactionPrefill`** lives in `CoreDomain` (not in `TransactionsApi`) so it can be shared with VoiceInput and Favorites without creating cross-feature imports.
- **`TransactionFormContext`** is a class protocol (reference type) — the router holds a reference to the context returned from `buildAddTransactionView` and calls methods on it to propagate picker selections back into the form.
- **Currency conversion** in the list is done in `TransactionsViewModel`, which has access to `getCurrenciesUseCase` via DI.
- No pagination — `GetTransactionsUseCase` returns all matching transactions. Performance is acceptable at MVP scale (<10k).
