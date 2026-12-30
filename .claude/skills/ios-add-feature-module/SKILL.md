---
name: ios-add-feature-module
description: Scaffold a new iOS feature module (FeatureName + FeatureNameApi SPM packages) in Keep. Use when asked to add a new feature, create a new module, or build a new screen family. Covers Package.swift, Api package, Views Factory, DI, Deps protocols, localization, AppUI wiring, unit and UI tests.
---

# Add an iOS feature module

Reference implementation: `Currencies` + `CurrenciesApi` (no cross-feature deps). For a factory with
cross-feature deps, see `Transactions` (`TransactionsViewsFactoryImpl.swift`).

Read first: `ios/AGENTS.md` (dependency rules) and `.claude/rules/ios/swift-style.md` (type layout, Deps).

## Decide: does the feature have views used from AppUI?

- **Yes** → all steps (separate Api package required).
- **No** (domain/service only) → skip steps 3, 4 and 8.

## 1. Two packages

The Api package goes to `shared/Packages` and builds for Android; the implementation starts in `ios/Packages` and moves to
`shared/`, in a move-only commit, when its Android screen is ported (ADR 0087).

```
shared/Packages/Features/FeatureNameApi/      # protocols only: use cases, views factory, actions
└── Sources/FeatureNameApi/{Domain,Presentation}/
ios/Packages/Features/FeatureName/         # implementation
├── Sources/FeatureName/
│   ├── Domain/UseCases/
│   ├── Presentation/{Views,ViewModels,ViewStates}/
│   ├── DI/Container+FeatureName.swift
│   ├── Localization/Strings+FeatureName.swift
│   └── Resources/Localizable.xcstrings
└── Tests/FeatureNameTests/{Domain/UseCases,Presentation,Mocks}/
```

`FeatureNameApi/Package.swift` depends only on Core packages and other `*Api` packages:

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FeatureNameApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [.library(name: "FeatureNameApi", targets: ["FeatureNameApi"])],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
    ],
    targets: [.target(name: "FeatureNameApi", dependencies: ["CoreDomain", "CoreUI"])],
    swiftLanguageModes: [.v5]
)
```

For Android, `FeatureNameApi` also needs the `KEEP_ANDROID` block at the end of its manifest (copy it from another `*Api`
package), `Sources/FeatureNameApi/Skip/skip.yml`, and two lines in `android/Package.swift`: its path and its product in the
`SharedPackages` target. `fastlane lint` checks all of it.

`FeatureName/Package.swift` depends on `../../../../shared/Packages/Features/FeatureNameApi` (a separate package, not a
local target), Core packages (`../../../../shared/Packages/Core/…`), sibling `*Api` packages it needs, and Factory. Both packages have the same header
(tools 6.0, `swiftLanguageModes: [.v5]`) and set `defaultLocalization: "en"`; the implementation target
declares `resources: [.process("Resources")]`.

Factory's package is `Factory`, its product and module `FactoryKit` (`import FactoryKit`):

```swift
// dependencies:
.package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
// the target's dependencies:
.product(name: "FactoryKit", package: "Factory")
```

## 2. Domain

- Use case protocol `{Verb}{Entity}UseCase` in the Api package; `{Verb}{Entity}UseCaseImpl` in the
  implementation package. Repository protocols live in CoreDomain; implementations in SQLiteStore.
- Repositories and document storage come from the Factory keys in `StorageApi` (`self.accountRepository()`,
  `self.syncableStorage()`, …): add `StorageApi` to the manifest, never `SQLiteStore` or `AutomergeStore`.
  Integration registers the implementations, so the feature's unit tests register a mock for every key they
  resolve (an unregistered key stops the test).
- ViewModel: `@MainActor @Observable final class FeatureViewModel` with `init(deps:)`, owned by the view's `@State`;
  streams are read in `.task` (ADR 0074, reference: Tags).
- ViewState: `enum FeatureViewState: Equatable { case idle, loading, loaded(...), error(String) }`.

## 3. Api package contents (views features)

- `Presentation/FeatureNameViewsFactory.swift`: protocol returning the screens AppUI shows.
- `Presentation/FeatureNameActions.swift`: `enum FeatureNameNavigationActions: ViewAction`. Every `*Actions`
  enum of the feature lives here, never in the implementation package, so AppUI's routers switch on it
  without the main target. Payloads are CoreDomain, CoreUI or Api types.
- `Domain/`: use case protocols.

## 4. Views factory and Deps

```swift
/// Services the factory needs from other modules, supplied by Integration.
public protocol FeatureNameViewsFactoryImplDeps {
    var getAccountsUseCase: GetAccountsUseCase { get }
    var getCategoriesUseCase: GetCategoriesUseCase { get }
}

public final class FeatureNameViewsFactoryImpl: FeatureNameViewsFactory {
    public typealias Deps = FeatureNameViewsFactoryImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Private Variables

    private let deps: Deps
}
```

The Deps protocol sits in the consumer's file, above the class. Introduce one when the class uses two
or more services; `deps` is always the first init parameter. Without cross-feature deps, the factory
may use `@Injected` for its own module's Container keys only.

## 5. DI

`Container+FeatureName.swift` registers the module's own use cases and, if it has no cross-feature
deps, its views factory. A factory or use case that needs other features' types is registered in
`Packages/App/Integration/Sources/Integration/DI/Container+FeatureName.swift` with a comment saying why, plus a line in
`ContainerRegistrationsTests`.

## 6. Strings and icons

- Strings: the package's own `Strings+FeatureName.swift` + `Localizable.xcstrings` with all 21 locales.
  Follow the `ios-add-localization` skill.
- SF Symbol names: `Icons+FeatureName.swift` in `shared/Packages/Core/Assets/Sources/Assets/Icons/`.
- Analytics: add the screen to `AnalyticsScreen` and apply `.trackScreen(...)`
  (`.claude/rules/ios/analytics.md`).

## 7. Unit tests

Use case tests with mocks of the repository protocols; ViewModel tests with mocked use cases.
Mocks in `Tests/FeatureNameTests/Mocks/`. Reset `Container.shared` in `tearDown()` when tests register
overrides. Wait for async state with `waitUntil` from `TestSupport`, not a fixed `Task.sleep`
(`.claude/rules/ios/unit-tests.md`).

## 8. AppUI wiring (views features)

In `Packages/App/AppUI/Package.swift` add only `FeatureNameApi`; in `Packages/App/Integration/Package.swift` add both
packages. Add the views factory to `AppUIDeps` (AppUI) and to `ContainerAppUIDeps` (Integration). Text the router shows
(titles) comes from `Strings.Common` or `Strings.AppUI`: AppUI can't see `Strings.FeatureName`. Then add the destination
enum to `AppDestinations.swift`, a router modifier, and compose it on the right tab or sheet
(`.claude/rules/ios/navigation.md`).

## 9. UI tests

Follow the `ios-ui-tests` skill: new `KeepUITests/<FeatureName>UITests.swift`, identifiers in
`UITestIdentifiers`, registration in `UITests.xctestplan` and `CI.xctestplan`, and an entry in
`scripts/ui_test_map.json` mapping the suite to `FeatureName` and `FeatureNameApi` (ADR 0054).

## 10. Xcode project

Add **both** local packages to `Keep.xcodeproj` (File → Add Package Dependencies → local).
Add the main package to `Keep.xcworkspace` (a `FileRef`, `group:Packages/Features/FeatureName`; `group:../shared/Packages/…` for a shared one) and
its test target (`FeatureNameTests`, `container:Packages/Features/FeatureName`) to
`KeepTests/UnitTests.xctestplan` and `KeepTests/CI.xctestplan`; `test_all` fails while a
package with `Tests/` is missing from any of them.

## Verification (from `ios/`)

```bash
bundle exec fastlane build
bundle exec fastlane test_package package:FeatureName
bundle exec fastlane ui_test_suite suite:FeatureNameUITests
bundle exec fastlane lint
```
