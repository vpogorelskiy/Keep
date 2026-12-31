# iOS architecture

How the app is put together today. Rules for writing code are in `ios/AGENTS.md` and
`.claude/rules/ios/`; the reasons behind the choices are in `decisions/`. Update this page in the same
change when a layer, package or flow changes.

## Stack

SwiftUI, iOS 17+, Swift 5.9 tools (Swift 5 language mode). Local SPM packages. MVVM with `@Observable` ViewModels,
without Combine (ADR 0074); async/await for operations. Repositories, storage and use cases report changes through
`AsyncStream`s (`accountsUpdates()`, `documentAvailabilityUpdates()`): the current value first, then each change. A
ViewModel reads them in `.task`; one-time events go through `EventBroadcast`.
DI with Factory 2.5.3. Storage: SQLite through GRDB 7 (local queries) + Automerge 0.7.2 (synced document).
StoreKit 2 for the tip jar. Firebase Analytics behind the `AnalyticsService` protocol. Fastlane for builds and tests.

## Packages (`shared/`, `ios/Packages/`)

The folder says which app ships a package (ADR 0087). `shared/`: Core, every `*Api` package, `SQLiteStore`,
`AutomergeStore`, `StorageApi`, `AppReview`, the features the Android app shows (all but `Help` and
`WalletPayments`), `TestSupport` and `PreviewMocks`. `ios/Packages`: the rest.
Android's storage modules, `ReminderAlarms`, `SpeechInput` and `UsageReporting` are targets of `android/Package.swift`. `shared/` depends on neither `ios/` nor `android/`, and
those two never on each other.

| Layer | Packages | Contents |
|---|---|---|
| App | `Integration` | Composition root: cross-module and storage registrations, Deps conformances, launch (`AppLaunchTasks`), entry points of the App Intents |
| App | `AppUI` | UI shell: `MainTabView`, routers, root sheets; gets the features through `AppUIDeps` |
| Features | `Accounts`, `Budgets`, `Categories`, `Currencies`, `Export`, `Favorites`, `Help` (in-app guidance: TipKit feature tips, ADR 0062), `IconPicker`, `IntroGuide` (first-launch intro), `Overview`, `Settings`, `SharedAccess`, `Tags`, `Transactions`, `VoiceInput`, `WalletPayments`, each with a `<Name>Api` package | Use cases, ViewModels, screens, views factory. The Api package holds use case protocols, the views factory protocol and navigation actions |
| Services | `SQLiteStore`, `AutomergeStore` (+`AutomergeStoreApi`), `AppleFileStorage`, `StorageApi`, `Monetization` (+`MonetizationApi`), `AppLock` (+`AppLockApi`), `AppReview`, `ActionAnalytics`, `AppleSystemUI` | Repositories, sync document, the space-file provider of iCloud Drive (ADR 0073; Android's are `LocalFileStorage` and `DocumentFileStorage` in `android/Sources`, ADR 0084, 0086), tip jar (donations), App lock, review prompt, the analytics events of view actions (both apps), the UIKit system presentations (ADR 0082). `StorageApi` holds the storage contracts and the Factory keys features resolve (`Container+StorageApi`); Integration registers the implementations. CSV parsing and serialization live in `Export` |
| Core | `CoreDomain`, `CoreUI`, `CoreUtilities`, `Assets`, `Icons`, `Analytics` | Entities and repository protocols; design system and shared components; utilities, formatters, Factory setup; base `Strings`, `Strings.Common`, all `Icons.*` glyph names and `Image(icon:)`; category icon catalog and picker; analytics taxonomy |
| Support | `DevTools`, `PreviewMocks`, `TestSupport` | Fixtures, random transactions and developer screens; preview data (compiled only in Debug); helpers for unit test targets only (`waitUntil`) |

The app target (`ios/Keep/`) is thin: `KeepApp`, Firebase setup, Siri and Apple Pay App
Intents (their strings must live in the main bundle), entitlements, StoreKit configuration.

### Dependency rules

```
Keep (app target)
      |
  App/Integration            the only package that imports implementations
  |-- App/AppUI              -> *Api + Core
  |-- Features/* (impl)      -> *Api + Core
  `-- SQLiteStore, AutomergeStore, AppleFileStorage -> StorageApi, AutomergeStoreApi + Core
```

| Package kind | May depend on |
|---|---|
| App target | `Integration`, `*Api`, Core (plus Firebase, App Intents) |
| `App/Integration` | everything |
| `App/AppUI`, feature implementations | `*Api`, Core, the platform services (`ActionAnalytics`, `AppLock`, `AppReview`, `Monetization`) |
| Storage implementations (`SQLiteStore`, `AutomergeStore`, `AppleFileStorage`; Android's `LocalFileStorage`, `DocumentFileStorage`) | `StorageApi`, `AutomergeStoreApi`, Core; not each other. The file providers never import Automerge; AutomergeStore imports no UIKit, `os` or SwiftUI and uses no Apple file API (ADR 0073) |
| `AppleSystemUI` (imported by `App/Integration` only) | Core |
| `*Api` packages | other `*Api`, Core |
| Core | Core |

- `fastlane lint` checks the table for every package, its `import` lines included, and that no `Domain/` folder
  imports SwiftUI, UIKit or CoreUI, and that shared code (Core except CoreUI, the storage and `*Api` packages, every
  `Domain/` folder) imports no Apple-only framework (`scripts/check_module_graph.py`, ADR 0081). No package, its tests
  included, imports Combine or declares an `ObservableObject` or `@Published` (ADR 0074). Support packages have a rule each:
  `TestSupport` depends on nothing and is imported only by tests, `PreviewMocks` (`*Api`, Core) by the features and
  the shell, `DevTools` (`*Api`, Core) only by Integration. Why: ADR 0057.
- Every package in `shared/`, except the Support ones, also builds for Android (the `KEEP_ANDROID` block and
  `Skip/skip.yml`). The same script checks that, that they depend only on packages that do (ADR 0083), and which folder
  may depend on which (ADR 0087).
- Apple-only APIs sit behind protocols that Integration implements (ADR 0081): the log output (`LogBackend`), icon
  lemmas (`WordLemmatizing`), connectivity (`ConnectivityService`), notifications, the badge and background time.
  `OSLogBackend.install()` makes the unified log `Logger.shared`'s backend first thing at launch and from every intent
  entry point; the icon picker gets an `IconSuggester` built with `NLWordLemmatizer` from Integration. The hashes behind `OccurrenceID` and `MerchantKey` are shared pure Swift in
  CoreDomain, so every platform computes the same ids.
- Anything that needs types from two modules is registered in Integration (`Container+<Feature>.swift`), and the
  consumer receives it through a Deps protocol.
- Features depend on `StorageApi`, never on `SQLiteStore`, `AutomergeStore` or `AppleFileStorage`. The repository and document
  keys (`accountRepository`, …, `syncableStorage`, `cloudSharingStorage`, `spaceFileInspector`,
  `documentRecovery`) are declared in `StorageApi` with a placeholder that stops on an unregistered key.
  Integration's `Container+StorageRegistration.swift` registers the implementations in `registerStorage()`, called
  from Factory's `AutoRegistering` hook: Factory runs it before the first resolve or registration on
  `Container.shared`, whatever started the process (app launch, Siri or Apple Pay intent, UI-test launch,
  unit test), and again after `Container.shared.reset()`. The concrete keys (`localStore`, `syncWriteGate`,
  `automergeStoreImpl`) are internal to Integration. A feature's unit tests and previews register mocks for the
  keys they use (KEEP-120).
- `CoreDomain` and `Assets` have no dependencies; `Icons` depends only on `Assets` (section titles) and
  `CoreUtilities`, plus Factory; `CoreUI` depends only on `Assets`, `CoreDomain`, `CoreUtilities` and `Icons`;
  `CoreUtilities` only on `CoreDomain` and Factory.

## Feature anatomy

```
Router (AppUI) ──AppUIDeps──▶ ViewsFactory (protocol in Api, impl in feature)
                                   │ builds
                                   ▼
                     Screen ◀──observes── ViewModel ──▶ UseCase protocol ──▶ Repository protocol
                                                          (Api package)        (CoreDomain)
```

- Screens are passive and report user actions as `ViewAction`s; routers in AppUI turn them into pushes
  or sheets. Navigation has four layers (destination enums, router modifiers, tab action handlers,
  root-owned sheets): `.claude/rules/ios/navigation.md`. Step-by-step guide:
  `VIEWS_FACTORY_PATTERN.md`.
- The screen tree: `UI_STRUCTURE.md`.

## Launch

`KeepApp.init` registers the Firebase analytics service (not in UI-test launches) without configuring
Firebase → `AppLaunchTasks.runBeforeFirstFrame()` (synchronous: `AppLockController.start()`, so a launch with App
lock on is locked before anything is drawn, decision 0035; then `AnalyticsConsentController.start()`, which
configures Firebase and switches Analytics and Crashlytics on only if the user chose Share, ADR 0050; then
`FeatureTipsController.start()`, which configures TipKit before any view that anchors a tip appears, ADR 0062) →
`AppLaunchTasks.run()`,
in this order:

0. `DraftBadgeUpdater.start()`, before the first `await`, so it also runs in a background launch for an App
   Intent: the app icon's badge follows the number of drafts (ADR 0069).
1. `LocalStoreHydrationService.start()` (subscribes before the document opens).
2. Default currency setup and first-launch currency pins, then `PinAccountCurrenciesUseCase.start()`
   (auto-pins account currencies; decision 0029).
3. Document open (`DocumentOpenCoordinating.start()`).
4. Filling in Siri drafts left waiting (again on every return to the app), then
   `RecurringOccurrencesService.start()` (its first run waits for hydration; ADR 0041), provisional
   notification permission (ADR 0036), then `RecurringReminderScheduler.start()`.
5. Launch fixture (UI tests / screenshots only), the `--ui-shared-access-case` file if any, then currency rate refresh.

Inits never start work; everything runs from here (decision 0019), except the notification delegate
(`DraftNotificationRouter.start()`), which `KeepApp.init` sets before launch finishes so a tap
on a notification that launched the app isn't lost (ADR 0036; see Notifications below). `AppRootView` is passive; its state
lives in `AppRootViewModel` (progress of a file the user chose, incoming files) and
`DocumentRecoveryViewModel` (the blocking recovery screen, in SharedAccess; AppUI sees it as `DocumentRecoveryHandling`).

`MainTabView` opens on the tab used last (`UserDefaultsKey.selectedTab`, device-only; Home on the first
launch, never the + slot; `AppTab.launchTab`). `@SceneStorage` was rejected for it: iOS drops it when the
app is swiped away in the app switcher (KEEP-088).

**Files opened from outside the app** (iCloud link, Files, AirDrop, Mail, Join a Shared Space…) are
classified before anything is shown (`SharedAccess`, ADR 0038): `SpaceFileInspector` reads what iCloud
reports and whether the bytes are readable, `IncomingFileClassifier` picks the case, and one sheet per case
offers Join / Use / Switch / Open a Copy. Replacing the data always takes a snapshot first; opening never
merges. On Android the file is one the user picks in another app's storage, read by `DocumentSpaceFileInspector`,
and it always counts as shared. `SharedSpaceStorage` (`.iCloudDrive` / `.pickedFile`) decides which rows and texts the
Shared access screens show.

## Storage

```
ViewModel → UseCase → *RepositorySQLiteImpl ──1──▶ LocalStore (SQLite, local-store.sqlite)   ◀── all reads
                                            └─2──▶ AutomergeStore ⇄ SpaceFileProvider (AppleFileStorage: UIDocument, .keep file)
                      (both through SyncWriteGate, which holds or refuses writes without a valid document)
iCloud change / conflict ──▶ merge ──▶ DocumentChanges ──▶ LocalStoreChangeApplier ──▶ LocalStore
```

- **The SQLite store is the query store; the Automerge document is the synced source of truth**
  (decisions 0001, 0039). Every write goes to the store first (one SQL transaction), then to the document.
- **Queries run in SQL:** every `TransactionPredicate` (incl. keyword search through FTS5 trigram),
  keyset pages (`TransactionQuery`), per-currency totals (`TransactionSummary`), per-category totals
  (`CategoryTotals`, Overview) and account balances (also as of a past moment, for the trends chart),
  which are computed on read, never stored. Screens convert those totals to one currency; none sums
  transactions in memory. Streams re-read when a write touches their tables
  (`ObservedQuery`); screens can observe a page or summary (`pageUpdates`, `summaryUpdates`).
- **Hydration:** when the document opens, `LocalStoreHydrationService` fills an empty store from it in one
  transaction, or applies what changed since the heads the store last reflected (a full rebuild when
  they're unknown). Merges report the entities they touched, and `LocalStoreChangeApplier` re-reads only
  those (full rebuild for structural changes; recurring rules, budget lines and merchant categories are
  always applied incrementally, ADR 0041).
  `ReferenceRepair` hides orphaned references deterministically.
- **Document:** a single `.keep` file in the sandbox, or a shared file in iCloud Drive opened through a
  security-scoped bookmark. Format: `docs/contracts/sync-document.md`.
- **Storage providers move bytes** (ADR 0073): AutomergeStore holds the document core (parse, merge, incremental
  save) and reaches the file through `SpaceFileProvider` / `SpaceFile` (`AutomergeStoreApi`). The Apple provider
  (`AppleSpaceFileProvider`, `UIDocumentSpaceFile`) lives in `AppleFileStorage`; a conditional-write provider
  (Google Drive's ETag) returns a version mismatch, which the store merges and retries. A collection added
  after documents existed (`RecurringRule`, `BudgetLine`, `MerchantCategory`) reads every conflicting copy of its root map, so two devices
  that each created it offline lose nothing (`CollectionLayout.mergesConflictingMaps`).
- **No valid document** (decision 0033): `SyncWriteGate` holds writes during the launch or a user-chosen
  open and refuses them otherwise. `AppDocumentOpenCoordinator` decides when the blocking recovery
  screen is needed; a local file that can't be opened is rebuilt from the store automatically
  (`DocumentRecoveryService`, which also takes the 30-day snapshots before data is replaced).
- **Schema:** `DatabaseMigrator` migrations (`LocalStoreMigrator`), each tested. Synced tables can be
  dropped and rebuilt from the document; local-only tables are migrated row by row. A store that can't be
  opened is recreated empty and rehydrated. The SQLite app is a fresh install: nothing is read from or
  migrated off the earlier SwiftData builds (decision 0039).
- **Local-only data (store only):** favorites, tags no transaction uses yet, drafts
  (ADR 0037), private recurring rules and reminder settings (ADR 0041). A rebuild keeps them; Erase all
  data, opening another file and opening a space copy delete drafts, private rules and reminder
  settings (`EraseDataUseCaseImpl`, `OpenSharedFileUseCaseImpl`, `OpenSpaceCopyUseCaseImpl`). Erasing
  also deletes favorites; opening a copy deletes favorites, unused tags and recent tags. Tags on
  a transaction are synced as part of it; the tag list and counts come from them (a split, whose
  parts all carry its tags, counts once; ADR 0067). Names follow one rule (`TagName`) at every
  entry point. Renaming or removing a tag rewrites the transactions, favorites, drafts and recurring
  rules that have it in one store write; the use cases then update the device's recent tags
  (UserDefaults) (ADR 0040).
- Money is `Amount` (Int64 ten-thousandths) everywhere (decision 0014), INTEGER in the store.

## Voice input

Holding "+" (`AddTabHitArea`, which also anchors the "Hold + to speak" tip, retired once voice is opened: ADR 0062) opens `VoiceCaptureSheet`, whose `VoiceCaptureViewModel` records from the start (ADR 0032). `SpeechRecognizerService` produces the transcript, on the device where the language allows it and through Apple's servers otherwise; it sits in Integration's `Platform/` behind `SpeechRecognizing` (VoiceInputApi). `FallbackVoiceInterpreter` turns it into fields with Foundation Models when available for that language and the regex parser otherwise, and the result replaces the sheet with Add Transaction, as an `AddTransactionPrefill` with `source: .voice` whose note is the transcript prefixed with "Voice: " (localized; Siri drafts get "Siri: ").

Android has the same sheet with its own recognizer (`AndroidSpeechRecognizer`, `android/Sources/SpeechInput`), the regex parser alone and one level bar instead of the waveform (ADR 0089).

Siri (ADR 0036) uses the same interpreter: App Shortcut phrases in `Keep/AppShortcuts.xcstrings`
start a two-turn intent (Siri's question from `SiriVoicePrompts`; a typed shortcut's type is passed to the
interpreter as `expectedType`), and `SiriVoiceEntryRunner` (VoiceInput) saves a bare local
draft (ADR 0037) and lets `SiriVoiceEntryProcessor` fill it in through `VoiceTransactionDraftCreator` within
a short answer budget; past the budget Siri says "accepted" and the work continues in a background task.
Drafts are local, so nothing waits for the space file. `AppLaunchTasks` fills in leftover drafts at launch and on becoming active, and asks for
provisional notification permission. Results are local notifications
(`DraftNotifying`); tapping one opens the draft (see Notifications). The app icon's badge counts every draft
waiting for review, once the user has allowed full notifications (`DraftBadgeUpdater`, ADR 0069).

## Apple Pay payments

On iOS 27+ an in-store Apple Pay payment becomes a local draft without opening the app (ADR 0046). The
user installs a shared shortcut from an iCloud link (Settings › Transactions › Apple Pay); its Wallet
automation runs `LogWalletPaymentIntent` (app target, `Keep/ApplePay/`) with Wallet's amount,
merchant and card as text. The intent hands them to `WalletPaymentRunner` (WalletPayments, registered in
Integration):

- A run with no values is the manual test run: it records the setup check (`ApplePaySetupStore`) and
  does nothing else.
- Otherwise, inside a background task (`BackgroundTaskExtending`, CoreUtilities), `WalletPaymentDraftBuilder`
  makes the draft: the card's account from `WalletCardStore` (card name → account, device-only) or the
  default account; `WalletAmountParser` reads the amount; a payment in another currency is converted at
  the app's rates, or left empty without a rate. The draft keeps Wallet's merchant and card
  (`TransactionDraft.walletMerchant` / `walletCard`, local store v3). It is saved first, then the setup
  progress is ticked and `WalletPaymentNotifier` posts "amount · merchant · category · account" plus
  what to finish; tapping it opens the draft (`DraftNotification`, `DraftNotificationRouter`).
- A draft that can't be stored makes the intent throw, so Shortcuts shows the message. Every run sends
  `wallet_payment`.
- Merchant categories (ADR 0053): the Space's merchant → category mappings are synced, in the document's
  `MerchantCategory` collection and the store's `merchant_category` table
  (`MerchantCategoryRepositorySQLiteImpl`). The id is a hash of the normalized merchant (`MerchantKey`),
  so devices learning the same merchant offline write one mapping. After the transaction form saves an
  Apple Pay draft as an expense with a category the merchant doesn't get yet, it asks whether to always
  use it (`LearnMerchantCategoryUseCase`, after the card question); Always Use saves the mapping. A
  split or a confirm from the list asks nothing. `WalletPaymentDraftBuilder` fills the next draft's
  category from it while that expense category exists, and the notification shows it.

Each build reads its own shortcut link from Info.plist (`KeepApplePayShortcutURL`, build setting
`KEEP_APPLE_PAY_SHORTCUT_URL`), since the shortcut's action names the bundle ID.

## Recurring transactions

A recurring rule (ADR 0041) repeats an expense or income. Domain types are in CoreDomain
(`RecurringRule`, `RecurrenceSchedule`, `CalendarDay`, `OccurrenceID`, `RecurringReminder`); use cases,
the generator, the reminder scheduler, the screens and the Repeat sheet are in the Recurring feature
module, with protocols and `RecurringViewsFactory` in RecurringApi (ADR 0049). Transactions keeps the
↻ control of the transaction form, the drafts row and the draft use cases (Skip, confirm), and reaches
Recurring only through RecurringApi; Recurring reaches transactions through TransactionsApi. The
generator and `SaveTransactionWithRepeatUseCase` need both, so they are registered in Integration.

- **Storage:** private rules in the local-only table `recurring_rule_local`, shared rules in the synced
  table `recurring_rule` and the document's `RecurringRule` collection
  (`RecurringRuleRepositorySQLiteImpl` hides both). Per-device reminder settings in the local-only
  `recurring_reminder`. Pending occurrences are local drafts (`draft` rows with `recurringRuleId` and
  `occurrenceDay`). The scope follows Create as (`RecurringRuleScopePolicy`, every storage mode): draft
  rules are private, automatic ones shared, and `RecurringRule.validate()` refuses a rule whose scope
  doesn't match; switching Create as moves the rule (Transaction → Draft asks first).
- **What a rule needs** (`RecurringRule.validate()`): a category always; a draft rule may have Any
  account and Any amount, but an amount needs an account (its currency); a Transaction rule needs its
  account and amount. An Any-account rule's drafts have no account, like an uninterpreted Siri draft.
- **Generator:** `RecurringOccurrencesRunner` (one run at a time) creates the due drafts, or transactions
  for automatic rules, under payment-based occurrence ids, then reconciles drafts that are no longer due.
  `RecurringOccurrencesService` runs it at launch after hydration (or once the space turns out to be
  unavailable: `LocalStoreHydrationService.waitUntilHydratedOrUnavailable()`), on foreground, on day
  change, after merges that touched rules or transactions (`LocalStoreHydrationService.storeChanges()`), and
  coalesces bursts; forms run it after saving a rule. Nothing runs in the background. Without a document,
  only private rules generate (shared rules are skipped, `RecurringOccurrencesReport.skippedSharedRules`).
  A schedule ends at year 9999 (later days have no `yyyy-MM-dd` form).
- **Saving with Repeat:** `SaveTransactionWithRepeatUseCase` saves the transaction (Add/Copy under the
  occurrence id of its day, or a fresh id with the day skipped when that id was deleted before), then
  the rule (the transaction's type, category and name; account, amount and tags per the Repeat sheet's
  Keep switches, `RepeatSettings.keepsAccount`/`keepsAmount`/`keepsTags`; an automatic rule always keeps
  the account and amount) and this device's reminder setting; a failed rule or reminder leaves the transaction saved,
  and the form closes with a toast. The rule form (`RecurringRuleFormViewModel`) stays open on a failed
  reminder instead, and its next ✓ updates the saved rule. Edit Recurring that can't open its rule
  closes and tells the list underneath through `RecurringRulesFeedback`. Deleting a recurring draft
  (`DeleteDraftUseCase`) adds its day to the rule's
  `skippedDates` first (a failed skip keeps the draft, logged and tracked). Confirming a recurring draft
  (`ConfirmDraftUseCase`, also as a split) whose id was deleted before saves under a fresh id
  (`transactionId(confirmingDraftId:)`) and, only once the transaction or split is saved, skips its day
  (`recordConfirmation(ofDraftId:savedAs:)`): the document refuses writes to a tombstoned id, and a
  failed save leaves the day unskipped and the draft in place.
- **Unsupported rules** (unknown type or frequency, interval outside 1...999, a day that isn't valid)
  load and round-trip unchanged, are listed without a next date and can be deleted, not edited or
  generated (ADR 0041).
- **Reminders:** `RecurringReminderScheduler` keeps pending local notifications for the next up to 7
  occurrences of each reminded rule (60 overall, soonest first, identifiers
  `recurring-reminder.<ruleId>.<day>`, text "<Name> is due today", no amount), so a rule keeps
  reminding while the app stays closed. It
  reschedules after each generator run, any rule or reminder change (its repositories' streams: edits
  here, sync-driven rule changes, Erase all data, another file or a space copy opened), foreground, and
  clock or time-zone change. Without notification permission nothing is scheduled. The permission helper
  (`NotificationAuthorizing`) is in CoreUtilities, shared with Siri drafts. Android runs the same scheduler over its own
  notification center (`AndroidReminderCenter`, ADR 0091).

## Notifications

`DraftNotificationRouter` (AppUI) is the notification center delegate for draft notifications (Siri
entries, Apple Pay payments) and recurring reminders. A reminder carries its rule and day: `ResolveRecurringReminderUseCase` (Recurring, shared with Android) runs the generator first (so the
occurrence exists, also on a cold launch), then opens its draft, else the transaction with the
occurrence id (edit), else shows "Couldn't open this transaction". While the space can't be opened
(`DocumentAvailability.unavailable`, also when it turns out so while the generator waited) a tap of
either kind opens nothing: no generator run, no form, no toast, only a log entry (decided in KEEP-077's
review; the recovery screen usually covers the app then). `MainTabView` applies the result
through `NotificationTapNavigator`: it switches to the Transactions tab and presents the form, replacing
any open sheet. A tap that arrives before the tab view is on screen (a cold launch) is held until it
appears, since SwiftUI drops a sheet presented that early.

## Cross-cutting

- **Localization:** per package (`Strings+<Feature>.swift` + its own `Localizable.xcstrings`, 21 locales);
  shared strings in `Strings.Common` (Assets). App Intents strings stay in the app target.
- **Analytics:** screen views via `.trackScreen`, ViewActions mapped automatically in AppUI, CRUD events
  at the repository layer (recurring rules: in their use cases): `.claude/rules/ios/analytics.md`.
  Nothing reaches Firebase (Analytics or Crashlytics) until the user answers Share on the first-launch
  question or turns on About › Support › Share usage statistics (`AnalyticsConsentController`, ADR 0050).
- **Privacy manifest:** `Keep/PrivacyInfo.xcprivacy` (bundled through the synchronized app
  folder). It says the app doesn't track and lists the data Firebase collects after consent (the App Store
  privacy label). It also gives reasons for the required-reason APIs in the code linked into the app
  binary, which means our packages plus static SDKs without a bundled manifest (GoogleAppMeasurement,
  automerge's Rust core): UserDefaults `CA92.1`, file timestamps `C617.1` + `3B52.1`. The other SDKs ship
  their own manifests (KEEP-117 notes).
- **Donations** (ADR 0045): the app is free; people can leave a tip through consumable IAPs. The code
  says "donation", the UI "tip". `DonationService` (MonetizationApi) is `StoreKitDonationService` over
  a `DonationStore` seam in Beta and Release (product ids: the build's `KeepTipProductPrefix` plus the
  tier; Beta has its own products) and `MockDonationService` in Debug and UI tests (`USE_MOCK_IAP`, outcome from
  `-dev.mock.donationOutcome`). Options are plain `DonationOption` values, not StoreKit `Product`
  (the layering of decision 0034, kept by 0045). `AppLaunchTasks` starts the service, which finishes
  donations StoreKit delivers later (Ask to Buy). Donations unlock nothing; a verified one sets the device-local `hasDonated` flag. The
  sheet is `.donationSheet(isPresented:source:)` from MonetizationApi; Monetization builds its screen through the
  `DonationViewsFactory` AppUI's root puts into the environment (ADR 0088). The one-time support card on
  Overview (`SupportCard` + `SupportCardViewModel`, one per launch, registered in Integration because it reads
  AppReview's `hasRequestedReviewThisSession`) asks the pure `SupportPromptPolicy` each time Overview
  appears: 30 transactions (`appReviewTransactionsCreated`), 14 days since the count started
  (`supportCardCountingSince`), not shown before, no donation.
  A build can switch tips off (`KEEP_TIPS_ENABLED`, NO in Release 1.0; ADR 0045's update of 2026-12-14):
  `DonationService.isAvailable` is then false, `SupportKeepEntry` hides the Support Keep rows of Settings and
  About, and the support card only counts.
- **App identifiers** (ADR 0060): bundle ID, App Store ID, iCloud container, space file type and tip product
  prefix are
  build settings in `Config/<configuration>.xcconfig` (shared ones in `Shared.xcconfig`). The entitlements
  use them directly; code reads them from Info.plist (`KeepAppStoreID`, `KeepDocumentType`,
  `KeepICloudContainer`, `KeepTipProductPrefix`), each in the module that owns the concept. Only the `NSUbiquitousContainers` key
  repeats the container, since Xcode doesn't expand keys (`AppIdentifiersTests` compares them). The log
  subsystem is the bundle ID.
- **Developer tools:** Debug and Beta builds (`ALLOW_IAP_BYPASS`) add the Developer section in
  Settings (Add Transactions, Space File Recovery, Data Store Inspector — each store's file facts,
  entity counts incl. tombstones and content checksum, KEEP-176); Release compiles it out.
- **App lock:** `AppLockController` (state, the delay measured on `CLOCK_MONOTONIC` so it counts through
  sleep, `LAPolicy.deviceOwnerAuthentication`) and `AppLockWindowPresenter`, a `UIWindow` at `.statusBar - 1` that shows the lock screen or the privacy
  cover above every sheet. Integration's `KeepRootView` attaches it with `.appLockScene`. The package is shared; Android
  has its own window and authentication (decision 0090). The setting is device-only
  (UserDefaults). Intents that read data must require authentication (decision 0035).
- **Design system:** tokens generated from `design/tokens.json` into `Colors.xcassets`; components in
  `CoreUI/DesignSystem` (Calm Native).
- **System presentations (ADR 0082):** shared screens share files, export them, open documents, browse documents
  and show the Custom period popover through CoreUI's `PlatformPresenters` and its modifiers (`.shareFileSheet`,
  `.exportFileSheet`, `.openDocumentSheet`, `.documentBrowserSheet`, `.anchoredPopover`). The UIKit side is
  `Services/AppleSystemUI` (`ApplePlatformPresenters`), registered by Integration and put into the environment by
  `KeepRootView`. No UIKit representable lives in Core, Features or AppUI (SwiftLint
  `uikit_representable_in_shared_ui`), except the categories list under `#if os(iOS)`.
