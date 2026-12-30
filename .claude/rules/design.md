---
paths:
  - "design/**"
  - "ios/DesignTokens/**"
  - "shared/Packages/Core/CoreUI/Sources/CoreUI/DesignSystem/**"
  - "shared/Packages/Core/Assets/Sources/Assets/Resources/Colors.xcassets/**"
---

# Design system

- Penpot file **Keep** is the source of truth. `design/tokens.json` is exported from its Tokens panel;
  never hand-edit token values in code or in that file.
- Token names are identical in Penpot and code (`design/DESIGN_TOKENS.md` maps them).
- Regenerate iOS colors from the tokens: `python3 -I ios/DesignTokens/generate_colorsets.py`.
- App code takes every color from `AppColors` (CoreUI `DesignSystem/`); `ios/scripts/check_raw_colors.py`
  fails lint and Xcode Cloud on raw `Color(...)`, system colors and hex literals elsewhere.
- Penpot layout and naming conventions: `design/penpot-conventions.md`. Docs cite page and board
  names, never coordinates.
