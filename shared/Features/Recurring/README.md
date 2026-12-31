# Recurring

Recurring transactions (KEEP-077, ADR 0041): rules, the occurrence generator, due-day reminders,
Settings › Manage › Recurring with New / Edit Recurring, and the Repeat sheet the transaction form
shows. Its own module since KEEP-100 (ADR 0049). Domain types (`RecurringRule`, `RecurrenceSchedule`,
`CalendarDay`, `OccurrenceID`, `RecurringReminder`) and the repositories are in CoreDomain.

## Packages

```
RecurringApi:  CoreDomain, CoreUI, Assets
Recurring:     RecurringApi, TransactionsApi, AccountsApi, CategoriesApi, TagsApi, CoreDomain, CoreUI,
               CoreUtilities, Assets, Icons, Analytics, Storage, StorageApi, Factory
```

Transactions uses RecurringApi (the ↻ control, the drafts row, the Repeat sheet); Recurring uses
TransactionsApi (it writes transactions through `Create/Update/GetTransactionsUseCase`). Neither imports
the other's main package.

## Public API (`RecurringApi`)

| Protocol / type | What it does |
|----------|-------------|
| `GetRecurringRulesUseCase`, `ObserveRecurringRulesUseCase` | `RecurringRuleList`: rules with their status (active / ended / unsupported) and next occurrence, by next date |
| `SaveRecurringRuleUseCase` | Saves a new or edited rule: scope from Create as (`RecurringRuleScopePolicy`: draft → private, automatic → shared, every storage mode), `generateFrom` and `createdBy` set, edit semantics (`RecurringRuleEdit`: future only); a changed scope moves the rule (private ↔ shared, same id) |
| `DeleteRecurringRuleUseCase` | Deletes the rule, then its drafts and reminder setting (failures there are cleaned up by the next reconcile) |
| `SaveTransactionWithRepeatUseCase` (+ `RepeatSettings`, `RepeatOrigin`, `RepeatSaveOutcome`) | The transaction form's save with Repeat: transaction first (Add/Copy under the occurrence id of its day, or a fresh id with the day skipped when that id was deleted before), then rule (account, amount and tags per the Keep switches; automatic rules always keep account and amount; Account off ⇒ no amount) and reminder; `RepeatSaveOutcome` says what happened to the repeat |
| `GenerateRecurringOccurrencesUseCase` | `RecurringOccurrencesRunner` (serialized): due drafts or automatic transactions, then the draft reconcile (`RecurringDraftReconciler`) |
| `RecurringOccurrencesRunning` | `RecurringOccurrencesService`: triggers (launch after hydration or once the space is unavailable, foreground, day change, relevant merges), coalesced; `runNow()` for forms and notification taps (returns a `wasCancelled` report when its task is cancelled while waiting); `runCompletions()` streams the report of each finished run |
| `RecurringRemindersScheduling` | `RecurringReminderScheduler`: local notifications ("Rent is due today", never the amount) for the next up to 7 occurrences of each reminded rule (max 60, soonest first), through `RecurringReminderNotificationCentering`; permission state for the Repeat options, and `permissionUpdates()`, which their reminder section follows |
| `ResolveRecurringReminderUseCase` | What a tapped reminder opens (`RecurringReminderTarget`: draft, transaction or unavailable), after a generator run; used by both apps |
| `GetRecurringReminderUseCase`, `SaveRecurringReminderUseCase` | This device's reminder setting of a rule |
| `RecurringViewsFactory` | `buildRecurringRulesView()`, `buildRecurringRuleFormView(ruleId:)` (with `RecurringRuleFormContext` for the pickers), `buildRepeatSheet(settings:startDate:onApply:)` |
| `RepeatFormatting.frequencyName/frequencyText` | "Monthly", "Every 2 weeks": the ↻ title and a recurring draft's subtitle (strings in `Strings.Common`) |

Navigation actions (in `RecurringApi`): `RecurringRulesActions` (add, edit) from the list,
`RecurringRuleFormActions` (select account, select category) from the form; AppUI resolves them
(`RecurringRulesRouterModifier`).

## DI

- `Container+Recurring`: the rule and reminder use cases (repositories only, through the `StorageApi` keys) and
  `recurringRulesFeedback` (singleton).
- Integration's `Container+Recurring`: `recurringOccurrencesRunner` (singleton, so runs are serialized),
  `generateRecurringOccurrencesUseCase`, `saveTransactionWithRepeatUseCase` (they need Transactions' use
  cases), `recurringOccurrencesService` and `recurringReminderScheduler` (the hydration service,
  VoiceInput's notification permission), started from `AppLaunchTasks`, and `recurringViewsFactory`
  (accounts, categories, tags).

`RecurringClock` (today, now, calendar; `SystemRecurringClock` in the app) is injected so tests can fix
the day.

## Key files

| File | What it does |
|------|-------------|
| `Domain/RecurringOccurrencesRunner.swift`, `RecurringDraftReconciler.swift` | The generator and the reconcile of drafts that are no longer due |
| `Domain/RecurringOccurrencesService.swift` | When the generator runs |
| `Domain/RecurringReminderScheduler.swift` | Due-day reminders. The notification center is a protocol in RecurringApi (`RecurringReminderNotificationCentering`); Integration's `UserNotificationReminderCenter` implements it (ADR 0081), and Android's `ReminderAlarms` module (ADR 0091) |
| `Domain/RecurringRuleUseCasesImpl.swift`, `RecurringRuleListBuilder.swift` | Rule list, save (edit semantics, scope moves), delete, reminder settings |
| `Domain/SaveTransactionWithRepeatUseCaseImpl.swift` | Save with Repeat |
| `Presentation/Views/RepeatSheet.swift`, `RepeatSettingsSection.swift` + `RepeatSettingsViewModel` | The Repeat sheet; its cards (Create as, schedule, Keep from this transaction (Repeat sheet only), Remind me, each with its footnote) are shared with the rule form; the "Notifications are off" alert (Open Settings) when Remind me is turned on while notifications are off |
| `Presentation/Views/RecurringRulesScreen.swift` + `RecurringRulesViewModel` | Settings › Manage › Recurring: active, then Ended; delete alert; failure toasts (delete, and Edit Recurring that couldn't open its rule) |
| `Presentation/Views/RecurringRuleFormView.swift` + `RecurringRuleFormViewModel(+Amount)` | New / Edit Recurring (pushed table form; draft rules: ⓧ clears the account to Any account, no amount without an account; the amount on CoreUI's `AmountKeypadSheet`), Make Draft alert (Transaction → Draft moves a shared rule to this iPhone), Delete Recurring; failure toasts (save, reminder, delete; the form stays open) |
| `Presentation/ViewModels/RecurringRulesFeedback.swift` | Shared channel from Edit Recurring, which closes, to the list underneath |
| `Presentation/ViewModels/RepeatFormatting.swift` | The schedule texts only these screens show ("Every month on the 16th. Next: 16 Dec.", "2 weeks") |

## Gotchas

- Occurrence ids come from the payment (`OccurrenceID`), not the rule; editing a field of the id or the
  schedule moves `generateFrom` so past days aren't created again. The generator never runs in the
  background. Details: ADR 0041, `docs/contracts/sync-document.md`.
- Recurring analytics: the `entity_*` events of rules come from the rule use cases and
  `SaveTransactionWithRepeatUseCaseImpl`, not the repository (`.claude/rules/ios/analytics.md`).
- Strings the transaction form shows too are in `Strings.Common` (`repeat…`); the drafts row's are in
  `Strings.Transactions`. Don't add a second `Strings.Recurring` elsewhere: Integration imports both packages.
