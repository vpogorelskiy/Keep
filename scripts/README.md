# Scripts

Repo tooling. Run with `python3 -I scripts/<name>.py`.

| Script | Purpose |
|---|---|
| `update_xcstrings.py` | One-off, historical: added translator comments and the 20 locale translations to the old central catalog in Assets, before strings moved to per-package catalogs (ADR 0008). Its tables only touch keys still in that catalog. Add new strings with the `ios-add-localization` skill |
| `migrate_regional_to_base.py` | One-off: moved regional locale codes (`de-DE`) to base codes (`de`) |
| `fetch_currencies.py` | Regenerate `currencies.json` (Assets) from Wikipedia's circulating currencies list |
| `merge_icons.py` | Merge the private icon files from `~/.config/keep/icons/` (catalog + manifest) into the Icons package catalog and regenerate `IconCatalog.json`; run by the fastlane build/test/archive lanes and `ci_post_clone.sh`, and by the Keep scheme's pre-action for IDE builds. A missing folder warns; `--require-all` (store archives) fails instead (KEEP-160) |
| `make_card_icons.py` | Draw Keep's own card icons (`card-<colour>.svg`, shipped as vectors) into `icon_manual/`; no dependencies |
| `validate_icon_metadata.py` | Check icon names/keywords per locale, default-category coverage and golden queries |
| `check_backlog_task.py` | Check the branch's Backlog.md task before a PR (`--require review`) or after `/merge-pr` (`--require done`); `--hook` for Claude Code |
| `task_base_branch.py` | Print a task's base branch: `skip` with the label `skip-branch`, else `main` (ADR 0075); the task hook refuses a PR into another one |
| `sync_skip.py` | Merge `main` into `skip` in its own worktree, build the iOS app, push when it passes (`--abort`, `--build`; ADR 0075) |
| `backlog_to_main.py` | After a PR into `skip` was merged, copy its `backlog/` changes to `main` and push (run by `/merge-pr`) |
| `backlog_orca_status.py` | Backlog.md `onStatusChange` hook: mirror a task's status onto its Orca workspace |
| `apple-pay-shortcut/make_shortcuts.py` | Make the signed "Keep Apple Pay" shortcut per build (dev, beta, release) from `apple-pay-shortcut/template.plist`, to share as iCloud links (KEEP-103, ADR 0046; steps in `apple-pay-shortcut/README.md`) |
| `icons/generate_ios.py` | Generate the iOS glyph asset catalog (`--format symbolset` or `imageset`) from `design/icons/icons.json` and the vendored Phosphor SVGs (see `design/icons/README.md`) |
| `icons/preview_ios.swift` | Render compiled glyph catalogs next to the SF Symbols they replace, at Dynamic Type sizes and weights (`swift scripts/icons/preview_ios.swift …`, macOS) |
| `icons/generate_android.py` | Generate Android VectorDrawables (`glyph_<id>.xml`) from the same manifest into a `res` folder; `--ids` for a sample |
| `icons/generate_penpot.py` | Export the manifest's Phosphor drawings as `phosphor_glyphs.json` for Penpot |
| `app-icon/make_layers.py` | Write the K app icon's three SVG layers (stem, leg, fold) into `design/app-icon/layers/` for Icon Composer; re-import changed layers into `ios/Keep/AppIcon.icon` |
| `app-icon/generate_concepts.py`, `app-icon/generate_teal_diamond.py` | Regenerate the KEEP-025 brainstorm SVGs in `design/app-icon/concepts/` |
| `icons/penpot_import.js` | Penpot MCP helper (`execute_code`): create the missing `Phosphor / <weight> / <name>` components and lay out the Phosphor page (`design/icons/README.md` → Penpot) |

Category icons: edit `icon_catalogue_source.json` (external icon names/ids; own hand-made files in
`icon_manual/` for the tracked card icons), put third-party imagesets + manifest entries in
`~/.config/keep/icons/` (root README, Private files), run `merge_icons.py`, then add the icon to every
`IconMetadata-<locale>.json`. See ADR 0022.
Tests of the branch scripts: `python3 -I -m unittest discover -s scripts/tests -t scripts/tests`.
Design token generation lives in `ios/DesignTokens/`; the Swift style checker in `ios/scripts/`.
