#!/usr/bin/env python3
"""Generate the semantic color assets from the Penpot token export.

Usage:
    python3 -I ios/DesignTokens/generate_colorsets.py   (paths resolve from the script, any cwd works)

Reads design/tokens.json at the repo root (exported from the Penpot file "Keep", Tokens panel) and writes one
colorset per semantic color token into shared/Packages/Core/Assets/Sources/Assets/Resources/Colors.xcassets.
Each token exists twice in Penpot (`light.<name>` and `dark.<name>`); here they become one colorset
named `<name>` with dots replaced by dashes (`bg.surface` -> `bg-surface`), with Any and Dark
appearances. The folder is regenerated from scratch, so never edit it by hand.
"""

import json
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOKENS = ROOT / "design" / "tokens.json"
OUTPUT = ROOT / "shared/Packages/Core/Assets/Sources/Assets/Resources/Colors.xcassets"

# Token sets that hold the active values (brand/teal is the chosen brand).
SETS = ["core/palette", "brand/teal", "semantic/color", "semantic/chart-pastel"]

# Semantic tokens that only exist for the mockups and never become app colors.
MOCKUP_ONLY = re.compile(r"^(bg\.scrim|glass\..*|tabbar\.(material|highlight))$")

REFERENCE = re.compile(r"^\{(.+)\}$")
HEX = re.compile(r"^#([0-9A-Fa-f]{6})([0-9A-Fa-f]{2})?$")


def load_tokens():
    data = json.loads(TOKENS.read_text())
    tokens = {}
    for set_name in SETS:
        for name, token in data[set_name].items():
            if token["type"] == "color":
                tokens[name] = token["value"]
    return tokens


def resolve(tokens, name, seen=()):
    value = tokens[name]
    match = REFERENCE.match(value)
    if match:
        target = match.group(1)
        if target in seen:
            raise ValueError(f"reference cycle at {name}")
        return resolve(tokens, target, seen + (name,))
    if not HEX.match(value):
        raise ValueError(f"unsupported color value {value!r} for {name}")
    return value


def components(hex_value):
    match = HEX.match(hex_value)
    rgb, alpha = match.group(1), match.group(2) or "FF"
    return {
        "color-space": "srgb",
        "components": {
            "red": f"0x{rgb[0:2].upper()}",
            "green": f"0x{rgb[2:4].upper()}",
            "blue": f"0x{rgb[4:6].upper()}",
            "alpha": f"{int(alpha, 16) / 255:.3f}",
        },
    }


def colorset(light, dark):
    return {
        "colors": [
            {"color": components(light), "idiom": "universal"},
            {
                "appearances": [{"appearance": "luminosity", "value": "dark"}],
                "color": components(dark),
                "idiom": "universal",
            },
        ],
        "info": {"author": "xcode", "version": 1},
    }


def semantic_names(tokens):
    names = set()
    for name in tokens:
        if name.startswith("light."):
            base = name[len("light."):]
            if f"dark.{base}" in tokens and not MOCKUP_ONLY.match(base):
                names.add(base)
    return sorted(names)


def main():
    tokens = load_tokens()
    names = semantic_names(tokens)
    # Resolve everything first so a bad reference fails before the asset folder is touched.
    colorsets = {
        base: colorset(resolve(tokens, f"light.{base}"), resolve(tokens, f"dark.{base}"))
        for base in names
    }
    if OUTPUT.exists():
        shutil.rmtree(OUTPUT)
    OUTPUT.mkdir(parents=True)
    info = {"info": {"author": "xcode", "version": 1}}
    (OUTPUT / "Contents.json").write_text(json.dumps(info, indent=2) + "\n")
    for base, contents in colorsets.items():
        folder = OUTPUT / f"{base.replace('.', '-')}.colorset"
        folder.mkdir()
        (folder / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")
    print(f"Wrote {len(names)} colorsets to {OUTPUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
