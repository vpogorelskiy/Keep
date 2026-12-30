#!/usr/bin/env python3
"""
Merge private icon files into the Icons package asset catalog, at build time.

The repo tracks only Keep's own icons: the six card drawings (`card-<colour>`)
in `ColorfulIcons.xcassets`. The remaining catalogue icons (third-party files,
see the root README "Private files") live outside the repo in
`~/.config/keep/icons/`:

    ~/.config/keep/icons/
        manifest.json                    {"format": 1, "icons": [{"id", "name",
                                              "categories": [...], "keywords": [...]}]}
        ColorfulIcons.xcassets/
            Colorful/<id>.imageset/      Contents.json + PNG/SVG files

The fastlane build/test lanes run this script before xcodebuild compiles the
Icons package resources (and the Keep scheme carries it as a pre-action for
IDE builds), so the images join the tracked catalog for that build. Merged
imagesets are git-ignored; nothing here downloads anything and
no licence-specific fetching happens — where the files in the folder come
from is each user's responsibility (root README, "Private files").

The repo catalogue is the source of truth for ids, sections and localized
names/keywords (`scripts/icon_catalogue_source.json`, `IconMetadata*`): the
external manifest is an inventory that merge validates against it (known id,
matching category, its own name/keywords present, imageset on disk). Invalid
entries are skipped with a warning. A missing folder warns and builds with
the tracked cards only. `IconCatalog.json` is regenerated from the source.

`--require-all` (store archives: `fastlane archive`, `beta`, `release`) turns that
tolerance off: a missing folder, any skipped entry or any catalogue icon without
an image exits 1, so a build that would ship placeholder icons never reaches
App Store Connect.

Usage (from repo root; the lanes and the scheme pre-action pass no arguments):
  python3 -I scripts/merge_icons.py [--require-all] [icons-dir]   # default ~/.config/keep/icons
"""

import json
import os
import shutil
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE_PATH = os.path.join(REPO_ROOT, "scripts", "icon_catalogue_source.json")
RESOURCES_DIR = os.path.join(
    REPO_ROOT, "shared", "Packages", "Core", "Icons", "Sources", "Icons", "Resources"
)
COLORFUL_DIR = os.path.join(RESOURCES_DIR, "ColorfulIcons.xcassets", "Colorful")
CATALOG_JSON_PATH = os.path.join(RESOURCES_DIR, "IconCatalog.json")
DEFAULT_ICONS_DIR = os.path.expanduser("~/.config/keep/icons")


def load_source():
    with open(SOURCE_PATH, encoding="utf-8") as f:
        return json.load(f)["sections"]


def catalogue(sections):
    """id -> section id, and the ids tracked in the repo (manual icons)."""
    by_id = {}
    tracked = set()
    for section in sections:
        for icon in section["icons"]:
            by_id[icon["id"]] = section["id"]
            if icon.get("manual"):
                tracked.add(icon["id"])
    return by_id, tracked


def write_catalog_json(sections):
    catalog = {
        "sections": [
            {
                "id": section["id"],
                **({"isBrand": True} if section.get("isBrand") else {}),
                "icons": [icon["id"] for icon in section["icons"]],
            }
            for section in sections
        ]
    }
    text = json.dumps(catalog, indent=2, ensure_ascii=False) + "\n"
    current = ""
    if os.path.exists(CATALOG_JSON_PATH):
        with open(CATALOG_JSON_PATH, encoding="utf-8") as f:
            current = f.read()
    if current != text:
        with open(CATALOG_JSON_PATH, "w", encoding="utf-8") as f:
            f.write(text)


def load_manifest(icons_dir):
    path = os.path.join(icons_dir, "manifest.json")
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    if isinstance(data, dict):
        return data.get("icons")
    return data


def valid_imageset(path):
    return os.path.isdir(path) and os.path.isfile(os.path.join(path, "Contents.json")) and any(
        name.endswith((".png", ".svg")) for name in os.listdir(path)
    )


def remove_stale(merged_ids, tracked_ids):
    """Drop previously merged imagesets that are no longer supplied."""
    for name in os.listdir(COLORFUL_DIR):
        if not name.endswith(".imageset"):
            continue
        icon_id = name[: -len(".imageset")]
        if icon_id not in merged_ids and icon_id not in tracked_ids:
            shutil.rmtree(os.path.join(COLORFUL_DIR, name))


def main(argv):
    args = argv[1:]
    require_all = "--require-all" in args
    args = [arg for arg in args if arg != "--require-all"]
    icons_dir = os.path.abspath(os.path.expanduser(args[0])) if args else DEFAULT_ICONS_DIR
    sections = load_source()
    by_id, tracked = catalogue(sections)
    write_catalog_json(sections)

    if not os.path.isdir(icons_dir):
        remove_stale(set(), tracked)
        if require_all:
            print(
                f"error: merge_icons: {icons_dir} not found, and this build needs every catalogue icon "
                "(see the root README, Private files).",
                file=sys.stderr,
            )
            return 1
        print(
            f"warning: merge_icons: {icons_dir} not found — building with the "
            f"{len(tracked)} tracked card icons only (see the root README, Private files).",
            file=sys.stderr,
        )
        return 0

    warnings = []
    try:
        entries = load_manifest(icons_dir)
    except (OSError, ValueError) as error:
        entries = None
        warnings.append(f"manifest.json unreadable ({error}); building with tracked cards only")
    if not isinstance(entries, list):
        if not warnings:
            warnings.append("manifest.json has no icon list; building with tracked cards only")
        entries = []

    external_colorful = os.path.join(icons_dir, "ColorfulIcons.xcassets", "Colorful")
    merged = set()
    seen = set()
    for entry in entries:
        icon_id = entry.get("id") if isinstance(entry, dict) else None
        if not isinstance(icon_id, str) or not icon_id:
            warnings.append(f"skipping entry without an id: {entry!r}")
            continue
        if icon_id in seen:
            warnings.append(f"{icon_id}: duplicate manifest entry, skipped")
            continue
        seen.add(icon_id)
        if icon_id in tracked:
            warnings.append(f"{icon_id}: tracked in the repo already, external copy skipped")
            continue
        if icon_id not in by_id:
            warnings.append(f"{icon_id}: not in the repo catalogue, skipped")
            continue
        if entry.get("categories") != [by_id[icon_id]]:
            warnings.append(
                f"{icon_id}: manifest categories {entry.get('categories')!r} do not match "
                f"the repo section {[by_id[icon_id]]!r}, skipped"
            )
            continue
        if not isinstance(entry.get("name"), str) or not entry["name"]:
            warnings.append(f"{icon_id}: manifest has no name, skipped")
            continue
        keywords = entry.get("keywords")
        if not isinstance(keywords, list) or not keywords or not all(
            isinstance(word, str) and word for word in keywords
        ):
            warnings.append(f"{icon_id}: manifest has no keywords, skipped")
            continue
        source_imageset = os.path.join(external_colorful, f"{icon_id}.imageset")
        if not valid_imageset(source_imageset):
            warnings.append(f"{icon_id}: no imageset at {source_imageset}, skipped")
            continue
        target = os.path.join(COLORFUL_DIR, f"{icon_id}.imageset")
        if os.path.isdir(target):
            shutil.rmtree(target)
        shutil.copytree(source_imageset, target)
        merged.add(icon_id)

    remove_stale(merged, tracked)
    for warning in warnings:
        print(f"warning: merge_icons: {warning}", file=sys.stderr)
    print(f"merge_icons: merged {len(merged)} external icons (+{len(tracked)} tracked cards)")
    if require_all:
        missing = sorted(set(by_id) - tracked - merged)
        if missing:
            shown = ", ".join(missing[:10]) + (f", … ({len(missing)} in all)" if len(missing) > 10 else "")
            print(
                f"error: merge_icons: {len(missing)} catalogue icons have no usable image in {icons_dir}: "
                f"{shown}. A store build must not ship placeholders.",
                file=sys.stderr,
            )
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
