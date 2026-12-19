"""Write the K as three SVG layers for Icon Composer (iOS 26 Liquid Glass).

The geometry is a redraw of `design/app-icon/source/keep-k-fold.png`: 45° edges as straight lines,
corners and the fold's curved edge fitted as Bézier curves (about 1 px from the artwork at 1024).
Every layer is a full 1024×1024 canvas, so the layers line up when imported. Output goes to
`design/app-icon/layers/`:

    layers/k-stem.svg   bottom: the upright
    layers/k-leg.svg    middle: the lower diagonal; its top end hides under the fold
    layers/k-fold.svg   top: the mint sheet folding over the stem
    layers/k-composite.svg  all three on the cream background, to compare with the PNG

The background is not a layer: set it as the icon's fill in Icon Composer (#FAF7F1 in light).

The shipped icon is `ios/Keep/AppIcon.icon`; after regenerating, re-import the changed layers there
in Icon Composer.

Run from the repo root:
    python3 -I scripts/app-icon/make_layers.py
"""

from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "design" / "app-icon" / "layers"
BACKGROUND = "#FAF7F1"
S2 = 2 ** 0.5 / 2  # cos 45°

TOP, BOTTOM = 180, 842  # cap height and baseline
STEM_L, STEM_R = 156, 387  # stem edges
FOLD_UP = 808  # fold's upper-left edge: x + y = 808
FOLD_DN = 1119  # fold's lower-right edge: x + y = 1119
LEG_UP = 111  # leg's upper-right edge: x - y = 111
LEG_DN = -238  # leg's lower-left edge: x - y = -238
LEG_CUT = 880  # leg's hidden top end, under the fold: x + y = 880


def f(*values: float) -> str:
    return " ".join(f"{v:.1f}".rstrip("0").rstrip(".") for v in values)


def stem() -> str:
    return (
        f"M{f(STEM_L, 369.1)}"
        f"C{f(STEM_L, 251.5, 304.9, TOP, 326.2, TOP)}"  # sloped top-left shoulder
        f"C{f(STEM_R, TOP, STEM_R, 228, STEM_R, 248.3)}"  # top-right corner
        f"L{f(STEM_R, BOTTOM - 105)}"
        f"A{f(105, 105)} 0 0 1 {f(STEM_R - 105, BOTTOM)}"
        f"L{f(STEM_L + 70, BOTTOM)}"
        f"A{f(70, 70)} 0 0 1 {f(STEM_L, BOTTOM - 70)}Z"
    )


def leg() -> str:
    top_l = (STEM_R, LEG_CUT - STEM_R)  # on the stem's right edge
    top_r = ((LEG_CUT + LEG_UP) / 2, (LEG_CUT - LEG_UP) / 2)
    corner = (844.8, 844.8 - LEG_UP)  # start of the bottom-right corner
    foot = 802.6  # end of that corner on the baseline
    bl_vertex = BOTTOM + LEG_DN  # x where the lower-left edge meets the baseline
    t = 70 * (2 ** 0.5 - 1)  # tangent length of the r=70 fillet at a 135° corner
    return (
        f"M{f(*top_l)}L{f(*top_r)}L{f(*corner)}"
        f"C{f(corner[0] + 33.4 * S2, corner[1] + 33.4 * S2, foot + 90.9, BOTTOM, foot, BOTTOM)}"
        f"L{f(bl_vertex + t, BOTTOM)}"
        f"A{f(70, 70)} 0 0 1 {f(bl_vertex - t * S2, BOTTOM - t * S2)}"
        f"L{f(STEM_R, STEM_R - LEG_DN)}Z"
    )


def fold() -> str:
    tl_vertex = FOLD_UP - TOP  # x where the upper-left edge meets the top
    t = 100 * (2 ** 0.5 - 1)  # r=100 fillet at the 135° top-left corner
    tr_end = (842.6, FOLD_DN - 842.6)
    q0 = (662.7, FOLD_DN - 662.7)  # where the lower edge leaves the 45° line
    tail_up = (197.0, FOLD_UP - 197.0)
    return (
        f"M{f(tl_vertex - t * S2, TOP + t * S2)}"
        f"A{f(100, 100)} 0 0 1 {f(tl_vertex + t, TOP)}"
        f"L{f(826.1, TOP)}"
        f"C{f(886.5, TOP, tr_end[0] + 32.8 * S2, tr_end[1] - 32.8 * S2, *tr_end)}"  # top-right corner
        f"L{f(*q0)}"
        f"C{f(q0[0] - 65.4 * S2, q0[1] + 65.4 * S2, 531.7, 472.3, 463.7, 494.8)}"  # under-edge
        f"C{f(367.9, 526.6, 208.5, 637.1, STEM_L, 728.5)}"  # sweeping into the tail
        f"L{f(STEM_L, 693.9)}"
        f"C{f(STEM_L, 664, tail_up[0] - 23 * S2, tail_up[1] + 23 * S2, *tail_up)}Z"
    )


GRADIENTS = {
    "stem": ('x1="0" y1="180" x2="0" y2="842"',
             [(0, "#167F71"), (0.55, "#0F7064"), (1, "#1F8875")]),
    "leg": ('x1="430" y1="560" x2="830" y2="820"',
            [(0, "#0B5C52"), (0.45, "#127266"), (1, "#1B8775")]),
    "fold": ('x1="170" y1="700" x2="850" y2="190"',
             [(0, "#2E917A"), (0.22, "#49A485"), (0.58, "#76BE9A"), (0.93, "#A4D9B5")]),
}
PATHS = {"stem": stem, "leg": leg, "fold": fold}


def shape(name: str) -> str:
    coords, stops = GRADIENTS[name]
    stop_tags = "".join(f'<stop offset="{o}" stop-color="{c}"/>' for o, c in stops)
    return (f'<linearGradient id="{name}-fill" gradientUnits="userSpaceOnUse" {coords}>{stop_tags}'
            f'</linearGradient><path d="{PATHS[name]()}" fill="url(#{name}-fill)"/>')


def svg(title: str, body: str) -> str:
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">'
            f"<title>{title}</title>{body}</svg>\n")


def main() -> None:
    OUT.mkdir(exist_ok=True)
    for name in PATHS:
        (OUT / f"k-{name}.svg").write_text(svg(f"Keep icon — {name}", shape(name)))
    body = f'<rect width="1024" height="1024" fill="{BACKGROUND}"/>' + "".join(shape(n) for n in PATHS)
    (OUT / "k-composite.svg").write_text(svg("Keep icon — composite", body))
    print("wrote", ", ".join(sorted(p.name for p in OUT.glob("*.svg"))))


if __name__ == "__main__":
    main()
