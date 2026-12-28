# 0074. View models on `@Observable`, repository streams on `AsyncStream` (2026-12-20)

Status: Accepted (KEEP-128, pilot on Tags). The rest of the app moved in KEEP-133 to KEEP-136, after the
go decision on the Android app (KEEP-113); no package imports Combine. The rules are in `.claude/rules/ios/swift-style.md` → "State"
and `swift-correctness.md` → "State and main actor".

**Decision:**
- **View models** are `@MainActor @Observable final class`, without Combine, and get their services through
  `init(deps:)`. Private state that no view reads is `@ObservationIgnored`.
- **Views** own their view model with `@State`.
- **Streams** are functions that return `AsyncStream`, at the repository (`tagUsageUpdates()`) and the use case.
  - Each call makes its own stream: the current value first, then every change.
  - Values are whole snapshots, so only the newest unread one is kept.
  - The stream has no error case. A failed read is logged where it happens, and the reader keeps what it has.
- **Subscriptions** are a `for await` loop in an `async` method that the view calls from `.task`. SwiftUI cancels it
  when the view goes away, and a view that comes back reads again and gets the current value.
- **Until KEEP-133** (done, see the update below), `ObservedQuery` held its value in a Combine subject, and a consumer that needed a publisher
  got one from `AnyPublisher.following` (Settings' tag count).

**View model inits only store and bind.** With `@State` this is a requirement, not a preference. Measured with
Xcode 27.2 in a macOS test program that rendered a view five times:

| How the view gets its model | Instances created |
|---|---|
| Default value of the `@State` property | 1 (`@State` is a macro with lazy storage) |
| Passed through the view's `init`, as the views factories do, also with an `@autoclosure` | 5; SwiftUI keeps the first |

`@StateObject` with the `@autoclosure` creates one. A model whose init has to do real work is created in `.task` instead.

**Why:** Skip Fuse, which would build the Android app from this code, has no Combine. The change also pays off on iOS
alone: a view re-renders only when a property it reads changes, and the subscription's lifetime is the view's.
`@Observable` needs iOS 17, the app's minimum.

**Rejected alternatives:**
- *OpenCombine:* keeps the code as it is, but adds a third-party copy of a framework Apple has moved on from, and every
  stream on Android would depend on it. It stays the stopgap if the migration turns out too expensive.
- *SkipModel's `ObservableObject` and `@Published`:* publishers are limited to `Failure == Never`, and whether they work
  under Skip Fuse is unverified. View models would stay on the older model on both platforms.
- *`some AsyncSequence<Element, Never>` instead of `AsyncStream`:* hides the concrete type, but the typed failure needs
  iOS 18.
- *GRDB's `ValueObservation.values(in:)`:* it notifies on its own schedule, so a repository method could return before
  readers get its write. `ObservedQuery.reload()` guarantees the value is published first.
- *Combine's `publisher.values`:* still a Combine type in the API. With a `PassthroughSubject` it also loses values sent
  while the reader is busy (measured; a `CurrentValueSubject` keeps the newest).
- *Migrating one of the two Tags view models:* both read the same stream, so the other would have needed a bridge.

## Update (2026-12-22, KEEP-133): the domain and storage layers

CoreDomain, StorageApi, SQLiteStore and AutomergeStore no longer import Combine. Every repository and storage
stream is a function returning `AsyncStream`: `accountsUpdates()`, `pageUpdates(_:)`, `syncStatusUpdates()`,
`documentAvailabilityUpdates()`, `externalChanges()`, `LocalStoreHydrationService.storeChanges()`.

- **Two broadcasters in CoreUtilities** replace the subjects. `ValueBroadcast` holds a current value: a new reader
  gets it first, then each change, keeping only the newest unread value (`.bufferingNewest(1)`). `EventBroadcast`
  has no current value and keeps every event (`.unbounded`). A reader is registered and handed the current value
  under one lock, so no change falls between the two.
- **Snapshots vs. events.** Entity lists, sync status, page and summary are snapshots: a slow reader only needs the
  newest. External changes and store changes are events: each names different entities, so none may be dropped.
  Document availability is a snapshot read as a sequence of transitions (`.opening` → `.available` drives the
  open flow), so it is unbounded too and only sends a value that differs from the current one.
- **Delivery is no longer synchronous.** A Combine subject called its subscribers inside `send`. A stream buffers
  the value and the reader gets it on its next iteration. A repository method still returns only after its write
  is in every reader's buffer (`ObservedQuery.reload()`), which the tests check with the iterator.
- **Errors end the stream.** `pageUpdates` and `summaryUpdates` read GRDB's `ValueObservation.values(in:)`. A failed
  observation is logged and tracked (`docs/contracts/analytics-events.md`, Local store) and the stream finishes;
  the reader keeps what it showed. Cancellation ends it too and tracks nothing. A cancelled reader is removed
  from its broadcaster in `onTermination`.
- **The use-case bridge.** Feature use cases and some view models still expose publishers. They wrap the stream
  with `AnyPublisher.following { stream }` from CombineCompat (its only home, KEEP-195), each marked
  `TODO(KEEP-134/135/136)`; the bridge goes when those view models read the stream with `for await`.

**Rejected alternatives:**
- *Keeping Combine behind CombineCompat (OpenCombine on Android):* a spike on the `skip` branch built the storage
  packages with OpenCombine, so streams alone would work. SkipFuseUI has no `ObservableObject` support though, so
  the view models have to move to `@Observable` anyway, and their streams with them.
- *GRDB's `ValueObservation` for every repository:* it notifies on its own schedule, so a write could return
  before readers see it. Only page and summary, whose queries are built per reader, use it.
- *One generic `Broadcast` with a buffering parameter only:* the value and event cases differ in more than
  buffering (a current value, `sendIfChanged`), and two names say at the call site which one a stream is.
- *`AsyncChannel` (swift-async-algorithms):* a new dependency, and it has back-pressure instead of buffering, so a
  slow reader would block the writer.

## Update (2026-12-23, KEEP-135): Favorites, Budgets, Overview, Accounts, Currencies

The view models of these five modules are `@Observable` with `init(deps:)`. `ObserveAccountsUseCase`,
`ObserveFavoritesUseCase`, `ObserveCurrenciesUseCase` and `ObserveBudgetPlanUseCase` return `AsyncStream`, and
Currencies' two stores send through `ValueBroadcast` and `EventBroadcast`.

- **One `observe()` per view model.** The view calls it from `.task`. Several streams are child tasks
  (`async let`) of that one method, so they all end together when the view goes away. A screen under a pushed
  screen follows nothing while it is covered, and each stream starts with its current value when it returns. A
  screen under a sheet keeps following (see the "A screen under a sheet" bullet below).
- **A form's one-time load has its own stored task.** `.task` runs again after a pushed picker closes. A load
  repeated there would overwrite what the user entered, and one cancelled by the push would lose it.
- **The view and the router share one view model.** The form factories return the view and its context. AppUI builds
  pair in a host view's `@State` (`AccountFormHost`, `FavoriteFormHost`): the host keeps the first pair, and the
  factory and the view model's `init` can run again, so they only store and bind. Built inside `body`, the screen
  keeps its first view model while the router gets a new one, and a picker's choice is lost.
- **A screen under a sheet has to follow its data.** `.task` doesn't run again when a sheet closes. Overview used to
  be refreshed because every `MainTabView` redraw built a new view model that loaded in its `init`. It now follows
  the transactions, categories, currencies, accounts, the default currency and the calendar. It also keeps its
  period and selection when a sheet opens, which the replaced view model lost.
- **Reload triggers** use two helpers in CoreUtilities: `AsyncStream.forEachChange` (skips the first value and equal
  repeats) and `Debouncer`. The Budget month and Overview share them. Without the equality check a load, which reads
  the categories and so sends them again, would start the next one.

**Rejected alternatives:**
- *swift-async-algorithms (`combineLatest`, `debounce`):* a new dependency for two small helpers.
- *Overview reloading from a "sheet closed" signal:* ties the feature to AppUI's sheets, and misses synced changes.

## Update (2026-12-23, KEEP-134): Transactions, VoiceInput and Recurring

The three features with the most view models moved, and with them the use cases of transactions, drafts and recurring
rules, `runCompletions()` and the app lifecycle triggers. Other features read some of these streams; until they move,
the Settings rule count wraps them with `AnyPublisher.following`.

- **Several streams are several loops.** A view model that needs rules, accounts and categories runs one `for await` per
  stream with `async let` and keeps the latest value of each. A result that needs all of them is built once all have
  arrived (`RecurringRulesViewModel`).
- **Use cases that belong to a later task stay publishers.** Categories is read with `updates()` from CombineCompat,
  marked `TODO(KEEP-136)`; so is the date format change.
- **Display state is computed.** `PlainFormState` and `SplitViewState` were stored, and rebuilt by hand after every
  change; the sheet forwarded its children's `objectWillChange`. Now each is a computed property over the form's fields
  and the shared `TransactionFormDetails`, and observation tracks the reads through the nested objects.
- **`.task` is cancelled by a pushed screen.** The Add Transaction sheet, the rule form and the Recurring list are covered
  by pickers or a form pushed on the same stack. Their loops stop and start again. Loads that finished don't repeat, a
  cancelled one does, and `RecurringRulesFeedback` keeps a message until the list has taken it.

**Rejected alternatives:**
- *`combineLatest` from swift-async-algorithms:* a new dependency that Android would have to build too, for one screen.
- *Moving the categories use case here:* most of its readers are view models of KEEP-136, and each would have needed a
  bridge back to a publisher.
- *Keeping the stored display state and updating it from `withObservationTracking`:* the callback fires once, before the
  change, and has to be registered again each time.
- *Subscribing in the view model's `init`, as before:* `@State` creates the model again on every rebuild of its parent.

## Update (2026-12-25, KEEP-136): the rest of the app, and no Combine

Settings, SharedAccess, Categories, Export, About, IconPicker, IntroGuide, WalletPayments, DevTools, Help, AppLock,
Monetization, CoreUI, AppUI and Integration moved. The CombineCompat package is deleted, so the `AnyPublisher.following`
and `updates()` bridges of the updates above are gone, and so is `TODO(KEEP-136)`.

- **Banned everywhere in `ios/Packages`, tests included, with no allow-list:** `Combine`, `CombineCompat` and
  `OpenCombine*` imports, `ObservableObject` and `@Published`, and the Combine API that SwiftUI and Foundation offer
  without an import: `onReceive` and `publisher(for:)`. `check_module_graph.py` reads every source and test file
  (`fastlane lint`); SwiftLint rules flag the same while a source file is edited.
- **State is an observed property, events are streams.** What a view still has to show when it gets there is state:
  the view reads it with `.onChange(of:initial:)`, and it stays until it is consumed (the tapped notification, the
  up-to-date toast, an open error). A one-time event goes through `EventBroadcast` and is read in `.task`, only where the
  reader can't be covered or gone when it is sent: `MainTabView`, the root, reads the requests to open Settings.
- **The app lock keeps synchronous delivery.** `AppLockController` calls `onStateChange` from `state`'s `didSet`, and
  `AppLockWindowPresenter` sets it, so the privacy cover is up before the app switcher takes its snapshot.
  The intro guide needs no handler: its pending steps are computed from the observed consent, so the last step
  leaves with the answer.
- **`@Injected` left the feature view models and their screens.** `SettingsViewModel` takes `init(deps:)`, and the
  donation views read `\.donationService` from the environment. AppUI's router modifiers keep `@Injected(\.appUIDeps)`:
  they aren't view models, and the key is their module's own.
- **AppUI's `*Holder` objects** are `@Observable` classes held in `@State`, and still build their view model lazily.

**Rejected alternatives:**
- *Keeping Combine in iOS-only files (AppLock, WalletPayments, the reachability monitor):* it needs an allow-list to
  maintain, and each entry is a place where the next publisher starts.
- *Events for pending values:* a stream without a current value drops what is sent while nobody reads, for example
  before the tab view exists at a cold launch.
- *`AsyncStream` for the lock state:* delivery takes a turn, so the cover could appear after the snapshot.
- *`withObservationTracking` for the lock state:* the callback fires once, before the value is set, and has to be
  registered again each time.
