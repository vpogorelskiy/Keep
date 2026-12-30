# Views Factory Pattern — Guide for New Feature Modules

This document describes how to apply the **Views Factory** pattern when creating or refactoring a feature module that exposes SwiftUI views to AppUI (routers). Use it as a checklist for any new module that has views.

For rationale and architecture context, see [ARCHITECTURE.md → Feature anatomy](./ARCHITECTURE.md#feature-anatomy).

---

## When to Apply

Apply this pattern when:

- The feature has **views/screens** that are used from **AppUI** (e.g. tab routers, navigation destinations).
- You want **routers to stay thin**: they build views via a factory and own only action handling and navigation.
- You want **AppUI to depend on a small API** (protocol + result types), not on feature-internal ViewModels or view types.

**Reference modules:** Accounts, Categories, Currencies, Favorites, Settings, Transactions.

---

## Overview

| Layer | Location | Contents |
|-------|----------|----------|
| **API** | `FeatureNameApi` target | Factory protocol, optional context/result types, prefill types. No concrete views. |
| **Implementation** | `FeatureName` target | `FeatureNameViewsFactoryImpl`, builds ViewModels + views, returns `AnyView` or result. |
| **DI** | Feature or Integration | Feature-owned-only factories: `Container+FeatureName.swift`. Cross-feature factories (when the impl needs use cases from other features): **Integration** `Container+FeatureName.swift`. |
| **Consumer** | AppUI (routers) | `deps.featureNameViewsFactory` from `AppUIDeps`; calls `build…()` and attaches `.actionHandler`, `.navigationDestination`, etc. |

Routers **never** construct ViewModels or views directly; they only use the factory and handle actions/navigation.

**Feature dependency rule:** A feature module may depend only on sibling **API** targets (e.g. `AccountsApi`), not on sibling main targets (e.g. `Accounts`). If the factory implementation needs use cases from other features, use the **deps protocol** pattern below and register the factory in Integration.

---

## Step-by-Step for a New Module

### 1. Ensure the feature has a separate Api package

If the module does **not** yet have a `FeatureNameApi` package:

- Create `shared/Packages/Features/FeatureNameApi/` (from the repo root; every Api package builds for Android, ADR 0087) as a **standalone SPM package** with its own `Package.swift`:
  ```swift
  products: [.library(name: "FeatureNameApi", targets: ["FeatureNameApi"])],
  dependencies: [/* only Core packages or other *Api packages */],
  targets: [.target(name: "FeatureNameApi", dependencies: [...])]
  ```
- In the **implementation** `FeatureName/Package.swift`: add `.package(path: "../../../../shared/Packages/Features/FeatureNameApi")` to dependencies (`"../FeatureNameApi"` once the feature itself is in `shared/`) and `.product(name: "FeatureNameApi", package: "FeatureNameApi")` to the main target.
- In **AppUI/Package.swift**: add `.package(path: "../../../../shared/Packages/Features/FeatureNameApi")` to package dependencies and `.product(name: "FeatureNameApi", package: "FeatureNameApi")` to the AppUI target.

The Api package must stay minimal: protocols and shared types only, no feature implementation. It may depend on other `*Api` packages if the factory protocol references their types, but never on feature implementation packages.

### 2. Add the factory protocol and related types (API)

Create in the **API** target, e.g.:

**`Sources/FeatureNameApi/Presentation/FeatureNameViewsFactory.swift`**

- **Optional context protocol** — when a screen needs callbacks from the router (e.g. “user selected currency”):
  ```swift
  public protocol FeatureFormContext: AnyObject {
      func setCurrencyCode(_ code: String)  // example
  }
  ```
- **Optional result type** — when the factory returns a view + context for that screen:
  ```swift
  public struct FeatureFormViewResult {
      public let view: AnyView
      public let context: FeatureFormContext
      public init(view: AnyView, context: FeatureFormContext) { ... }
  }
  ```
- **Factory protocol** — one method per screen the router can build:
  ```swift
  public protocol FeatureNameViewsFactory {
      func buildListView() -> AnyView
      func buildAddView() -> AnyView                    // or FeatureFormViewResult if context needed
      func buildEditView(id: String) -> AnyView        // or FeatureFormViewResult
  }
  ```

Use `AnyView` (and optional result structs) so the API does not depend on concrete view types. For “add with prefill” flows, add a small prefill struct in the API if needed.

### 3. Implement the factory (feature target)

Create in the **feature** target:

**`Sources/FeatureName/Presentation/FeatureNameViewsFactoryImpl.swift`**

- Conform to the API protocol.
- In each `build…` method:
  - Resolve use cases / dependencies from `Container.shared` (or create ViewModels with those dependencies).
  - Instantiate the ViewModel (use `MainActor.assumeIsolated { … }` if the ViewModel init is `@MainActor` and the factory is only ever called from the main actor, e.g. from routers).
  - Build the SwiftUI view and return `AnyView(view)` or `FeatureFormViewResult(view: AnyView(view), context: viewModel)`.
- Do **not** attach `.actionHandler`, `.navigationDestination`, or other modifiers; the router does that.

If the form ViewModel must be used as the context for selection callbacks, make the ViewModel conform to the context protocol (e.g. `extension AccountFormViewModel: AccountFormContext`).

### 4. Register the factory in the feature Container

In **`Sources/FeatureName/DI/Container+FeatureName.swift`**:

```swift
public var featureNameViewsFactory: Factory<FeatureNameViewsFactory> {
    self { FeatureNameViewsFactoryImpl() }
}
```

If the feature needs a use case or type from another module (e.g. Currencies) to build the ViewModel, the factory **implementation** can call `Container.shared.someOtherUseCase()` there; ensure the feature target depends on that other module. Do not reference another module’s Container extension from the **Container+FeatureName** extension (cross-module Container extensions are not visible at compile time).

### 5. Wire the consumer (AppUI)

- In **AppUI’s Package.swift**, add the **Api** package only (`FeatureNameApi`). In **Integration’s Package.swift**, add both packages.
- Add `featureNameViewsFactory` to **`AppUIDeps`** (AppUI) and to its conformance `ContainerAppUIDeps` (Integration, `Container+AppUIDeps.swift`).

- In the **router**:
  - Inject the shell’s deps: `@Injected(\.appUIDeps) private var deps: any AppUIDeps`.
  - Use the factory for every screen: e.g. `deps.featureNameViewsFactory.buildListView()`, then chain `.actionHandler { … }`, `.navigationDestination(...) { … }`.
  - For destinations that need a callback (e.g. currency selection), use the **context** from the factory result: e.g. `result.context.setCurrencyCode(currency.id)` inside the router’s navigation destination.
  - Keep all `@State` for navigation and all action handling in the router.

---

## Concurrency Note

If a ViewModel type is `@MainActor`-isolated and the factory is only ever invoked from the main actor (e.g. from SwiftUI view bodies in routers), create the ViewModel inside `MainActor.assumeIsolated { … }` in the factory implementation. Do **not** mark the factory **class** as `@MainActor` if its instance is created in a Factory closure that may run off the main actor.

---

## Checklist (new module with views)

- [ ] Feature has a **FeatureNameApi** target (add one if not).
- [ ] **FeatureNameApi**: `Presentation/FeatureNameViewsFactory.swift` with factory protocol; add context/result types if the router needs callbacks.
- [ ] **FeatureName**: `Presentation/FeatureNameViewsFactoryImpl.swift` implementing the protocol; build ViewModels and views, return `AnyView` or result; use `MainActor.assumeIsolated` for `@MainActor` ViewModels if needed.
- [ ] **FeatureName**: ViewModels that need to be used as context conform to the context protocol.
- [ ] **Container**: register `featureNameViewsFactory` in `Container+FeatureName` (same-feature only) or in **Integration** `Container+FeatureName` (if impl needs other features' use cases; use deps protocol).
- [ ] **AppUI**: depend on `FeatureNameApi` product; router uses the factory from `AppUIDeps` and only builds screens via the factory; all action and navigation logic stays in the router.

---

## Reference Implementations

| Module | API factory | Impl | Router usage |
|--------|-------------|------|---------------|
| Accounts | `AccountsApi/.../AccountsViewsFactory.swift` | `Accounts/.../AccountsViewsFactoryImpl.swift` | `AccountsRouter` |
| Categories | `CategoriesApi/.../CategoriesViewsFactory.swift` | `Categories/.../CategoriesViewsFactoryImpl.swift` | `CategoriesRouter` |
| About | `AboutApi/.../AboutViewsFactory.swift` | `About/.../AboutViewsFactoryImpl.swift` | `SettingsRouter`, `AboutRouter` |
| Currencies | `CurrenciesApi/.../CurrenciesViewsFactory.swift` | `Currencies/.../CurrenciesViewsFactoryImpl.swift` | `CurrenciesRouter`, `AccountsRouter`, `SettingsRouter` |
| Favorites | `FavoritesApi/.../FavoritesViewsFactory.swift` | `Favorites/.../FavoritesViewsFactoryImpl.swift` + `FavoritesViewsFactoryImplDeps` (above class) | `FavoritesRouter`; factory registered in **Integration** |
| Settings | `SettingsApi/.../SettingsViewsFactory.swift` | `Settings/.../SettingsViewsFactoryImpl.swift` + `SettingsViewsFactoryImplDeps` (above class) | `SettingsRouter`; factory registered in **Integration** |
| Transactions | `TransactionsApi/.../TransactionsViewsFactory.swift` | `Transactions/.../TransactionsViewsFactoryImpl.swift` + `TransactionsViewsFactoryImplDeps` (above class) | `TransactionsRouter`, `FavoritesRouter`; factory registered in **Integration** |

Use these as templates when adding the pattern to a new feature module.
