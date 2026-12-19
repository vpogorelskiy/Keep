# 0003. Cross-Feature Dependencies: Deps Protocol Pattern (not direct imports)

Status: Accepted

**Decision:** When a feature module's factory implementation needs types from another feature, define a `<TypeName>Deps` protocol in the consumer's own file, directly above the consuming type (corrected 2026-11-05: the code always did this; the earlier "Api target" wording was wrong). The composition root (AppUI) supplies a concrete conformance.

**Why:** Feature modules cannot import sibling main targets (circular dependency risk). The deps protocol breaks the cycle: the feature depends only on its own protocol, AppUI provides the concrete type.

**Rejected alternative:** Having feature modules import other features' main targets directly — causes circular SPM dependencies and violates the inward dependency rule.

**Reference:** `TransactionsViewsFactoryImplDeps` (needs Accounts, Categories, Currencies use cases), `FavoritesViewsFactoryImplDeps` (needs `FrequentTransactionsStore` + Accounts/Categories/Transactions use cases).

**Update (2026-11-05):** the convention covers every type that uses two or more services: Deps protocol above the type, `typealias Deps = <TypeName>Deps` as the type's first line, `deps` as the first init parameter. See `.claude/rules/ios/swift-style.md`.
