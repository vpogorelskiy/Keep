# 0079. Android icons: Material Symbols stand in for SF Symbols, under the SF names (2026-12-21)

Status: Accepted (KEEP-132). Temporary like ADR 0075/0076: ends with a no-go in KEEP-113.

**Decision:**
- Shared screens keep naming SF Symbols (`Icons.*`). On Android the app module has a symbol set of the same name in
  `android/Sources/Keep/Resources/Module.xcassets`, drawn with the matching Material Symbol (Outlined, Apache 2.0).
  SkipUI looks a system name up there first and shows a warning triangle for a name it can't find.
- `android/scripts/material_symbols.py` writes the sets from its table of SF name → Material name, using the layout of
  Apple's symbol template: the Android build also compiles the asset catalogue with `actool`, which rejects plain SVGs.
- The colorful catalogue is the same on both platforms: the Android scripts run `scripts/merge_icons.py`.

**Why:** SF Symbols may only ship on Apple platforms. Matching by name leaves shared code and `Icons.*` unchanged.

**Rejected alternatives:**
- Exporting the SF Symbols as SVGs: Apple's licence forbids it.
- A second set of Android names in `Icons.*`: every constant and call site would need a platform branch.
- SkipUI's built-in Material subset alone: it covers few of the names the list uses.

## Update (2026-12-23, KEEP-195): Phosphor glyphs replace most stand-ins

KEEP-126 (ADR 0051) moved `Icons.*` from SF Symbol names to Phosphor glyphs. Phosphor may ship on Android, and SkipUI's
`Image(_:bundle:)` also draws symbol sets from a package's bundle, so Android draws the same
`Assets/Resources/Glyphs.xcassets` as iOS through `Image(icon:)`.

- Material Symbols stay only for the two names a transaction row can show that aren't glyphs: `custom.arrow.split` and
  `square.2.layers.3d.fill`. The other sixteen sets are gone.
- SkipUI can't tell whether an asset exists, so both platforms pick bold drawings from the list `GlyphNames.boldGlyphs`
  instead of asking the catalogue; `GlyphsTests` compares the two. That also keeps UIKit and `os` out of Assets (ADR 0081);
  `UIImage(icon:)` is in CoreUI.
