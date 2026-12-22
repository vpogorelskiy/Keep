# Design

Shared by every platform. The Penpot file **Keep** is the source of truth.

| File | Contents |
|---|---|
| `tokens.json` | Token sets exported from Penpot (Tokens panel). Don't edit by hand; re-export |
| `DESIGN_TOKENS.md` | "Calm Native" token sets and how each maps to code |
| `penpot-conventions.md` | Pages, board naming and agent rules for the Penpot file |
| `android.md` | Android (Material 3): the token-to-role mapping and the counterparts of iOS-only patterns |

The Phosphor glyph set (`icons/`: manifest and SVGs, read by `scripts/icons/`) is not published in this
repository.

Platform consumers generate their assets from `tokens.json`:

- iOS: `python3 -I ios/DesignTokens/generate_colorsets.py` → `Colors.xcassets` in the Assets package.

Screen-level specs live with each platform (iOS: `ios/doc/UI_STRUCTURE.md`); the redesign plans are
tasks in `backlog/` (milestone "Calm Native redesign").
