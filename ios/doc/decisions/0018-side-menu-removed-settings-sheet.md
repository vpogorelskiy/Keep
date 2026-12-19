# 0018. Side menu removed; Settings sheet hosts management destinations (2026-11-02, Calm Native B1)

Status: Accepted

**Decision:** The slide-out side menu (`SideMenu`, `SideMenuOverlay`, `NavigationMenuHandler`, hamburger) is gone. A gear button in `TabNavigationScreen` opens Settings as a root-owned sheet (`SheetDestination.settings` → `SettingsSheet`). Categories, Currencies, Tags and About are `SettingsActions` cases pushed inside that sheet by `SettingsRouterModifier`.

**Why:** One way to navigate: tabs for daily work, the Settings sheet for things set up once (backlog task KEEP-002, B01 Navigation shell). Routing the rows as `SettingsActions` keeps the Settings package free of sibling feature dependencies.

**Consequences:** Former side-menu screens are reached only through the Settings sheet, never as their own sheets. Pushed screens must not wrap themselves in a `NavigationStack` (e.g. `TagsPickerSheet` manage mode, `AboutScreen`). The "Icons" browse-only picker entry was dropped. UI tests use `openSettings()` / `openSettingsDestination(_:)`.

**Rejected:** Keeping the drawer next to the gear (two navigation models); separate sheets per destination opened from Settings (sheet-on-sheet).
