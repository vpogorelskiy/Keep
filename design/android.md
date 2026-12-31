# Android: Material 3 look (KEEP-143)

The Android app runs the shared SwiftUI screens through SkipUI, which draws them with Jetpack Compose and
Material 3 (ADR `ios/doc/decisions/0080`). It is a Material app with Keep's tokens, not a copy of the iOS
chrome. The Penpot boards are the reference: the Android row on each journey page
(`penpot-conventions.md` → Android boards).

## Decisions

- **Same token values as iOS.** One `semantic/color` set serves both platforms; the Android app reads the
  same colorsets. Material roles that no semantic token fits come from the `platform/android` set (below).
- **No dynamic color** (Material You). The teal brand palette is used on every device, so the app
  matches Penpot and looks the same on both platforms.
- **Roboto** (the system font) instead of SF Pro. Amounts use tabular figures (`tnum`), like
  `.monospacedDigit()` on iOS.
- **Material Symbols** (Outlined, weight 400, 24 dp; Apache 2.0) instead of SF Symbols, under the SF names
  (ADR 0079, `android/scripts/material_symbols.py` on `skip`). The colorful catalogue icons are the same
  PNGs on both platforms.

## iOS patterns and their Android counterparts

| iOS | Android | Penpot |
|---|---|---|
| Tab bar with the middle **+** (tap: Add Transaction; hold: voice input) | M3 navigation bar, 64 dp, with five slots: Home, Transactions, **+**, Budget, Overview. **Icons only, no labels**, as on iOS; the selected tab shows the `accent-soft` indicator and its filled icon, and each item keeps its tab name as the TalkBack content description. The + is a 48 dp `accent` circle with an `on-accent` plus, never selected, so it reads as an action and not as a sixth destination; tap opens Add Transaction, long-press opens voice input, as on iOS. The "Hold + to speak" tip points at it. No floating action button | `Android / Navigation Bar` |
| Glass toolbar: gear left, centred inline title, glass buttons | M3 center-aligned top app bar: Settings on the left, a centred title (`titleLarge`), the screen's own flat icon buttons on the right (search, edit), no glass. A pushed screen has the back arrow in place of Settings; sheets centre their titles too. It fills with `surfaceContainer` (`bg.surface-raised`) once the content scrolls under it; on Settings and the screens it opens it stays `bg.grouped`, and on sheets `bg.sheet`, since their cards already have the raised colour | `Android / Top App Bar` |
| Swipe actions (confirm, favorite, copy, delete or skip) | The same swipes, drawn as flat colour blocks. A **long-press** on the row opens an M3 dropdown menu with the same actions, the path TalkBack and first-time users find. A delete without confirmation shows a snackbar with Undo | `Android / Dropdown Menu`, `Android / Snackbar` |
| Multi-detent sheet (`.medium`, `.large`) | M3 modal bottom sheet with **one height**: SkipUI can't grow a sheet from partially expanded to expanded. Forms, pickers and the date sheets open expanded, the split's keypad sheet at the height of its content. Drag handle on top, `radius.sheet` corners | `Android / Bottom Sheet` |
| Settings sheet from the gear | A pushed full-screen destination with a back arrow and no navigation bar; a settings tree is a screen on Android, not a sheet | "Settings - Free" › `Settings / Android / <Mode>` |
| Custom period popover (two date pickers) | M3 full-screen date range picker in the app tint, starting on the app's first weekday | "Transactions" › `Transactions / Android / <Mode> — Custom Period` |
| Alert, confirmation dialog | M3 dialog (`surfaceContainerHigh`, `radius.sheet`) | `Android / Dialog` |
| Toast | M3 snackbar above the navigation bar | `Android / Snackbar` |
| Search bar under the toolbar | M3 search bar: a filled field in `surfaceContainerHigh` (`bg.surface-raised`) with full rounding; `bg.icon-container` would vanish on `bg.grouped` in light mode | `Android / Search Bar` |

Smaller adaptations on the boards:

- Toolbar buttons inside sheets (Add Transaction's close button and date chip) lose the glass: a flat close
  icon, and the date chip as a tonal chip without a shadow.
- Pickers that open from a form (Favorite Picker, Tags) open expanded, though the board shows Favorite Picker
  partially expanded: a sheet has one height, and at half of it the keyboard would hide the search results. Add
  Transaction opens expanded, because the keypad needs the height.
- Voice input is the iOS sheet with one height. A single level bar in `accent` takes the waveform's place, and the
  permission text names only the microphone, because Android asks for nothing else.
- Search moves from the keyboard-anchored bar to the top: the search bar replaces the top app bar, with a
  back arrow and a clear button, and the navigation bar hides while searching.
- Platform wording: "Unlock" instead of "Unlock with Face ID" (the system biometric prompt names the method),
  "Save to New File" instead of "Save to New iCloud File" (the system file picker chooses the place).

## Boards

On each page, the Android row is under the `Android` header (`penpot-conventions.md` → Android boards).
Every board exists as `… / Android / Light` and `… / Android / Dark`.

| Page | Boards (states) |
|---|---|
| Transactions | `Transactions` (default; Search Results; Long-press Menu; Custom Period; Deleted, Undo) |
| Add Transaction | `Add Transaction` (expanded sheet); `Favorite Picker` (Partially Expanded) |
| Home | `Home` |
| Budgets | `Budget` |
| Overview | `Overview` |
| Settings - Free | `Settings` (pushed); `App Lock`; `App Lock` (App Switcher) |
| Space Recovery | `Space Recovery` (File Problem) |

The kit is on the "Design System" page, section "Android (Material 3)"; the glyphs on the "Material Symbols"
page.

## Colors → Material roles

Each role takes the token in the matching mode: `light.<token>` for the light scheme, `dark.<token>` for the
dark one. The Android app builds both `ColorScheme`s from these. SkipUI's built-in Material controls (date
pickers, text fields, menus) read the Material theme, not the colorsets. `android/scripts/material_theme.py`
generates both schemes into `KeepMaterialTheme.kt`; change its table together with this one (`fastlane lint` fails when
the file is out of date). Inside a sheet `surface` is `bg.sheet`: SkipUI paints navigation stacks with `surface`, which
would be the screen's color (`sheetEdgeBackground()` in CoreUI).

| Material role | Token | Used by |
|---|---|---|
| `primary` | `accent` | Buttons, switches, selected dates, links |
| `onPrimary` | `on-accent` | Content on `primary` |
| `primaryContainer`, `secondaryContainer` | `accent-soft` | Navigation bar indicator, selected chips, the selected date range |
| `onPrimaryContainer`, `onSecondaryContainer` | `accent` | Selected navigation icon and label, selected chip content |
| `background`, `surface` | `bg.grouped` | Screen, top app bar at rest |
| `surfaceContainerLowest` | `bg.surface` | Cards, list groups |
| `surfaceContainerLow` | `bg.sheet` | Bottom sheets |
| `surfaceContainer` | `bg.surface-raised` | Navigation bar, menus, top app bar while scrolled (raised, so a menu stands out from the cards under it in dark mode) |
| `surfaceContainerHigh` | `bg.surface-raised` | Dialogs, date picker, search bar, cards inside sheets |
| `surfaceContainerHighest` | `bg.icon-container` | Filled fields, icon circles |
| `onBackground`, `onSurface` | `text.primary` | Text and icons |
| `onSurfaceVariant` | `text.secondary` | Secondary text, unselected navigation icons and labels |
| `outline` | `text.tertiary` | Field outlines, placeholders |
| `outlineVariant` | `separator` | Dividers |
| `error` | `money.negative` | Errors, over-budget |
| `onError` | `bg.surface` | Content on `error` |
| `scrim` | `bg.dimming` | Behind sheets and dialogs |
| `inverseSurface`, `inverseOnSurface`, `inversePrimary` | `platform/android`: `android.inverse-surface`, `android.inverse-on-surface`, `android.inverse-primary` | Snackbar |

`platform/android` holds only these three, in each mode, as references to the other mode's tokens:
`light.android.inverse-surface` = `{dark.bg.surface-raised}`, `light.android.inverse-on-surface` =
`{dark.text.primary}`, `light.android.inverse-primary` = `{dark.accent}`, and the dark ones the other way
round (`{light.bg.surface}`, `{light.text.primary}`, `{light.accent}`). iOS doesn't generate them
(`generate_colorsets.py` reads only the shared sets).

Money, chart and control colors (`money.*`, `chart-pastel.*`, `control.*`) are used as on iOS. Glass tokens
(`glass.*`, `tabbar.material`, `tabbar.highlight`) and the glass shadows have no Android use: Material
shows elevation through the surface container colors above, not shadows.

## Typography → Material type scale

Roboto, with Material's line heights. Amount tokens keep their size (the code sets it); text-style tokens
take the Material role one step down from the iOS size, the way Material sizes text on Android.

| Token (iOS) | Android | Material role |
|---|---|---|
| `type.amount-hero` 40/600 | Roboto 40/600, tnum | (none; between `displaySmall` and `displayMedium`) |
| `type.amount-title` 28/600 | Roboto 28/600, tnum | `headlineMedium`, weight 600 |
| `type.amount-title2` 22/600 | Roboto 22/600, tnum | `titleLarge`, weight 600 |
| `type.amount-row` 17/600 | Roboto 16/600, tnum | `titleMedium`, weight 600 |
| `type.title1` / `-emphasized` 28/400, 700 | Roboto 28/400, 700 | `headlineMedium` |
| `type.title2` 22/400 | Roboto 22/400 | `titleLarge` (also the top app bar title) |
| `type.headline` 17/600 | Roboto 16/500 | `titleMedium` |
| `type.body` / `-emphasized` 17/400, 700 | Roboto 16/400, 700 | `bodyLarge` |
| `type.subheadline` 15/400 | Roboto 14/400 | `bodyMedium` |
| `type.subheadline-emphasized` 15/600 | Roboto 14/500 | `titleSmall` |
| `type.control` 15/500 | Roboto 14/500 | `labelLarge` |
| `type.control-small` 13/500 | Roboto 12/500 | `labelMedium` |
| `type.footnote` 13/400 | Roboto 12/400 | `bodySmall` |
| `type.footnote-emphasized` 13/600 (section headers) | Roboto 12/500 | `labelMedium` |
| `type.caption-emphasized` 12/600 | Roboto 11/500 | `labelSmall` |

SkipUI maps SwiftUI text styles (`.headline`, `.body`, …) to Material roles itself. `keepTypography` in the app's
`Main.kt` corrects the roles behind `.title`, `.title2` and `.subheadline`. The cost: dialog titles share `.title2`'s role
(`headlineSmall`) and are 26 instead of 24. Weights that the code sets (`.semibold`) stay as on iOS.

## Shapes and dimensions

| Material shape | Token | Used by |
|---|---|---|
| `extraSmall` 4 | Material default | Menus, text fields |
| `small` | `radius.control` 10 | Chips, small buttons |
| `medium`, `large` | `radius.card` 16 | Cards, list groups |
| `extraLarge` | `radius.sheet` 28 | Bottom sheets, dialogs, date picker |
| full | `radius.full` | Buttons, search bar, navigation indicator |

`spacing.*` and `size.*` are the same numbers in dp. The minimum touch target is **48 dp** on Android
(Material's `minimumInteractiveComponentSize`), not `size.touch-target` 44.
