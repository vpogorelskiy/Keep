# AppUI

The UI shell: all navigation, the tab structure and the Settings sheet. It sees only contracts (`*Api` packages, Core and the platform services AppLock and Monetization); what it needs from the features comes through `AppUIDeps`, which the Integration package supplies (ADR 0057).

## Responsibilities

- Tab bar structure and per-tab `NavigationPath` management
- All `*RouterModifier` implementations (one per feature with views)
- Stating what it needs from the features (`AppUIDeps`); the registrations are in the Integration package
- Settings sheet (`SettingsSheet`; hosts Categories, Currencies, Tags, Recurring and About as pushed screens)
- App-level concerns: color scheme preference
- App lock is connected outside AppUI: `AppLaunchTasks.runBeforeFirstFrame()` (Integration) starts `AppLockController`, and Integration's `KeepRootView` attaches the lock window with `.appLockScene` around `AppRootView` (the `AppLock` package draws it; ADR 0035)

## Dependencies

`*Api` packages, Core, StorageApi, AppLock, Monetization and Factory. No feature implementation, no SQLiteStore or AutomergeStore, and never Integration: `fastlane lint` checks it (`scripts/check_module_graph.py`). To use something from a feature, add it to the feature's Api package, then to `AppUIDeps` and to Integration's conformance (`Container+AppUIDeps.swift`).

## File Map

```
Sources/AppUI/
├── DI/
│   └── AppUIDeps.swift                # What the shell needs from the features, and AppUI's only Container key
├── Siri/                               # Siri entries (ADR 0036): DraftNotificationRouter
│                                       #   (Siri draft notifications and recurring reminders)
└── Presentation/
    ├── Routing/
    │   ├── AppDestinations.swift       # All destination enums (one per feature)
    │   ├── AboutRouterModifier.swift   # About → Open-source libraries → license
    │   ├── AccountsRouterModifier.swift
    │   ├── CategoriesRouterModifier.swift
    │   ├── CurrenciesRouterModifier.swift
    │   ├── FavoritesRouterModifier.swift
    │   ├── NotificationTapNavigator.swift # a tapped notification → Transactions tab + form; held until on screen
    │   ├── OverviewRouterModifier.swift
    │   ├── RecurringRulesRouterModifier.swift # New / Edit Recurring and their pickers (Settings sheet)
    │   ├── SettingsRouterModifier.swift
    │   ├── SplitCategoryPickerProvider.swift # Category picker with its own stack for the split sheets
    │   ├── TransactionFormRouterModifier.swift # Form pickers; split request → beginSplit()
    │   ├── TransactionsRouterModifier.swift
    │   └── VoiceInputRouterModifier.swift
    └── Views/
        ├── AddTabHitArea.swift         # "+" slot: tap → Add Transaction, hold → voice input sheet; anchors the "Hold + to speak" tip
        ├── About/                      # About screen, Open-source libraries, license text, AboutLinks
        ├── HomeScreen.swift            # Home tab layout: the three feature sections (ADR 0048)
        ├── MainTabView.swift           # Tabs + "+" slot + root-owned sheets
        ├── DocumentRecoveryScreen.swift # Blocking screen when the space file can't be used (ADR 0033)
        └── SettingsSheet.swift         # Settings sheet (gear button); hosts Categories/Currencies/Tags/Recurring/About
```

## Navigation Architecture

Four layers (destination enums, router modifiers, tab action handlers, root-owned sheets) — see `.claude/rules/ios/navigation.md` for the full rule.

**Layer 1 — Destination enums** (`AppDestinations.swift`):

```swift
enum TransactionsDestination: ViewAction { case list(categoryIds:title:selectedPeriod:) }
enum TransactionFormDestination: ViewAction { case add(prefill:), edit(id:), editDraft(id:), copy(id:), editGroup(id:) }
enum CurrenciesDestination: ViewAction   { case detail(currency:) }
enum CategoriesDestination: ViewAction   { case add, edit(id:) }
enum FavoritesDestination: ViewAction    { case add(prefill:), addFromTransaction(id:), edit(id:) }
enum FavoritesPushDestination: Hashable  { case allFavorites }   // Home › All favorites
enum VoiceInputDestination: ViewAction   { case record }
enum RecurringRuleDestination: ViewAction { case add, edit(id:) }   // pushed in the Settings sheet
```

**Layer 2 — Router modifiers** (`*RouterModifier.swift`): each registers `.navigationDestination(for: XDestination.self)` and builds the target view with a factory from `AppUIDeps`.

**Layer 3 — Tab-level handlers** (`MainTabView.swift`): maps `ViewAction` events from root views to destination pushes. Async operations (e.g. loading a favorite before building a prefill) use `Task { await MainActor.run { path.append(...) } }`.

## Tabs

| Tab | Root view factory | Router modifiers attached |
|-----|------------------|--------------------------|
| Home | `HomeScreen` with `buildHomeFavoritesView()` (`.favoritesRouter`), `buildHomeMonthCardView()` (`handleBudgetsAction`: `.openBudget` selects the Budget tab, `.createPlan` the editor sheet) and `buildHomeBalanceCardView()` (`.accountsActionHandler`) | per section as listed (handlers don't chain, ADR 0048), then `.favoritesPushRouter`, `.accountsRouter`, `.transactionsRouter`, `.categoriesRouter` on the screen. Destinations are registered there, on the stack root, not inside the scroll view: "All favorites" appends `FavoritesPushDestination.allFavorites`, Balance appends `AccountsActions.showAccounts`; both pushed screens get their router's handler |
| Transactions | `transactionsViewsFactory.buildTransactionsListView()` | `.transactionsRouter`, `.categoriesRouter`, `.accountsRouter`, `.voiceInputRouter`, `.favoritesRouter` |
| Budget | `budgetsViewsFactory.buildBudgetView()` | none; `.editPlan` / `.createPlan` present `SheetDestination.budgetEditor` (`BudgetEditorSheetHost` + `BudgetEditorRouterModifier`, which pushes the category picker) |
| Overview | `overviewViewsFactory.buildOverviewView(...)` | `.overviewRouter`, `.transactionsRouter`, `.voiceInputRouter`, `.favoritesRouter`, `.categoriesRouter` |

**Launch tab** (KEEP-088): `MainTabView` seeds `selectedTab` from `UserDefaultsKey.selectedTab` through `AppTab.launchTab(storedRawValue:)` (Home when nothing, an unknown value or the + slot is stored) and stores every change. The UI-test launch reset clears the key, so UI tests start on Home. A notification tap still switches to Transactions (`NotificationTapNavigator`).

**Rule:** Compose all relevant router modifiers on each tab root — even for modules the root view doesn't navigate to directly (e.g. `.categoriesRouter` on every tab so forms can always add categories).

## Incoming files

Files opened from outside the app (`onOpenURL`) go to `IncomingFileHandling` (`SharedAccess`'s `IncomingFileCoordinator`, supplied as `AppUIDeps.incomingFileHandler`). While it has something to show, `MainTabView` presents `SheetDestination.incomingFile` in place of Settings, waiting while a form with unsaved input is open; the "up to date" toast also comes from it. While the recovery screen is up, `AppRootView` sends the file to `DocumentRecoveryViewModel.confirmIncomingFile` instead (its overwrite prompt). Settings › Shared access is built by `sharedAccessViewsFactory` (ADR 0038).

## Settings sheet (pushed destinations)

Settings is a root-owned sheet opened by the gear button on every tab (`SheetDestination.settings`). Accounts (also pushed from Home's Balance card), Categories, Currencies, Tags, Recurring and About are pushed inside that sheet's own `NavigationStack` through `SettingsActions` resolved in `SettingsRouterModifier`. The Recurring list's `RecurringRulesActions` push New / Edit Recurring (`RecurringRuleDestination`, `RecurringRulesRouterModifier`); the rule form is pushed, not a sheet, and its account and category pickers push onto the same stack. The Manage › Recurring row's count comes from `SettingsViewsFactoryImplDeps.recurringRuleCount`. About's own pushes (`AboutActions`: Open-source libraries, license text) are resolved by `AboutRouterModifier`, composed on the sheet root. They are not separate sheets and not part of any tab's navigation stack.

## Known constraints / gotchas

- **Toasts that outlive a sheet**: `MainTabView` installs `\.toastPresenter` (CoreUI `ToastPresenter`); a sheet that closes itself with a message calls it, then dismisses.
- **First-launch intro** (IntroGuide package; its first step is the usage statistics question, ADR 0050): `AppRootView` lays `IntroGuideViewsFactory.makeIntroGuideView()` over `MainTabView` while `AppRootViewModel.isShowingIntroGuide` (from `IntroGuideStatusProviding`); the recovery screen comes first. `AppLaunchTasks.runBeforeFirstFrame()` starts `AnalyticsConsentController`, which applies the stored answer to Firebase.
- **Recovery screen**: `AppDocumentOpenCoordinator` (Integration) decides when it is needed, `DocumentRecoveryViewModel` holds its state, and `AppRootView` shows it as an overlay above `MainTabView` after closing everything presented. `--ui-recovery-case` freezes it in a state for screenshots. Settings → Developer → Space File Recovery (`Support/DevTools`) triggers it for real, on a test shared file inside the app.
- **Adding a new tab**: add the factory to `AppUIDeps` and `MainTabView`, a destination enum to `AppDestinations.swift`, a router modifier.
- Tests: `AppUITests` (AppRootViewModel, recovery ViewModel, ViewAction analytics mapping, notification tap routing, favorite taps). Run `bundle exec fastlane test_package package:AppUI`.
