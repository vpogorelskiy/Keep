---
paths:
  - "ios/Packages/App/AppUI/**/*.swift"
  - "shared/Packages/Features/*Api/**/*.swift"
  - "ios/Packages/Features/**/*ViewsFactory*.swift"
  - "ios/Packages/Features/**/*Screen.swift"
  - "shared/Packages/Features/**/*ViewsFactory*.swift"
  - "shared/Packages/Features/**/*Screen.swift"
---

# Navigation & Routing Pattern

Package map of AppUI (file map, tabs, Settings sheet):
`ios/Packages/App/AppUI/README.md`. Read it before adding a destination or router. Registrations: `ios/Packages/App/Integration/README.md`.

All navigation in AppUI uses a **four-layer composition**: destination enums, router ViewModifiers (push navigation), tab-level action handlers, and root-owned sheets. Never use a monolithic navigation coordinator or couple views directly to `NavigationPath`.

**Push vs sheet rule of thumb:**
- **Push** (router modifiers, Layer 2) for drill-down navigation inside a tab's stack (lists → detail, pickers inside forms).
- **Sheet** (root-owned, Layer 4) for modal form/creation flows that must overlay the tab bar, get a `NavigationPath` of their own, and be reachable from any hierarchy level (tab bar button, any tab, another sheet): transaction form, favorite form, voice input, account add/edit.

## Layer 1 — Destination enums (in `AppUI/Presentation/Routing/AppDestinations.swift`)

Each navigable screen gets an `enum` conforming to `ViewAction` (which is `Hashable + Identifiable`, so destinations work both as `NavigationPath` payloads and as `.sheet(item:)` items). A type passed to `.navigationDestination(for:)` that isn't a `ViewAction` is **(checked)** by `ios/scripts/check_swift_style.py`. Destinations carry all data needed to build the destination view.

```swift
// Pushed within a tab's NavigationPath (resolved by a router modifier):
enum TransactionsDestination: ViewAction {
    case list(categoryIds: Set<String>, title: String, selectedPeriod: SelectedPeriod)
    var id: String { ... }
}

// Presented as a root-owned sheet (resolved by MainTabView via SheetPresenter):
enum TransactionFormDestination: ViewAction {
    case add(prefill: AddTransactionPrefill?)
    case edit(id: String)
    ...
}
```

- Shared domain value objects (e.g. `AddTransactionPrefill`) live in **CoreDomain**, not in a feature's Api target.
- Never put UI types or closures in destination cases.
- Sheet destinations expose `var analyticsScreen: AnalyticsScreen` so dismissal analytics report the actual variant (add vs edit vs split).

## Layer 2 — Router ViewModifiers (in `AppUI/Presentation/Routing/`)

Each feature module gets a `ViewModifier` that registers `.navigationDestination(for: ModuleDestination.self)` for its own destination type (push navigation only).

```swift
struct TransactionsRouterModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .navigationDestination(for: TransactionsDestination.self) { destination in
                switch destination {
                case let .list(categoryIds, title, period):
                    transactionsListDestinationView(categoryIds: categoryIds, title: title, selectedPeriod: period)
                }
            }
    }

    @Binding private var path: NavigationPath

    @Environment(\.presentTransactionForm) private var presentTransactionForm: SheetPresenter<TransactionFormDestination>
    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
}

extension View {
    func transactionsRouter(path: Binding<NavigationPath>) -> some View {
        modifier(TransactionsRouterModifier(path: path))
    }
}
```

Rules for router modifiers:
- Own all `.navigationDestination` registrations for their module's destination type.
- Build views with the factories in `AppUIDeps` (`@Injected(\.appUIDeps)`); never construct ViewModels directly.
- Attach the router's own `.actionHandler` to every view it pushes whose actions it handles.
  `.actionHandler` values don't chain (the nearest one wins), and a pushed view takes the
  environment of the place where `.navigationDestination` sits in the modifier chain, where another
  router's handler may be nearest and silently drop the action (precedent: the transactions list
  pushed from Overview, `TransactionsRouterModifier`).
- Actions that open a root-owned sheet (e.g. a nested transactions list's "add transaction") call the environment presenter (`presentTransactionForm(.add(prefill: nil))`) — never `path.append` a sheet destination.
- When a form needs sub-navigation (e.g. a category picker inside a transaction form), attach an inline `.actionHandler` to the built view and route to other modules' destination types (e.g. `path.append(CategoriesDestination.add)`). The appropriate router modifier, already composed on the enclosing stack, handles it automatically.
- When building cross-module selection views (e.g. account picker, category picker), provide an `.actionHandler` that: (a) calls a callback for the selection case, and (b) pushes further `*Destination` values for add/edit cases — enabling full sub-navigation. Reuse `FormPickerScreens` (in `Routing/`) for the shared account/category pickers used by form sheets.

## Layer 3 — Tab-level action handlers (in `MainTabView`)

Each tab root view maps the feature's `ViewAction` events to pushes or sheet presentations:

```swift
TabNavigationScreen { path in
    deps.transactionsViewsFactory.buildTransactionsListView()
        .actionHandler { someAction in
            guard let action = someAction as? TransactionsNavigationActions else { return }
            switch action {
            case .addTransaction(let date):
                presentedTransactionForm = .add(prefill: date.map { AddTransactionPrefill(date: $0) })
            case .editTransaction(let id):
                presentedTransactionForm = .edit(id: id)
            }
        }
        .transactionsRouter(path: path)
        .categoriesRouter(path: path)
        .accountsRouter(path: path)
}
```

Rules for tab-level handlers:
- Compose **all** relevant router modifiers on the tab root, even for modules the root view itself doesn't navigate to directly (e.g. `.categoriesRouter` on the Transactions tab so pushed forms' category picker can add categories).
- Async operations (e.g. loading a favorite before building a prefill) stay here using `Task { ... await MainActor.run { ... } }`.

## Layer 4 — Root-owned sheets (`SheetPresenter` + `*FormSheet`)

Screens that overlay the tab bar are **sheets owned by `MainTabView`** (`@State` + `.sheet(item:)`), opened from anywhere below the app root through a generic environment presenter:

```swift
// SheetPresenter.swift — one generic presenter + one generic EnvironmentKey per destination type:
struct SheetPresenter<Destination: ViewAction> {
    func callAsFunction(_ destination: Destination) { present(destination) }
}
extension EnvironmentValues {
    var presentTransactionForm: SheetPresenter<TransactionFormDestination> { ... }
}

// Call site (any view below MainTabView — tab content, router modifier, another sheet):
@Environment(\.presentTransactionForm) private var presentTransactionForm: SheetPresenter<TransactionFormDestination>
...
presentTransactionForm(.add(prefill: nil))
```

Why root ownership (instead of per-tab router modifiers):
- Entry points exist outside any tab's `NavigationStack`: the tab bar plus button (`AddTabHitArea`) and the gear button on every tab root. No modifier attached to tab content can serve those.
- One `@State` per destination = one presentation point, one place for dismissal analytics, no duplicated sheet state per tab.
- Sheet content inherits the environment from `MainTabView`, so presenters are reachable from every pushed destination and every presented sheet.

Rules for sheet screens:
- `MainTabView` presents one `AppSheet` (wrapping `BaseNavigationScreen`) per `SheetDestination`, so each form's pickers push onto a `NavigationPath` of their own (not the surrounding tab's).
- Each form destination composes its view the same way a tab root does — factory-built root view → `.navigationTitle(...)` → a set of router modifiers → wrapped in `BaseNavigationScreen`. The form's own `*Actions` destinations are resolved by a **context-parameterized form router modifier** (precedent: `SettingsRouterModifier`), not inline `navigationDestination` closures, e.g. `.transactionFormRouter(path:context:)`, `.favoriteFormRouter(path:context:)`, `.accountFormRouter(path:context:)`.
- Compose the cross-feature router modifiers needed by the form's pickers at the same site (e.g. the transaction/favorite form attaches `.categoriesRouter` + `.accountsRouter` for its pickers).
- Dismissal analytics are tracked via `.onDisappear` in `MainTabView`'s `.sheet` content closure using `destination.analyticsScreen` — so edit/copy/split variants report their own screen.
- **Never layer a sheet on top of an open sheet.** If a flow inside a sheet needs another screen, swap/push it onto the open sheet's own stack (see exceptions below).
- The default `SheetPresenterKey.defaultValue` hits `assertionFailure` in DEBUG: a destination dropped there means a presenter wasn't installed at the root.

**Account form:** the Accounts list is reached from Settings › Manage › Accounts and from Home's Balance card (KEEP-094). Inside the Settings sheet, add/edit account is **pushed** on that sheet's stack, as it is from an account picker inside the transaction/favorite form sheets: `path.append(AccountsActions.addAccount/.editAccount)`, built by `AccountsRouterModifier` via `.accountFormRouter(path:context:)`; never present it as a second sheet there. From the list pushed on Home's tab stack, `AccountsRouterModifier.handle` presents the account form as the root-owned sheet (`\.sheetPresenter`).

**Voice input:** a short sheet (`SheetDestination.voice`) that a result replaces with the Add Transaction sheet through `\.sheetPresenter`, as a separate transition (ADR 0032). It has Cancel at the bottom and no top-left close button.

**Shared access exception:** the Share Space sheet and the Leave Shared Space confirmation are short sheets on top of the Settings sheet, opened from Settings › Shared access, like Delete Category (decision 0038). The incoming-file sheet is not an exception: it is `SheetDestination.incomingFile`, which replaces Settings and waits while a form is open.

**Form input sheets exception:** a form's small input sheets are presented by the form itself, on top of
its sheet: the transaction form's date picker, tags picker, split amount keypad, favorites and **Repeat**
sheet (`AddTransactionSheet`), the New / Edit Recurring form's amount sheet and tags picker
(`RecurringRuleFormView`), and the budget plan editor's amount keypad (`BudgetAmountSheet`). Each edits a value of the form underneath and closes back to it. Screens with navigation of their own still push.

**Category deletion exception:** the Delete Category confirmation (`CategoryDeletionSheet`) is a sheet on top of the Settings sheet, opened by swipe on the Categories list and from the Edit form. It is a short decision about the screen underneath, which stays visible behind it at the medium detent (decision 0027). It owns its `NavigationStack` for its one picker. Don't use this as a precedent for forms or other flows: those push onto the open sheet's stack.

**Tag deletion exception:** deleting a tag that transactions use asks first in a short `ConfirmationSheet`
on top of the Settings sheet, opened by swipe or context menu on Settings › Tags (KEEP-090), for the
same reason as Delete Category. It has no navigation of its own; the deletion runs once it has closed.

**Settings sheet:** the gear button in `TabNavigationScreen` calls `\.settingsNavigationHandler` (`SettingsNavigationHandler`, CoreUI); `MainTabView` owns and injects the handler and, on `openSettingsRequests`, presents `SheetDestination.settings` (rendered by `SettingsSheet`). Everything the old side menu reached — Categories, Currencies, Tags, About — is a `SettingsActions` case resolved by **push** in `SettingsRouterModifier`, on the sheet's own stack, and so is Manage › Recurring (its New / Edit Recurring form is pushed too, `RecurringRulesRouterModifier`); `.categoriesRouter`/`.currenciesRouter` on the sheet root resolve their inner pushes. Don't open a former side-menu screen as a separate sheet; it lives inside the Settings sheet. The donation sheet (Support Keep, `Monetization`, `.donationSheet`) is an exception to "no sheet on a sheet" (the others are form input sheets, Share Space / Leave Shared Space, category deletion and tag deletion, above): Settings › About and the About screen present it over the Settings sheet as a sheet of its own (large detent); the Overview support card presents it from the tab (ADR 0045).

Adding a new sheet-based screen:
1. Add the destination enum to `AppDestinations.swift` (`ViewAction` conformance + `analyticsScreen`) and a case to `SheetDestination`.
2. In `AppSheet`, add a `BaseNavigationScreen` case resolving the destination to a factory-built root view + `.navigationTitle` + form router modifier(s); add a context-parameterized `*FormRouterModifier` in `Routing/` if the form has its own `*Actions` destinations.
3. In `MainTabView`: the single `@State presentedSheet` + `.sheet(item:)` already covers new destinations (dismissal analytics via `.onDisappear`).
4. Use the `\.sheetPresenter` environment presenter at call sites.

## Toolbar conventions (Calm Native, B1 onwards)

- **Top-left:** the gear (a plain toolbar `Button` via `TabNavigationScreen`; the toolbar supplies the glass) on tab roots; back on pushed screens; close (✕) on sheet roots.
- **Top-right:** screen actions as glass buttons; group related actions in one glass capsule.
- **Confirm:** a ✓ button in the accent color in sheets and modes.
- There is no side menu or hamburger; don't add drawer-style navigation.

## Feature module views factory pattern

Every feature module with views must have a `*ViewsFactory` protocol (in its Api target) and an implementation (in its main target). Views factories **must not** be aware of navigation; they only build and return views.

For screens that accept selection callbacks (e.g. a form that lets the user pick a category), use the `*FormViewResult` pattern:

```swift
// In FeatureApi:
public protocol FormContext: AnyObject {
    func setCategory(categoryId: String?)
}
public struct FormViewResult {
    public let view: AnyView
    public let context: FormContext
}

// In router modifier / form sheet — compose the root view + title + form router modifier:
let result = factory.buildAddView()
return result.view
    .navigationTitle(...)
    .formRouter(path: path, context: result.context)

// The context-parameterized modifier resolves the form's own *Actions destinations:
struct FormRouterModifier: ViewModifier {
    init(path: Binding<NavigationPath>, context: FormContext) { ... }
    func body(content: Content) -> some View {
        content
            .navigationActionHandler($path)
            .navigationDestination(for: FormActions.self) { action in
                switch action {
                case .selectCategory:
                    pickerScreens.categorySelectionScreen(...) { id in
                        context.setCategory(categoryId: id)
                        path.removeLast()
                    }
                }
            }
    }
}
```

## Service module views factory pattern

Service modules (e.g. VoiceInput) that have views follow the same factory pattern:
- Add a `*Api` target (deps: `CoreUI`, `CoreDomain`) containing the `*Actions` enum and `*ViewsFactory` protocol.
- The `*Actions` enum conforms to `ViewAction` and carries only CoreDomain types.
- The main service target contains the view, view model, factory impl, and a `*ViewsFactoryImplDeps` protocol.
- The factory impl wraps a private container view (`@State`) so `NavigationPath` is never passed into the module.
- AppUI attaches an `.actionHandler` to the factory-built view to translate `*Actions` into navigation — pushes for stack screens, environment presenters for sheets.

```swift
// AppSheet handling service actions from the voice sheet:
deps.voiceInputViewsFactory.buildVoiceCaptureView()
    .actionHandler { someAction in
        guard let action = someAction as? VoiceInputActions else { return }
        switch action {
        case .close:
            dismiss()
        case .openTransaction(let prefill):
            presentSheet(.transaction(destination: .add(prefill: prefill)))
        }
    }
```

## What NOT to do

- Do not create a single `*NavigationAction` type that wraps all modules' cases.
- Do not pass `Binding<NavigationPath>` into views, view models, or factory methods.
- Do not handle another module's navigation destinations inside a router modifier (each modifier owns only its own `*Destination` type).
- Do not build views or ViewModels directly inside router modifiers; always go through the views factory in `AppUIDeps`.
- Do not present root-owned sheets via `path.append` or per-tab sheet state — they must go through the `MainTabView`-installed `SheetPresenter` environment values.
- Do not add per-screen presenter structs or bespoke `EnvironmentKey`s — use the single `\.sheetPresenter` (`SheetPresenter` over `SheetDestination`).

## Verification

After adding or changing navigation/routing code:

1. Build to catch cross-module breakage: `bundle exec fastlane build`
2. If adding a new tab-level router, verify that all related router modifiers are composed on that tab root in `MainTabView` (including cross-feature routers like `.categoriesRouter`).
3. If adding a sheet screen, verify the presenter is installed in `MainTabView` and the UI tests for the entry point pass (`bundle exec fastlane ui_test_suite suite:<SuiteName> test:<testA>[,<testB>]`).
