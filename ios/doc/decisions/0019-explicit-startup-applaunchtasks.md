# 0019. Startup work is called explicitly from `AppLaunchTasks` (2026-11-03)

Status: Accepted

**Decision:** Services used at launch do nothing on their own when they are created. Their startup work sits behind an explicit method (`PremiumEntitlementProviding.start()`, `SwiftDataHydrationService.start()`, `DocumentOpenCoordinating.start()`), and `AppLaunchTasks.run()` calls them in order: premium (awaited, so the first open already uses the right document), then hydration (it must subscribe before the document opens), then default currency, then document open, then the rate refresh. An init may still set up bindings that only mirror values (repository caches reloading on `ModelContext.didSave`, `AccountBalanceSyncService`).

**Why:** Hidden work in an init made the launch order depend on when Container first resolved a singleton; explicit calls show what runs at launch and in what order.

**Rejected alternative:** Resolving a service in `AppLaunchTasks` only so its init runs (the old `hydrationService` property that was stored but never called).
