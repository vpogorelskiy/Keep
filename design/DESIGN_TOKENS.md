# Design tokens — "Calm Native"

Source of truth: Penpot file **Keep** → Tokens panel, plus the **Design System** page
(spec sheets and components). This document maps Penpot token names to their
Swift counterparts (CoreUI / Assets). Names must stay identical on both sides.

## Token sets

Android maps these tokens to Material 3 roles in `android.md`.

| Set | Contents |
|---|---|
| `core/palette` | Raw primitives (`palette.gray.*`, `palette.green.*`, `palette.indigo.*`, `palette.teal.*`, …). Never used directly in designs or code. |
| `brand/indigo`, `brand/teal` | `brand.{light,dark}.{accent, accent-soft, on-accent}`. Exactly one is active, chosen with the **Brand** theme. **Teal is the chosen brand** (*decided 2026-11-01*); Indigo is kept only for comparison. |
| `semantic/color` | Everything designs and code use, with explicit mode prefixes: `light.*` and `dark.*`. |
| `semantic/effects` | Shadows, used only for glass and floating chrome. |
| `semantic/chart-pastel` | Categorical chart palette: `chart-pastel.1…8`, same values in both modes. |
| `platform/android` | Material roles no semantic token fits: `{light,dark}.android.inverse-{surface,on-surface,primary}` (snackbar), references to the other mode's tokens. Android only (`android.md`). |
| `core/dimension` | `spacing.*`, `radius.*`, `size.*`. |
| `core/typography` | `type.*` text styles (SF Pro). |

**Why the mode prefix:** Penpot resolves tokens for the whole file, and the mockups show
Light and Dark next to each other. So each semantic color exists twice (`light.bg.surface`,
`dark.bg.surface`). In code they become **one** color asset with Any/Dark appearances, named
without the prefix.

## Semantic colors → Swift

Each row is one colorset in `shared/Packages/Core/Assets/Sources/Assets/Resources/Colors.xcassets`
(Any/Dark), listed in `ColorToken` and exposed from `AppColors`. The colorsets are generated, never
edited by hand:

1. Export the token sets from Penpot to `design/tokens.json` (`{set: {token: {type,
   value}}}`; the plugin export used for the first version skips `brand/indigo` and
   `semantic/chart`).
2. Run `python3 -I ios/DesignTokens/generate_colorsets.py` from the repo root.
3. If a token was added or removed, update `ColorToken`; `ColorTokenTests` fails until the two match.

Mockup-only tokens (`bg.scrim`, `glass.*`, `tabbar.material`, `tabbar.highlight`) are not generated.

| Penpot (`light.*` / `dark.*`) | Light | Dark | Swift |
|---|---|---|---|
| `bg.grouped` | #F2F2F7 | #000000 | `AppColors.Background.grouped` |
| `bg.surface` | #FFFFFF | #1C1C1E | `AppColors.Background.surface` |
| `bg.sheet` | #F2F2F7 | #1C1C1E | `AppColors.Background.sheet` |
| `bg.surface-raised` | #FFFFFF | #2C2C2E | `AppColors.Background.surfaceRaised` (cards inside sheets) |
| `bg.icon-container` | #F2F2F7 | #2C2C2E | `AppColors.Background.iconContainer` |
| `bg.scrim` | #B8B8BD | #000000 | mockup-only stand-in for the system sheet dimming |
| `bg.dimming` | #000000 18% | #000000 50% | `AppColors.Background.dimming` (screen under the hold-to-talk overlay) |
| `text.primary` | #000000 | #FFFFFF | `AppColors.Text.primary` |
| `text.secondary` | #6E6E73 | #A1A1A6 | `AppColors.Text.secondary` (darker than iOS default for ≥4.5:1) |
| `text.tertiary` | #AEAEB2 | #636366 | `AppColors.Text.tertiary` (placeholders, chevrons only) |
| `separator` | #E5E5EA | #38383A | `AppColors.separator` |
| `accent` | brand | brand | `AppColors.accent` |
| `accent-soft` | brand @12% | brand @18% | `AppColors.accentSoft` (selected chips, recognized tokens) |
| `on-accent` | brand | brand | `AppColors.onAccent` |
| `money.income` | #1A7F37 | #32D74B | `AppColors.Money.income` |
| `money.expense` | → `text.primary` | → `text.primary` | `AppColors.Money.expense` (sign "−", never red) |
| `money.transfer` | → `text.secondary` | → `text.secondary` | `AppColors.Money.transfer` |
| `money.negative` | #D70015 | #FF6961 | `AppColors.Money.negative` (negative balance, over budget, errors) |
| `money.warning` | #C2410C | #FB923C | `AppColors.Money.warning` (a budget line close to its limit and ahead of pace; the warning under Settings › Apple Pay › Run the shortcut manually) |
| `glass.fill` / `glass.fill-raised` / `glass.stroke` | — | — | mockup approximation of `.glassEffect()`; not a code color |
| `control.track` / `control.thumb` | — | — | `AppColors.Control.track` / `.thumb` (`CapsuleSegmentedControl`) |
| `fill.placeholder` / `fill.handle` | — | — | skeleton token, sheet grabber |
| `tabbar.*` | — | — | `tabbar.item-selected` = `{accent}` (*decided 2026-11-01*); other items mirror the system tab bar |

## Chart palette → `Colors.Overview`

The pastel palette (`semantic/chart-pastel`, *decided 2026-11-01*) replaces the 16 hardcoded hex
values in `Colors+Overview.swift`. Hues are assigned in order of category share, and anything past
8 slices goes into "Other". The colors come from `ios/doc/examples/donut-thick.jpg` and are used by
the "Overview" mockups. The values are the same in both modes.

| Token | Value | Token | Value |
|---|---|---|---|
| `chart-pastel.1` green | #68BC71 | `chart-pastel.5` red | #E57470 |
| `chart-pastel.2` blue | #67BAE6 | `chart-pastel.6` purple* | #A98BD9 |
| `chart-pastel.3` yellow | #FED964 | `chart-pastel.7` teal* | #5CC2B5 |
| `chart-pastel.4` orange | #FEAE7B | `chart-pastel.8` pink* | #F28DB2 |

\* Added to fill out 8 hues in the same pastel family. "Other" is `gray.300` / `gray.600`.
On white they fall below 3:1 (yellow is about 1.4:1), so the percentage labels in the list are
required, not optional: a slice is never identified by color alone. Green and red overlap with
the income and negative colors.

Swift: `AppColors.Chart.color(at:)` plus `AppColors.Chart.other`, backed by colorsets.

Donut shape: ring thickness 0.38 × outer radius, corner radius about 7pt at a 200pt diameter, and
a 4pt gap with parallel edges. The center amount uses `type.amount-title2` (SF Pro Display 600 22).

## Brand

| Token | Indigo | Teal |
|---|---|---|
| `brand.light.accent` | #4F46E5 | #0F766E |
| `brand.dark.accent` | #8B8CF8 | #2DD4BF |
| `brand.light.on-accent` | #FFFFFF | #FFFFFF |
| `brand.dark.on-accent` | #0B0B2E | #042F2E |

Teal sits close to `money.income`. Check that pairing before adopting it.

## Typography → `AppFonts`

| Penpot | Spec | Swift |
|---|---|---|
| `type.amount-hero` | SF Pro Display 600 40 | `.amountHeroFont()` (scales with Dynamic Type; monospaced digits built in) |
| `type.amount-title` | SF Pro Display 600 28 | `AppFonts.amountTitle` + `.monospacedDigit()` |
| `type.amount-row` | SF Pro Text 600 17 | `AppFonts.amountRow` + `.monospacedDigit()` |
| `type.title1` / `-emphasized` | SF Pro Display 400 / 700 28 | `Font.title` / `.bold()` (paywall title) |
| `type.headline` | 600 17 | `Font.headline` |
| `type.body` / `type.body-emphasized` | 400 / 700 17 | `Font.body` / `.bold()` |
| `type.subheadline` / `-emphasized` | 400 / 600 15 | `Font.subheadline` / `.weight(.semibold)` |
| `type.control` / `type.control-small` | 500 15 / 500 13 | chip and segment labels: `.subheadline.weight(.medium)` / `.footnote.weight(.medium)` |
| `type.footnote` / `-emphasized` | 400 / 600 13 | `Font.footnote` / `.weight(.semibold)` (section headers) |
| `type.caption-emphasized` | 600 12 | `Font.caption.weight(.semibold)` |

Penpot can't render tabular digits, so amounts in the mockups won't align perfectly. In code,
every `type.amount-*` must use `.monospacedDigit()`.

## Dimensions

- `spacing.xxs…xxl` = 4, 8, 12, 16, 24, 32, 48 → `Spacing.xxs…xxl` (already matches).
- `radius.control` 10, `radius.card` 16, `radius.sheet` 28, `radius.full` 9999 → `CornerRadius.control/card/sheet/circle`.
- `size.touch-target` 44, `size.icon-container` 36, `size.row` 56, `size.button` 56 → `Size.*`.
- Every tappable element responds over at least 44pt. Chips are drawn at 34pt but extend their
  tap area to 44pt. The capsule segmented control is 36pt high (about 32pt per segment) on
  purpose, matching the system segmented control.

## Components (Penpot "Design System" page)

Every component has a `Mode = Light | Dark` variant property.

Button / Glass Icon · Button / Glass Text · Button / Primary · Button / Circle Icon (Level:
Surface / Raised) · Filter Chip (State) · Segmented Control (Selected) · Period Switcher · Section Header ·
Category Icon · Transaction Row (Separator) · Summary Card · Favorite Tile (Type) ·
Search Bar (State) · Tab Bar (Selected: Favorites / Transactions / Budget /
Overview) · Category Share Row (Separator) · Segmented Control 3 (Selected: First / Second /
Third) · Form Row (Separator) · Keypad Key (Type: Digit / Delete) · Plan Option (Selected: Yes /
No; the selected plan gets a 2pt inner `accent` stroke and a filled check, never only a color fill).

Also on the page: **Recognized Highlight**, the outline for fields filled by voice input (`accent`,
1.5pt inner stroke, fades about 2s after the sheet opens) → `.recognizedHighlight(_:in:)`.
The custom split symbol (`custom.arrow.split`) is on the "SF Symbols" page.

Keypad digit keys use `bg.surface-raised` with `type.title2` (SF Pro Text 400 22) labels. The "."
and delete keys have no fill, like the iOS decimal pad, so they read as function keys.

Transfer amount focus: only one amount card takes keypad input at a time. The focused card uses
`bg.surface-raised`, an inner account button on `bg.sheet` and a `text.primary` amount. There is
no cursor, because input always appends at the end. The inactive card swaps both fills (card on `bg.sheet`, button on
`bg.surface-raised`) and its amount uses `text.secondary`. Avoid `text.tertiary` here: it is
below 3:1 and reads as a placeholder. On a sheet, chips and cards use `bg.surface-raised` rather than
`bg.surface`, so they stay visible against `bg.sheet` in dark mode.

Account rows reuse **Transaction Row**: the subtitle holds type · currency (· Default), and the
amount uses `money.negative` only when the balance is below zero.
