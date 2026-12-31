#!/usr/bin/env python3
"""Writes the Android app's symbol sets: Material Symbols standing in for the icon names that aren't glyphs.

The Phosphor glyphs (glyph.*) come from the shared Assets package and need nothing here.

SkipUI draws Image(systemName:) from a symbol set of that name in the app module's assets, and SF Symbols may not
ship on Android. The SVGs follow Apple's symbol template, because the Android build also compiles the catalogue with
actool. Add a line to SYMBOLS, then run: python3 -I android/scripts/material_symbols.py
Material Symbols: Google, Apache License 2.0.
"""
import json, pathlib, re, urllib.request

REPO = pathlib.Path(__file__).resolve().parents[2]
ASSETS = REPO / "android/Sources/Keep/Resources/Module.xcassets"
TEMPLATE = (REPO / "shared/Core/Assets/Sources/Assets/Resources/Symbols.xcassets"
            "/custom.arrow.split.symbolset/custom.arrow.split.svg").read_text()
# Apple's template sizes glyphs in points at 100 pt; Material Symbols draw on a 960 unit box.
SCALE = 90 / 960

# SF Symbol name, Material Symbol name, filled.
SYMBOLS = """custom.arrow.split call_split 0
square.2.layers.3d.fill layers 1
touchid fingerprint 0
faceid face 0"""
def scaled(path):
    assert not re.search("[Aa]", path), "arc flags must not be scaled"
    out = re.sub(r"-?(?:\d*\.\d+|\d+)", lambda m: " " + format(float(m.group()) * SCALE, ".3f") + " ", path)
    return re.sub(r" +", " ", out).strip()


for line in SYMBOLS.splitlines():
    symbol, material, fill = line.split()
    variant = "fill1" if fill == "1" else "default"
    url = f"https://fonts.gstatic.com/s/i/short-term/release/materialsymbolsoutlined/{material}/{variant}/24px.svg"
    svg = urllib.request.urlopen(url, timeout=30).read().decode()
    paths = re.findall(r'<path d="([MmLlHhVvCcSsQqTtAaZz0-9 ,.\-]+)"', svg)
    assert paths, (symbol, svg[:200])
    folder = ASSETS / f"{symbol}.symbolset"
    folder.mkdir(parents=True, exist_ok=True)
    body = "".join(f'   <path class="monochrome-0" d="{scaled(d)}"/>\n' for d in paths)
    svg_text = re.sub(r"[ \t]*<path [^>]*/>\n", "", TEMPLATE)
    svg_text, groups = re.subn(r'(<g id="(?:Ultralight|Regular|Black)-S"[^>]*>\n)', lambda m: m.group(1) + body, svg_text)
    assert groups == 3, groups
    svg_text = svg_text.replace("Keep: split transaction", f"Material Symbols {material} (Apache 2.0) for {symbol}")
    (folder / f"{symbol}.svg").write_text(svg_text)
    (folder / "Contents.json").write_text(json.dumps(
        {"info": {"author": "xcode", "version": 1},
         "symbols": [{"filename": f"{symbol}.svg", "idiom": "universal"}]}, indent=2) + "\n")
    print(symbol, material, len(paths))
