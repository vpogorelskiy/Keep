---
paths:
  - "ios/Packages/**/Presentation/**/*.swift"
  - "ios/Packages/**/*Screen.swift"
  - "shared/**/Presentation/**/*.swift"
  - "shared/**/*Screen.swift"
  - "shared/Core/Analytics/**/*.swift"
  - "shared/Services/ActionAnalytics/**/*.swift"
  - "android/Sources/Keep/**/*.swift"
  - "ios/Packages/App/**/*.swift"
  - "ios/Keep/**/*.swift"
---

# Analytics Reporting Rules

Analytics is implemented via the `shared/Core/Analytics` package. Nothing reaches Firebase until the user agrees
(`AnalyticsConsentController`, ADR 0050); a new analytics or diagnostics SDK goes behind the same switch
(`AnalyticsService.setCollectionEnabled`). A new SDK or a new kind of collected data also updates
`NSPrivacyCollectedDataTypes` in `ios/Keep/PrivacyInfo.xcprivacy` and the App Store privacy label
(the two must match; label answers: KEEP-114 notes), and the privacy policy (`docs/legal/privacy-policy.<language>.md`, every translation). The taxonomy contract (event names, parameter keys, enum raw values) lives in `AnalyticsEvent+Taxonomy.swift` — all new events must be added there as static factory methods.

## Screen views

Every new screen must apply `.trackScreen(.<case>)` to its root view body:

```swift
import Analytics

var body: some View {
    MyContent()
        .trackScreen(.myScreen)
}
```

Add the new screen to `AnalyticsScreen` enum in `AnalyticsEvent+Taxonomy.swift`. The modifier reads from `@Environment(\.analyticsService)` — no extra wiring is needed for screens presented within MainTabView's tree.

## View actions (router-handled)

ViewActions that go through `actionHandler.handle(...)` are tracked **automatically** via `ViewActionAnalyticsMapper` (`shared/Services/ActionAnalytics`, both apps). No per-screen code needed.

When adding a new `ViewAction` case, add a corresponding entry to `ViewActionAnalyticsMapper.event(for:)` in `shared/Services/ActionAnalytics/Sources/ActionAnalytics/ViewActionAnalyticsMapper.swift`. Return `nil` for cases that should not be tracked.

## Row tapped (bypass sites only)

When a row action calls the ViewModel directly instead of going through `actionHandler.handle(...)`, emit:

```swift
analytics.track(.rowTapped(entityType: .<type>))
// then call the VM
viewModel.setDefault(id: item.id)
```

Do **not** double-emit for rows that already fire a ViewAction.

## Alert buttons

Track alert buttons that have explicit (non-empty) action handlers. Emit before the existing code:

```swift
Button(Strings.Common.delete, role: .destructive) {
    analytics.track(.alertActionTapped(alertId: "delete_account", action: .delete))
    Task { await viewModel.deleteAccount(id: id) }
}
```

- `alertId`: kebab-case string identifying the alert, e.g. `"delete_account"`, `"erase_data"`, `"account_save_error"`
- `action`: `.delete` for destructive confirm, `.confirm` for non-destructive ok/confirm, `.cancel` for explicit cancel handlers with state cleanup
- **Skip** buttons with empty bodies `{}` — nothing meaningful to track

## Sheet dismissed

When a sheet has an `onDismiss:` closure, track the dismissal inside it:

```swift
.sheet(isPresented: $showingSomething, onDismiss: {
    analytics.track(.sheetDismissed(screen: .myScreen))
}) {
    MySheetContent()
}
```

## Close / cancel toolbar buttons

Toolbar cancel or close buttons that call `dismiss()` should emit before dismissing:

```swift
Button(Strings.Common.cancel) {
    analytics.track(.closeTapped(screen: .myScreen))
    dismiss()
}
```

## Accessing analytics in Views

Use `@Environment(\.analyticsService)` — installed at the tree root (`AppRootView`, on Android `KeepRootView`):

```swift
@Environment(\.analyticsService) private var analytics: any AnalyticsService
```

**Never** use `@Injected(\.analyticsService)` or `Container.shared.analyticsService()` in view structs.

## Accessing analytics in ViewModels and Services

Use constructor injection + deps protocol pattern for importing AnalyticsService into ViewModels and other classes.

## CRUD events

`entity_created/updated/deleted` are emitted at the repository layer (SQLiteStore) — no view-level CRUD tracking needed, **except** for `entity_created(transaction, entryMethod:)` which is emitted in ViewModels because `entry_method` is only known at the call site:

- `PlainFormViewModel` and `SplitFormViewModel` (Add Transaction): `.manual`, `.copy`, or `.voice` when prefilled from voice (a split uses the same method as its form)
- Favorites use-flow: `.favorite`

Recurring rules are the other exception: their `entity_*` events come from the rule use cases
(`RecurringRuleUseCasesImpl`, `SaveTransactionWithRepeatUseCaseImpl`), which also send
`recurring_rule_scope_changed`; the repository doesn't track them.

## Error events

Use `analytics.trackError(layer:error:entityType:operation:)` at existing `catch` / `Logger.error` sites with known context. Only the error's domain and code are sent (`ReportableError`), so put nothing from the user's data in either. Do **not** decorate `Logger.error` globally.

## Adding new taxonomy entries

Add to `shared/Core/Analytics/Sources/Analytics/AnalyticsEvent+Taxonomy.swift`:

```swift
public static func myNewEvent(someParam: SomeEnum) -> AnalyticsEvent {
    AnalyticsEvent(name: "my_new_event", parameters: ["param_key": someParam.rawValue])
}
```

Add the corresponding test assertion to `AnalyticsEventTaxonomyTests.swift` to protect the Android contract.
