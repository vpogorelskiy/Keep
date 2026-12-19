#!/usr/bin/env python3
"""
Draw Keep's own payment card icons: card-black, -green, -purple, -red, -teal and -yellow.

They are original drawings (not recoloured icons8 artwork): a card with ISO/IEC 7810 ID-1 proportions, a chip
and a card number line, on the icons8 48-unit grid so they sit with the rest of the catalogue. Only the colours
differ between them.

Output: scripts/icon_manual/card-<colour>.svg (or into the directory given), 48 x 48 pt. Copy each into its
imageset in ColorfulIcons.xcassets as a single vector image (the icons are `"manual": true` in
icon_catalogue_source.json, and their imagesets are tracked in git); Xcode renders it at every scale.

Usage (from repo root, no dependencies):
  python3 -I scripts/make_card_icons.py [output-dir]
"""

from __future__ import annotations

import os
import sys
from typing import List, Tuple

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTPUT_DIR = os.path.join(REPO_ROOT, "scripts", "icon_manual")

# Card geometry in millimetres: an ISO/IEC 7810 ID-1 card. The chip (an EMV contact plate, 11.4 x 9 mm) and
# the number line (3 mm) are drawn DETAIL_SCALE times their real size so they still read at list-row size, and the
# corners are twice the real 3.18 mm radius, softer like the catalogue's other icons.
CARD_W, CARD_H, CARD_R = 85.60, 53.98, 3.18 * 2
DETAIL_SCALE = 1.6
CHIP_W, CHIP_H, CHIP_R = 11.4 * DETAIL_SCALE, 9.0 * DETAIL_SCALE, 1.0 * DETAIL_SCALE
SIDE_INSET = 8.0  # chip and number line from the left edge, number line from the right edge
GROUPS, GROUP_GAP, NUMBER_GAP = 4, 4.0, 3.0  # NUMBER_GAP: below the chip
NUMBER_H, NUMBER_R = 3.0 * DETAIL_SCALE, 0.6 * DETAIL_SCALE

GRID, CARD_UNITS = 48.0, 46.0  # icons8 canvas, and the card width on it (fills it like icons8's fuller shapes)

CHIP, NUMBER = "#D7A86E", "#E0E0E0"
VARIANTS = {
    # Charcoal rather than near-black: #212121 vanished on the dark-mode surfaces (#1C1C1E, #2C2C2E).
    "black": {"body": "#4A4A4A"},
    "green": {"body": "#096E0F"},
    "purple": {"body": "#66066A"},
    "red": {"body": "#AF1818"},
    "teal": {"body": "#0F766E"},  # the app's brand accent (palette.teal.700, design/DESIGN_TOKENS.md)
    # Light chip and number would vanish on yellow: darker shades of the same colours.
    "yellow": {"body": "#EEEB00", "chip": "#A8773A", "number": "#9E9E9E"},
}

Rect = Tuple[float, float, float, float, float, str]  # x, y, width, height, corner radius (grid units), fill


def shapes(colours: dict) -> List[Rect]:
    k = CARD_UNITS / CARD_W
    x0, y0 = (GRID - CARD_UNITS) / 2, (GRID - CARD_H * k) / 2

    def rect(x, y, w, h, r, fill) -> Rect:  # millimetres on the card → grid units
        return (x0 + x * k, y0 + y * k, w * k, h * k, r * k, fill)

    chip_y = (CARD_H - CHIP_H) / 2
    number_y = chip_y + CHIP_H + NUMBER_GAP
    group_w = (CARD_W - 2 * SIDE_INSET - (GROUPS - 1) * GROUP_GAP) / GROUPS
    return [
        rect(0, 0, CARD_W, CARD_H, CARD_R, colours["body"]),
        rect(SIDE_INSET, chip_y, CHIP_W, CHIP_H, CHIP_R, colours.get("chip", CHIP)),
        *(
            rect(SIDE_INSET + i * (group_w + GROUP_GAP), number_y, group_w, NUMBER_H, NUMBER_R,
                 colours.get("number", NUMBER))
            for i in range(GROUPS)
        ),
    ]


def svg(rects: List[Rect]) -> str:
    def f(v: float) -> str:
        return f"{v:.2f}".rstrip("0").rstrip(".")

    size = f(GRID)
    lines = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">']
    for x, y, w, h, r, fill in rects:
        lines.append(f'  <rect x="{f(x)}" y="{f(y)}" width="{f(w)}" height="{f(h)}" rx="{f(r)}" fill="{fill}"/>')
    lines.append("</svg>")
    return "\n".join(lines) + "\n"


def main(argv: List[str]) -> int:
    output_dir = os.path.abspath(argv[1]) if len(argv) > 1 else OUTPUT_DIR
    os.makedirs(output_dir, exist_ok=True)
    for name, colours in VARIANTS.items():
        icon_id = f"card-{name}"
        with open(os.path.join(output_dir, f"{icon_id}.svg"), "w", encoding="utf-8") as f:
            f.write(svg(shapes(colours)))
        print(f"  {icon_id}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
