# 0006. Theme: `@AppStorage("appColorScheme")` (not a published ViewModel)

Status: Accepted

**Decision:** UI color scheme preference stored as a `String` in `UserDefaults` via `@AppStorage`, read in `MainTabView` and applied with `.preferredColorScheme(appColorScheme)`.

**Why:** Simplest approach — no extra ViewModel, no DI plumbing. AppStorage survives app restarts automatically.

**Consequence:** Any view that needs to respond to theme changes should read from `@AppStorage("appColorScheme")` or let SwiftUI's environment propagate the scheme.
