# 0051. Phosphor glyphs for app chrome on every platform (2026-12-01, KEEP-115)

Status: Accepted. Adopted in the iOS app by KEEP-126: every `Icons.*` constant draws through
`Image(icon:)` / `Label(_:icon:)` (Assets), and lint (`sf_symbol_literal`) rejects `Image(systemName:)`.

**Decision:**
- **App chrome uses Phosphor** (phosphoricons.com, MIT) on iOS, Android and in Penpot: tab bar,
  toolbars, settings rows, menus, empty states, everything that is an `Icons.*` constant today. The
  glyph set is one manifest, `design/icons/icons.json` (platform-neutral glyph id → Phosphor icon and
  the weights the apps draw: regular, bold, fill), with the used Phosphor SVGs vendored next to it and
  pinned to a phosphor-icons/core commit. The KEEP-115 task notes hold the mapping from every SF Symbol
  the app used to its glyph.
- **iOS draws them as generated custom symbols.** `scripts/icons/generate_ios.py --format symbolset`
  writes one custom SF Symbol per glyph weight (`glyph.<id>`, `.bold`, `.fill`) into an asset catalog,
  so they size with the font, follow Dynamic Type and sit on the text baseline like SF Symbols. Call
  sites that draw a symbol semibold or heavier use the `.bold` asset: Phosphor's weights aren't
  point-compatible, so Xcode can't interpolate them. Phosphor's square 256 frame is kept (no trimmed
  side bearings).
- **Face ID, Touch ID and Optic ID stay SF Symbols on iOS** (`ios.system` in the manifest): they name
  Apple features that exist only there. Android shows its system biometric UI or a Material icon.
- **Keep's own glyphs live in the same manifest.** The split glyph (`split`: the Add Transaction split
  button and split rows) is drawn by `ios/DesignTokens/generate_split_symbol.py`; iOS keeps its
  `custom.arrow.split` symbol, which has real weight masters (`ios.symbol`), and Android and Penpot get
  the same drawing from `design/icons/custom/regular/split.svg`.
- **Android** gets VectorDrawables from the same manifest (`scripts/icons/generate_android.py`), and
  **Penpot** gets components `Phosphor / <weight> / <name>` and `Keep / <weight> / <name>` on the page
  "Phosphor" (`scripts/icons/generate_penpot.py` + `penpot_import.js`). `design/icons/README.md` has
  the steps.
- **User data keeps the colorful catalogue** (ADR 0022). Stored `icon` fields hold catalogue ids only;
  glyph ids are never stored (proposal in `docs/contracts/sync-document.md` → Icons).
- The tab bar is icon-only with Home `house-simple`, Transactions `list-bullets`, Budget
  `calendar-check`, Overview `chart-pie-slice` (outline idle, fill selected) and `plus`.
  Budget was `notepad` until KEEP-168 changed the SF tab icon to `calendar.badge.checkmark`.

**Why:** Apple licenses SF Symbols for Apple platforms only, and the Android app (KEEP-113, KEEP-046)
must look like the iOS one and read the same file. One glyph set, one manifest and generators keep the
three surfaces in step without a runtime package. Phosphor has a filled twin for every icon (tab bar
selected states) and covers all 88 SF Symbols the app used: of the 92 uses compared (four symbols
appear both in the tab bar and elsewhere), 77 match directly, 6 are close, 3 are the Apple-only
biometrics, and 6 tab bar glyphs changed on purpose. On the spike branch the swapped
app built first time and looked the same as with SF Symbols at the default and the largest
accessibility text size, light and dark.

**Rejected alternatives:**
- **Keep SF Symbols for now:** Android would need a second set anyway, chosen later under time
  pressure, and the two apps would drift.
- **Platform-native per platform** (SF Symbols on iOS, Material Symbols on Android behind semantic
  names): the cheapest and most native, but two looks to design, document and keep in sync, and Penpot
  could only show one of them.
- **Material Symbols everywhere** (Apache 2.0, 3k+, variable weight and fill): the largest set and
  closest to SF Symbols conceptually, but it reads as Google-styled on iOS.
- **Lucide:** outline only; no filled variants for selected states.
- **Tabler:** only part of the set has filled variants.
- **The official `phosphor-icons/swift` package:** a runtime dependency that ships all 9,108 images
  (176 MB compiled for the simulator, vectors not preserved), returns resizable images that don't
  follow Dynamic Type, and needs a frame at every call site.
- **Template image sets instead of custom symbols:** a third the size, but they draw at a fixed 24 pt,
  so every call site would need sizing code to follow Dynamic Type, and they don't sit on the baseline.
- **Interpolated weight masters** (Phosphor thin/regular/bold as Ultralight/Regular/Black): only 12 of
  75 glyphs are point-compatible, so Xcode can't build them; explicit `.bold` assets instead.

**Consequence:**
- KEEP-126 adopts it in the iOS app: the generated `Glyphs.xcassets` in Assets, an
  `Image(icon:)` helper, `Icons.*` values as glyph names, `.bold` at the semibold call sites (listed in
  KEEP-115), a unit test that every glyph name resolves, and `CatalogOrSystemIcon` without its SF Symbol
  lookup. Then the rules that say "SF Symbols (`Icons.*`) for app chrome" (`ios/AGENTS.md`,
  swift rules, ADR 0022's two-systems paragraph) change to glyphs.
- A new glyph is added to the manifest (and its SVG), then the generators run and Penpot is synced; no
  hand-drawn or hand-edited glyph assets on any platform.
- Phosphor glyphs read a touch lighter than SF regular at body size; tune `BOX_PER_POINT` in the
  generator if that shows on real screens.
