# 0004. Navigation: layered composition (not a monolithic coordinator)

Status: Accepted

**Decision:** Destination enums → router ViewModifiers → tab-level action handlers → root-owned sheets (four layers). See `.claude/rules/ios/navigation.md`.

**Rejected alternative:** A single `AppCoordinator` class managing all navigation state — creates a massive cross-feature dependency hub that is hard to test and extend.
