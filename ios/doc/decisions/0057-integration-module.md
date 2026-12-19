# 0057. Integration is the composition root; the UI shell sees only contracts (2026-12-04)

Status: Accepted (KEEP-119). Extends ADR 0003 (Deps protocols) to the shell; ADR 0019 (launch order) is unchanged.

**Decision:**
- `Packages/App/Integration` is the only package that imports feature and storage implementations. It holds the
  registrations that need more than one module's types (one `Container+<Feature>.swift` per feature), the storage
  registrations, `AppLaunchTasks`, and the entry points of the App Intents.
- `Packages/App/AppUI` (tabs, routers, sheets) depends on `*Api` packages, Core and the platform services. What it
  needs from the features is one protocol, `AppUIDeps`, behind its only Container key, `appUIDeps`. Integration
  conforms to it and registers it in `autoRegister()`, next to the storage keys.
- `Integration → AppUI`, never the reverse: through Integration, AppUI would see every implementation again.
- A registration stays in the lowest module that can see every type it constructs, so features keep their own
  `Container+<Feature>.swift`.
- Monetization, AppLock and AppReview are platform services: features and the shell use them directly.
- `Packages/Support/` holds packages outside the layers, each with its own rule: `TestSupport` (depends on nothing,
  imported only by tests), `PreviewMocks` (`*Api` and Core; imported by the features and the shell) and `DevTools`
  (fixtures and developer screens; `*Api` and Core; imported only by Integration).
- `fastlane lint` checks the graph (`scripts/check_module_graph.py`): `Package.swift` edges, `import` lines, and no
  SwiftUI, UIKit or CoreUI import under a `Domain/` folder.

**Why:**
- The composition root and the shell were one module, so the shell could import every feature implementation and
  the database; only convention stopped it.
- With one protocol the compiler checks that every dependency is supplied, and one key can be missing instead of
  about twenty.
- The `Domain/` check is also the "will this compile on Android" check for the planned Skip port (KEEP-113).

**Consequences:**
- Text the shell shows can't come from a feature's `Strings.<Feature>`: it lives in `Strings.Common` when a feature
  uses it too, otherwise in `Strings.AppUI`.
- A new feature screen needs a property in `AppUIDeps` and its line in Integration's conformance.
- A unit test resolves every key Integration registers (`ContainerRegistrationsTests`).

**Rejected alternatives:**
- *Composition stays in AppUI:* nothing but convention keeps the routers away from the implementations.
- *One integration module per feature:* at this size it adds packages without adding a boundary.
- *A layer of its own next to `App/`:* it would hold one package.
- *One Container key per views factory, declared in AppUI:* features declare keys with the same names, so Integration,
  which imports both, would see ambiguous names; a missing registration would also show up only at run time.
