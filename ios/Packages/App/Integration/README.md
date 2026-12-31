# Integration

The composition root (ADR 0057): the only package that imports feature and storage implementations. The app target
gets the root view, the launch tasks and the App Intents entry points from here.

`Integration → AppUI`, never the reverse. A registration belongs here only when it needs more than one module's
types; otherwise it stays in the feature's own `Container+<Feature>.swift`.

## File map

```
Sources/Integration/
├── DI/
│   ├── Container+<Feature>.swift          # cross-module registrations, one file per feature
│   ├── Container+AppUI.swift              # what the shell is built from: root view, launch tasks, notification router
│   ├── Container+AppUIDeps.swift          # AppUI's view of the features (`AppUIDeps`)
│   ├── Container+Hydration.swift          # LocalStoreHydrationService
│   ├── Container+PlatformPresenters.swift # the UIKit presenters (AppleSystemUI) for CoreUI's PlatformPresenters
│   └── Container+StorageRegistration.swift # storage keys; `autoRegister()` runs before the first resolve
├── Intents/IntentEntryPoints.swift        # what the app's Siri and Apple Pay intents call
├── Platform/                              # iOS implementations of the protocols shared packages declare (ADR 0081)
├── Presentation/KeepRootView.swift        # the app's root view: AppUI's root + platform presenters + App lock scene
└── Startup/                               # AppLaunchTasks, document open, lifecycle notifications, OSLogBackend
```

## iOS implementations of shared protocols (`Platform/`, `Startup/`)

Shared packages import no Apple-only framework (lint, ADR 0081); the implementations live here:
`OSLogBackend` (`Logger`), `NLWordLemmatizer` (icon suggestions), `NetworkReachability` (`ConnectivityService`),
`UserNotificationBadgeSetter`, `UIApplicationBackgroundTasks`, `UserNotificationReminderCenter` (Recurring reminders)
and `UserNotificationPaymentPoster` (Apple Pay notifications). `container.connectivityService` and
`container.backgroundTaskExtender` (`Platform/Container+Platform.swift`) resolve two of them, `iconSuggester`
(`DI/Container+IconPicker.swift`) a third. `OSLogBackend.install()` makes the unified log `Logger.shared`'s backend: it
runs first in `KeepApp.init` and at the top of every `IntentEntryPoints` method, so an intent that starts the process
logs to the unified log too. A new Apple-only capability gets a protocol in the shared package and its implementation here.

## Cross-module registrations (`DI/`)

| Registration | What it wires |
|---|---|
| `platformPresenters` | `ApplePlatformPresenters` (`Services/AppleSystemUI`): the UIKit share sheet, document pickers, document browser and Custom period popover behind CoreUI's `PlatformPresenters` (ADR 0082). `KeepRootView` puts it into the environment as `\.platformPresenters`; only Integration imports AppleSystemUI |
| `accountsViewsFactory` | `AccountsViewsFactoryImpl(deps: ContainerAccountsViewsFactoryDeps())`: exchange rates from Currencies and analytics, passed on to `AccountsViewModel` (net worth) |
| `favoritesViewsFactory` | `FavoritesViewsFactoryImpl(deps: ContainerFavoritesViewsFactoryDeps())` |
| `transactionsViewsFactory` | `TransactionsViewsFactoryImpl(deps: ContainerTransactionsViewsFactoryDeps())`: also the Recurring parts the form and list use (Repeat sheet, Save with Repeat, the rules of recurring drafts) |
| `recurringViewsFactory` | `RecurringViewsFactoryImpl(deps: ContainerRecurringViewsFactoryDeps())`: Manage › Recurring, the rule form and the Repeat sheet, with accounts, categories and tags (ADR 0049) |
| `settingsViewsFactory` | `SettingsViewsFactoryImpl(deps: ContainerSettingsViewsFactoryDeps())` (uses `MainActor.assumeIsolated`) |
| `overviewViewsFactory` | `OverviewViewsFactoryImpl(deps: ContainerOverviewViewsFactoryDeps())`; its `makeTopCard()` puts Monetization's `SupportCard` at the top of the root Overview |
| `featureTipsController`, `featureTipEvents`, `featureTipPreviewing` (Help) | TipKit at launch and the tip events (ADR 0062): one controller, configured in `AppLaunchTasks` and handed as `FeatureTipEventReporting` to the transaction form (`ContainerTransactionsViewsFactoryDeps`) and the shell (`ContainerAppUIDeps`, voice opened), and as `FeatureTipPreviewing` to Settings › Developer (`ContainerSettingsViewsFactoryDeps`) |
| `featureTipAnchoring` (Help) | `TipKitFeatureTipAnchoring`, the TipKit popovers behind HelpApi's `.featureTip(_:arrowEdge:)` (ADR 0062). `KeepRootView` puts it into the environment as `\.featureTipAnchoring` |
| `supportCardViewModel` | The one-time support card (ADR 0045), one per launch: the donation service (Monetization) next to AppReview's `hasRequestedReviewThisSession`. `MainTabView` calls `evaluate()` when the Overview tab appears |
| `budgetsViewsFactory`, `getBudgetMonthSummaryUseCase` | `BudgetsViewsFactoryImpl(deps: ContainerBudgetsViewsFactoryDeps())` and `GetBudgetMonthSummaryUseCaseImpl`: Categories, Currencies, Accounts and Transactions use cases plus the effective default currency (ADR 0042) |
| `iconPickerViewsFactory`, `iconSuggester` | `IconPickerViewsFactoryImpl(suggester:)` with one `IconSuggester` whose lemmatizer is `NLWordLemmatizer` (ADR 0081) |
| `voiceInputViewsFactory` | `VoiceInputViewsFactoryImpl(deps: ContainerVoiceInputViewsFactoryDeps())` |
| `currenciesViewsFactory` | `CurrenciesViewsFactoryImpl(deps: ContainerCurrenciesViewsFactoryDeps())`: Currencies screens show accounts through `GetAccountsUseCase` |
| `pinAccountCurrenciesUseCase` | Currencies' `PinAccountCurrenciesUseCase` with Accounts' `ObserveAccountsUseCase`: pins account currencies (decision 0029) |
| `devToolsDeps` | What `Support/DevTools` needs from outside: the recurring generator and retrying the document open |
| `siriVoiceEntryProcessor`, `siriVoiceEntryRunner` | Siri voice entries (ADR 0036, 0037): the VoiceInput runner and processor with the accounts, categories, tags and draft use cases |
| `walletPaymentRunner`, `walletPaymentNotifier`, `walletPaymentsViewsFactory` | Apple Pay payments (KEEP-103, ADR 0046): the WalletPayments runner with the accounts, currencies and draft use cases, payment notifications on VoiceInput's notification permission (silent under UI tests), and Settings › Apple Pay. `Startup/UITestApplePaySeeder` seeds the connected state for `--ui-apple-pay connected` |
| `draftNotificationRouter` | `DraftNotificationRouter` (AppUI): notification center delegate for draft notifications (Siri, Apple Pay) and recurring reminders (a reminder runs the generator through `ResolveRecurringReminderUseCase`, then opens its draft, else its transaction, else the "Couldn't open this transaction" toast; while the space is unavailable a tap of either kind opens nothing and is only logged). `MainTabView` switches to Transactions and presents the form through `NotificationTapNavigator`, which holds a tap until the tab view is on screen (cold launch). Started from `KeepApp.init` |
| `draftBadgeUpdater` | Transactions' `DraftBadgeUpdater` (ADR 0069): the app icon's badge counts the drafts. It needs UIKit's became-active notification (`AppLifecycleNotifications`), which features don't import. `SilentBadgeSetter` under UI tests. Started from `AppLaunchTasks.run()` |
| `recurringOccurrencesService`, `recurringReminderScheduler` | Recurring occurrence generator triggers and due-day reminders (KEEP-077), both started from `AppLaunchTasks.run()`; the scheduler shares VoiceInput's `notificationAuthorization` |
| `recurringOccurrencesRunner`, `generateRecurringOccurrencesUseCase`, `saveTransactionWithRepeatUseCase` | The generator (one runner, singleton) and Save with Repeat (Recurring), which write transactions through Transactions' use cases (`ContainerRecurringTransactionWriterDeps`) |

Each `Container*Deps` struct is a private type in the feature's `Container+<Feature>.swift` that conforms to the feature's `*ViewsFactoryImplDeps` protocol and pulls from `Container.shared`.

## App-level startup work

`KeepApp.init` → `AppLaunchTasks.run()` (`Startup/AppLaunchTasks.swift`), in order:
the drafts badge (`DraftBadgeUpdater.start()`, before the first `await`, ADR 0069),
`LocalStoreHydrationService.start()`, default currency and first-launch pins,
`PinAccountCurrenciesUseCase.start()`, document open, filling in Siri drafts left waiting (also on every
return to the app), recurring occurrences, provisional notification permission, recurring reminders,
launch fixture, currency rates. Inits never start work; add new launch work here (decision 0019). The one exception is the notification delegate (`DraftNotificationRouter.start()`), set in `KeepApp.init` so a tap that launched the app isn't lost (ADR 0036).

## Tests

`IntegrationTests`: `ContainerRegistrationsTests` resolves every key registered here (add a line for a new one);
storage and recurring registrations, document open. Run `bundle exec fastlane test_package package:Integration`.
`Storage/` tests the store over real Apple files, the two packages Integration wires together (ADR 0073):
`AppleFileStoreTests` (round trips, sharing on and off, external merges, launch with a link),
`DocumentOpenFailureTests`, `DocumentRebuildTests`, `ConflictCopyTests` and `DocumentDiagnosticsTests` (developer builds). They build the store with
`AutomergeStoreImpl.appleFiles(…)` (`Storage/AppleFileStoreFactory.swift`).
