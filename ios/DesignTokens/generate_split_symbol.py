"""Builds the custom "split" SF Symbol: a stem that forks into two parallel arrows.

One closed contour with identical topology in every weight, so Xcode can interpolate between the
Ultralight, Regular and Black masters. Geometry is designed in 64pt medium-scale units (the size
the SF Symbols exports use) and converted to the template's 100pt small-scale space.

Usage (the template skeleton comes from the SF Symbols app; leave it out to write only the other files):
    python3 -I ios/DesignTokens/generate_split_symbol.py <out-dir> \
        ["/Applications/SF Symbols.app/Contents/Resources/badge.plus.svg"]
Copy <out-dir>/custom.arrow.split.svg into
shared/Packages/Core/Assets/Sources/Assets/Resources/Symbols.xcassets/custom.arrow.split.symbolset.
The arrow.split.horizontal.*.svg files are 64pt previews for Penpot. split.svg is the Regular drawing on
the 256 grid of the shared glyph set: copy it to design/icons/custom/regular/split.svg (KEEP-115).
"""
import math, re, sys

MID_Y, START_X, FORK_X, PARALLEL_X = 30.0, 8.0, 22.0, 46.0
CTRL_OUT, CTRL_IN = 14.0, 12.0
SEGMENTS = 4

# Stroke widths measured from arrow.triangle.branch; head sizes scaled from its arrowheads.
WEIGHTS = {
    "Ultralight": dict(stroke=1.50, head_base=15.8, head_depth=13.1, corner=1.0, spread=16.0, tip=66.0),
    "Regular":    dict(stroke=5.35, head_base=20.0, head_depth=16.5, corner=2.0, spread=16.5, tip=67.0),
    "Black":      dict(stroke=9.60, head_base=28.7, head_depth=23.7, corner=3.0, spread=17.5, tip=70.0),
}

def lerp(a, b, t): return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
def add(a, b): return (a[0] + b[0], a[1] + b[1])
def sub(a, b): return (a[0] - b[0], a[1] - b[1])
def mul(a, k): return (a[0] * k, a[1] * k)
def norm(a):
    l = math.hypot(*a)
    return (a[0] / l, a[1] / l)

def bez(p, t):
    a, b, c = lerp(p[0], p[1], t), lerp(p[1], p[2], t), lerp(p[2], p[3], t)
    d, e = lerp(a, b, t), lerp(b, c, t)
    return lerp(d, e, t)

def split(p, t):
    a, b, c = lerp(p[0], p[1], t), lerp(p[1], p[2], t), lerp(p[2], p[3], t)
    d, e = lerp(a, b, t), lerp(b, c, t)
    m = lerp(d, e, t)
    return [p[0], a, d, m], [m, e, c, p[3]]

def segment(p, t0, t1):
    _, right = split(p, t0)
    left, _ = split(right, (t1 - t0) / (1 - t0))
    return left

def tangent(p, t):
    eps = 1e-4
    return norm(sub(bez(p, min(t + eps, 1)), bez(p, max(t - eps, 0))))

def normal_up(t_vec):  # perpendicular pointing "up" (smaller y) for rightward travel
    return (t_vec[1], -t_vec[0])

def intersect(p, d, q, e):
    den = d[0] * e[1] - d[1] * e[0]
    if abs(den) < 1e-9:
        return None
    s = ((q[0] - p[0]) * e[1] - (q[1] - p[1]) * e[0]) / den
    return add(p, mul(d, s))

def offset_segment(q, h):
    """Tiller-Hanson offset of one cubic by h along normal_up."""
    legs = [(q[0], q[1]), (q[1], q[2]), (q[2], q[3])]
    lines = []
    for a, b in legs:
        dvec = sub(b, a)
        if math.hypot(*dvec) < 1e-9:
            dvec = sub(q[3], q[0])
        n = normal_up(norm(dvec))
        lines.append((add(a, mul(n, h)), norm(dvec), add(b, mul(n, h))))
    p0, p3 = lines[0][0], lines[2][2]
    p1 = intersect(lines[0][0], lines[0][1], lines[1][0], lines[1][1]) or lines[0][2]
    p2 = intersect(lines[1][2], lines[1][1], lines[2][0], lines[2][1]) or lines[2][0]
    return [p0, p1, p2, p3]

def offset_curve(p, t0, t1, h):
    ts = [t0 + (t1 - t0) * i / SEGMENTS for i in range(SEGMENTS + 1)]
    return [offset_segment(segment(p, a, b), h) for a, b in zip(ts, ts[1:])]

def reverse(segs):
    return [[s[3], s[2], s[1], s[0]] for s in reversed(segs)]

def mirror(segs):
    return [[(x, 2 * MID_Y - y) for x, y in s] for s in segs]

def corner(prev, p, nxt, d):
    a = add(p, mul(norm(sub(prev, p)), d))
    b = add(p, mul(norm(sub(nxt, p)), d))
    k = 0.55
    return a, add(a, mul(sub(p, a), k)), add(b, mul(sub(p, b), k)), b

def contour(w):
    h = w["stroke"] / 2
    y_up = MID_Y - w["spread"]
    curve = [(FORK_X, MID_Y), (FORK_X + CTRL_OUT, MID_Y), (PARALLEL_X - CTRL_IN, y_up), (PARALLEL_X, y_up)]
    base_x = w["tip"] - w["head_depth"]

    # Crotch: where the inner edge of the upper branch crosses the centre line.
    lo, hi = 0.0, 1.0
    for _ in range(60):
        mid = (lo + hi) / 2
        y = sub(bez(curve, mid), mul(normal_up(tangent(curve, mid)), h))[1]
        lo, hi = (mid, hi) if y > MID_Y else (lo, mid)
    t_c = (lo + hi) / 2

    cmds = []
    def M(p): cmds.append(("M", [p]))
    def L(p): cmds.append(("L", [p]))
    def C(a, b, c): cmds.append(("C", [a, b, c]))

    def head(y, down):
        """From the shaft's upper edge at the base, around the head, to the shaft's lower edge."""
        b1, tip, b2 = (base_x, y - w["head_base"] / 2), (w["tip"], y), (base_x, y + w["head_base"] / 2)
        r = w["corner"]
        c1 = corner((base_x, y), b1, tip, r * 1.3)
        c2 = corner(b1, tip, b2, r * 1.9)
        c3 = corner(tip, b2, (base_x, y), r * 1.3)
        for c in (c1, c2, c3):
            L(c[0]); C(c[1], c[2], c[3])
        L((base_x, y + h))

    # Stem top edge → upper outer edge → upper head
    M((START_X + h, MID_Y - h))
    L((FORK_X, MID_Y - h))
    for s in offset_curve(curve, 0, 1, h):
        C(s[1], s[2], s[3])
    L((base_x, y_up - h))
    head(y_up, False)
    # Upper inner edge back to the crotch
    L((PARALLEL_X, y_up + h))
    inner = offset_curve(curve, t_c, 1, -h)
    for s in reverse(inner):
        C(s[1], s[2], s[3])
    # Lower inner edge out to the lower head
    for s in mirror(inner):
        C(s[1], s[2], s[3])
    y_low = MID_Y + w["spread"]
    L((base_x, y_low - h))
    head(y_low, True)
    # Lower outer edge back to the stem, then the round cap
    L((PARALLEL_X, y_low + h))
    for s in reverse(mirror(offset_curve(curve, 0, 1, h))):
        C(s[1], s[2], s[3])
    L((START_X + h, MID_Y + h))
    k = 0.5523 * h
    C((START_X + h - k, MID_Y + h), (START_X, MID_Y + k), (START_X, MID_Y))
    C((START_X, MID_Y - k), (START_X + h - k, MID_Y - h), (START_X + h, MID_Y - h))
    return cmds

def to_d(cmds, fx):
    out = []
    for c, pts in cmds:
        out.append(c + " " + " ".join("%.4f %.4f" % fx(p) for p in pts))
    return " ".join(out) + " Z"

def bounds(cmds):
    xs = [p[0] for _, pts in cmds for p in pts]
    ys = [p[1] for _, pts in cmds for p in pts]
    return min(xs), max(xs), min(ys), max(ys)

def interpolate(a, b, t):
    return [(ca, [lerp(pa, pb, t) for pa, pb in zip(qa, qb)]) for (ca, qa), (_, qb) in zip(a, b)]

if __name__ == "__main__":
    out_dir = sys.argv[1]
    base_template = sys.argv[2] if len(sys.argv) > 2 else None
    shapes = {name: contour(w) for name, w in WEIGHTS.items()}
    sig = [[c for c, _ in s] for s in shapes.values()]
    assert all(s == sig[0] for s in sig), "weights must share one topology"

    # 64pt medium-scale SVGs for Penpot: Regular, and Semibold interpolated like SF (≈0.32 toward Black).
    previews = {"regular": shapes["Regular"], "semibold": interpolate(shapes["Regular"], shapes["Black"], 0.32)}
    for name, cmds in previews.items():
        x0, x1, y0, y1 = bounds(cmds)
        open(f"{out_dir}/arrow.split.horizontal.{name}.svg", "w").write(
            f'<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" width="75pt" height="60pt" viewBox="0 0 75 60">\n'
            f'<path fill="#000000" d="{to_d(cmds, lambda p: p)}"/>\n</svg>\n')

    # The shared glyph set (design/icons) uses Phosphor's 256 grid, where the box is 32/28 of the point
    # size (BOX_PER_POINT in scripts/icons/generate_ios.py): 73.14 units at 64 pt, centred on (128, 128).
    k = 256 / (64 * 32 / 28)
    x0, x1, _, _ = bounds(shapes["Regular"])
    grid = lambda p: ((p[0] - (x0 + x1) / 2) * k + 128, (p[1] - MID_Y) * k + 128)
    open(f"{out_dir}/split.svg", "w").write(
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" fill="currentColor">'
        f'<path d="{to_d(shapes["Regular"], grid)}"/></svg>\n')

    if base_template is None:
        print("ok (previews and split.svg only)", len(sig[0]), "commands per weight")
        sys.exit(0)

    # Template: 100pt, small scale (0.79 of medium), centred on half the cap height, 10pt side bearings.
    scale = 100 / 64 * 0.79
    half_cap = 70.459 / 2
    bearing = 10.0
    columns = {"Ultralight": 559.711, "Regular": 1449.84, "Black": 2933.4}
    margins, groups = [], []
    for name, cmds in shapes.items():
        x0, x1, _, _ = bounds(cmds)
        width = (x1 - x0) * scale + 2 * bearing
        left = columns[name] - width / 2
        fx = lambda p, x0=x0: ((p[0] - x0) * scale + bearing, (p[1] - MID_Y) * scale - half_cap)
        style = "fill:none;stroke:#00AEEF;stroke-width:0.5;opacity:1.0;"
        margins.append(f'  <line id="left-margin-{name}-S" style="{style}" x1="{left:.3f}" x2="{left:.3f}" y1="600.785" y2="720.121"/>')
        margins.append(f'  <line id="right-margin-{name}-S" style="{style}" x1="{left + width:.3f}" x2="{left + width:.3f}" y1="600.785" y2="720.121"/>')
        groups.append(f'  <g id="{name}-S" transform="matrix(1 0 0 1 {left:.3f} 696)">\n'
                      f'   <path class="monochrome-0 multicolor-0:tintColor hierarchical-0:primary SFSymbolsPreview000000" d="{to_d(cmds, fx)}"/>\n  </g>')

    t = open(base_template).read()
    t = re.sub(r"<style>.*?</style>", "<style>.monochrome-0 {fill:#000000}\n\n.multicolor-0:tintColor {fill:#007AFF}\n\n"
               ".hierarchical-0:primary {fill:#212121}\n\n.SFSymbolsPreview000000 {fill:#000000;opacity:1.0}\n</style>", t, flags=re.S)
    t = t.replace("Generated from badge.plus", "Keep: split transaction")
    t = re.sub(r'\s*<line id="(left|right)-margin-[^>]*/>', "", t)
    t = t.replace(" </g>\n <g id=\"Symbols\">", "\n".join(margins) + "\n </g>\n <g id=\"Symbols\">", 1)
    t = re.sub(r'<g id="Symbols">.*</g>\s*</svg>', '<g id="Symbols">\n' + "\n".join(groups) + "\n </g>\n</svg>", t, flags=re.S)
    open(f"{out_dir}/custom.arrow.split.svg", "w").write(t)
    print("ok", len(sig[0]), "commands per weight")
