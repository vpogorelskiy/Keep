"""Regenerates the app-icon concept SVGs (KEEP-025 brainstorm), black on white, 256x256.

Run from the repo root:  python3 -I scripts/app-icon/generate_concepts.py
Writes into design/app-icon/concepts/shared-cups-w/ and keep-round1/. The other Wage-era concepts
(round1, round2, handwritten-w) were not kept; their drawing functions stay here unused.
The Teal diamond concepts have their own script, generate_teal_diamond.py.
"""
import math
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "design", "app-icon", "concepts")


def write(folder, name, body, title=None, frame=False):
    # frame: an invisible full-canvas rect, so tools that size by the geometric bbox don't clip stroke caps
    if frame:
        body = '<rect width="256" height="256" fill="none"/>' + body
    os.makedirs(os.path.join(ROOT, folder), exist_ok=True)
    t = f"<title>{title}</title>" if title else ""
    with open(os.path.join(ROOT, folder, name), "w") as f:
        f.write('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">\n'
                f"{t}{body}\n</svg>\n")


def P(p):
    return f"{p[0]:.2f} {p[1]:.2f}"


def cap(x, y1, y2, w):
    """Vertical capsule from y1 to y2 (cap centres), width w."""
    r = w / 2
    return (f"M{x - r:.2f} {y1:.2f}A{r} {r} 0 0 1 {x + r:.2f} {y1:.2f}V{y2:.2f}"
            f"A{r} {r} 0 0 1 {x - r:.2f} {y2:.2f}Z")


def circ(x, y, r):
    return f"M{x - r:.2f} {y:.2f}A{r} {r} 0 0 1 {x + r:.2f} {y:.2f}A{r} {r} 0 0 1 {x - r:.2f} {y:.2f}Z"


def caps(pts, w):
    """Round-capped, round-joined polyline as filled outlines (all subpaths clockwise, nonzero)."""
    h = w / 2
    d = []
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        length = math.hypot(bx - ax, by - ay)
        nx, ny = -(by - ay) / length * h, (bx - ax) / length * h
        q = [(ax + nx, ay + ny), (bx + nx, by + ny), (bx - nx, by - ny), (ax - nx, ay - ny)]
        area = sum(q[i][0] * q[(i + 1) % 4][1] - q[(i + 1) % 4][0] * q[i][1] for i in range(4))
        if area < 0:
            q = q[::-1]
        d.append("M" + "L".join(P(p) for p in q) + "Z")
    d += [circ(x, y, h) for x, y in pts]
    return "".join(d)


def arc_pts(cx, cy, r, a0, a1, n):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)),
             cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def catmull_rom(pts, alpha=0.5):
    """Centripetal Catmull-Rom through pts, as cubic Beziers (open curve)."""
    Q = [pts[0]] + pts + [pts[-1]]
    d = f"M{P(pts[0])}"
    for i in range(1, len(Q) - 2):
        p0, p1, p2, p3 = Q[i - 1], Q[i], Q[i + 1], Q[i + 2]

        def t(a, b):
            return max(math.dist(a, b) ** alpha, 1e-6)

        t01, t12, t23 = t(p0, p1), t(p1, p2), t(p2, p3)
        m1 = [(p2[k] - p1[k] + t12 * ((p1[k] - p0[k]) / t01 - (p2[k] - p0[k]) / (t01 + t12))) / 3 for k in (0, 1)]
        m2 = [(p2[k] - p1[k] + t12 * ((p3[k] - p2[k]) / t23 - (p3[k] - p1[k]) / (t12 + t23))) / 3 for k in (0, 1)]
        if i == 1:
            m1 = [(p2[k] - p1[k]) / 3 for k in (0, 1)]
        if i == len(Q) - 3:
            m2 = [(p2[k] - p1[k]) / 3 for k in (0, 1)]
        d += f"C{P((p1[0] + m1[0], p1[1] + m1[1]))} {P((p2[0] - m2[0], p2[1] - m2[1]))} {P(p2)}"
    return d


def stroke(d, w, cap_="butt"):
    return (f'<path d="{d}" fill="none" stroke="#000" stroke-width="{w}" '
            f'stroke-linecap="{cap_}" stroke-linejoin="round"/>')


# ---------------------------------------------------------------- round 1 (shortlist #1, #3, #2)
def voice_w():
    """Five capsules: vertical slices of a bold round-joined W stroke."""
    def segdist(px, py, ax, ay, bx, by):
        dx, dy = bx - ax, by - ay
        t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
        return math.hypot(px - ax - t * dx, py - ay - t * dy)

    n, w, T, top, bot, mid, x0, x1 = 5, 26, 44, 66, 190, 106, 56, 200
    xs = [x0 + (x1 - x0) * k / 4 for k in range(5)]
    pts = list(zip(xs, [top, bot, mid, bot, top]))
    d = []
    for i in range(n):
        x = x0 + (x1 - x0) * i / (n - 1)
        inside = [y / 4 for y in range(0, 1024)
                  if min(segdist(x, y / 4, *pts[k], *pts[k + 1]) for k in range(4)) <= T / 2]
        y1, y2 = min(inside), max(inside)
        if y2 - y1 < w:
            c = (y1 + y2) / 2
            y1, y2 = c - w / 2, c + w / 2
        d.append(cap(x, y1 + w / 2, y2 - w / 2, w))
    return f'<path d="{"".join(d)}" fill="#000"/>'


def three_circle_core(cs):
    def intersect(c1, c2):
        (x1, y1, r1), (x2, y2, r2) = c1, c2
        d = math.hypot(x2 - x1, y2 - y1)
        a = (r1 * r1 - r2 * r2 + d * d) / (2 * d)
        h = math.sqrt(r1 * r1 - a * a)
        mx, my = x1 + a * (x2 - x1) / d, y1 + a * (y2 - y1) / d
        return [(mx + h * (y2 - y1) / d, my - h * (x2 - x1) / d), (mx - h * (y2 - y1) / d, my + h * (x2 - x1) / d)]

    def inside(p, c):
        return math.hypot(p[0] - c[0], p[1] - c[1]) <= c[2] + 1e-6

    V = {}
    for i, j, k in [(0, 1, 2), (1, 2, 0), (2, 0, 1)]:
        V[(i, j)] = [p for p in intersect(cs[i], cs[j]) if inside(p, cs[k])][0]
    a, b, c = V[(0, 1)], V[(1, 2)], V[(2, 0)]
    r = lambda i: cs[i][2]  # noqa: E731
    return (f"M{P(a)}A{r(1)} {r(1)} 0 0 1 {P(b)}A{r(2)} {r(2)} 0 0 1 {P(c)}"
            f"A{r(0)} {r(0)} 0 0 1 {P(a)}Z")


def shared_core():
    cs = [(108, 114, 56), (148, 114, 56), (128, 152, 42)]
    discs = "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#000" fill-opacity="0.26"/>' for x, y, r in cs)
    return discs + f'<path d="{three_circle_core(cs)}" fill="#000"/>'


DOUBLE_U = ("M41 64A17 17 0 0 1 75 64V148A18 18 0 0 0 111 148V102A17 17 0 0 1 145 102V148"
            "A18 18 0 0 0 181 148V64A17 17 0 0 1 215 64V148A52 52 0 0 1 128 186.46A52 52 0 0 1 41 148Z")


# ---------------------------------------------------------------- round 2 (#5, #6, #9, 9b)
def donut(segs, R=88, g=12, c=6, lift=12, lifted=1, grey="#9a9a9a", cx=128, cy=128):
    r = R - 0.38 * R
    out = []
    for i, (a1, a2) in enumerate(segs):
        am = math.radians((a1 + a2) / 2)
        L = lift if i == lifted else 0
        ox, oy = cx + L * math.cos(am), cy + L * math.sin(am)

        def edge(a, rho, d):
            a = math.radians(a)
            u, n = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
            s = math.sqrt(rho * rho - d * d)
            return (ox + s * u[0] + d * n[0], oy + s * u[1] + d * n[1])

        Ro, ri, d = R - c, r + c, g / 2 + c
        p1, p2, p3, p4 = edge(a1, Ro, d), edge(a2, Ro, -d), edge(a2, ri, -d), edge(a1, ri, d)
        large = 1 if (a2 - a1) > 180 else 0
        path = f"M{P(p1)}A{Ro} {Ro} 0 {large} 1 {P(p2)}L{P(p3)}A{ri} {ri} 0 {large} 0 {P(p4)}Z"
        col = "#000" if i == lifted else grey
        out.append(f'<path d="{path}" fill="{col}" stroke="{col}" stroke-width="{2 * c}" stroke-linejoin="round"/>')
    return "".join(out)


def home_coin():
    house = "M128 64L196 122V190H60V122Z"
    return (f'<path d="{house}M174 140A46 46 0 1 0 82 140A46 46 0 1 0 174 140Z" fill="#000" '
            'fill-rule="evenodd" stroke="#000" stroke-width="24" stroke-linejoin="round"/>')


def w_coins():
    xs = [50 + 156 * k / 4 for k in range(5)]
    pts = list(zip(xs, [62, 168, 92, 168, 62]))
    return f'<path d="{caps(pts, 24)}{circ(xs[1], 168, 28)}{circ(xs[3], 168, 28)}" fill="#000"/>'


def family_w():
    pts = list(zip([54 + 148 * k / 4 for k in range(5)], [110, 192, 140, 192, 110]))
    w = 28
    heads = "".join(circ(pts[i][0], pts[i][1] - w / 2 - 12 - r, r) for i, r in ((0, 21), (2, 18), (4, 21)))
    return f'<path d="{caps(pts, w)}{heads}" fill="#000"/>'


# ---------------------------------------------------------------- handwritten w (from the Penpot sketch)
def hw_arch(a0, a1):
    return arc_pts(128, 124, 78, a0, a1, 16)


HW_LOOP = [(62, 100), (62, 146), (72, 182), (96, 199), (120, 188), (136, 160), (140, 130), (128, 108),
           (110, 104), (96, 116), (94, 142), (108, 168), (130, 188)] + hw_arch(80, -160)
HW_PEAK = [(62, 100), (62, 146), (72, 182), (94, 199), (116, 186), (126, 152), (130, 132), (134, 152),
           (140, 180)] + hw_arch(75, -160)
HW_HOOD = ("M80 108V177.5A26.5 26.5 0 0 0 133.0 177.5V155.5A11 11 0 0 1 155.0 155.5V177.5"
           "A26.5 26.5 0 0 0 208 177.5V114A80 80 0 0 0 128 34A80 80 0 0 0 48 114V160")


# ---------------------------------------------------------------- shared cups W (longlist #2)
def double_u_stroke(w, r, top, mid_top, bot_y):
    """Two U bowls sharing the middle stem, as a round-capped stroke."""
    xl, xm, xr = 128 - 2 * r, 128, 128 + 2 * r
    d = (f"M{xl} {top}V{bot_y}A{r} {r} 0 0 0 {xm} {bot_y}V{mid_top}"
         f"M{xm} {bot_y}A{r} {r} 0 0 0 {xr} {bot_y}V{top}")
    return stroke(d, w, "round")


def double_u_outline(w, r, top, mid_top, bot_y):
    """Same shape as one filled outline: round caps, inner bowls, outer bowls meeting under the middle stem."""
    h = w / 2
    xl, xm, xr = 128 - 2 * r, 128, 128 + 2 * r
    ri, ro = r - h, r + h
    cusp = bot_y + math.sqrt(ro * ro - r * r)
    return (f"M{xl - h} {top}A{h} {h} 0 0 1 {xl + h} {top}V{bot_y}A{ri} {ri} 0 0 0 {xm - h} {bot_y}"
            f"V{mid_top}A{h} {h} 0 0 1 {xm + h} {mid_top}V{bot_y}A{ri} {ri} 0 0 0 {xr - h} {bot_y}"
            f"V{top}A{h} {h} 0 0 1 {xr + h} {top}V{bot_y}A{ro} {ro} 0 0 1 128 {cusp:.2f}"
            f"A{ro} {ro} 0 0 1 {xl - h} {bot_y}Z")


# ---------------------------------------------------------------- Keep round 1 (after the rename to Keep)
def rrect(x, y, w, h, r):
    return (f"M{x + r} {y}H{x + w - r}A{r} {r} 0 0 1 {x + w} {y + r}V{y + h - r}A{r} {r} 0 0 1 {x + w - r} {y + h}"
            f"H{x + r}A{r} {r} 0 0 1 {x} {y + h - r}V{y + r}A{r} {r} 0 0 1 {x + r} {y}Z")


def k_cradle():
    """K whose arms open like '<' around a dot: the letter holds what you keep."""
    T, top, bot, vx, tip = 30, 58, 198, 104, 190
    return (stroke(f"M78 {top}V{bot}", T, "round")
            + stroke(f"M{tip} {top}L{vx} 128L{tip} {bot}", T, "round")
            + '<circle cx="178" cy="128" r="19" fill="#000"/>')


def keep_tower():
    """Castle keep: merlons are bars of differing height (spending columns), arched door as a hole."""
    x0, w, body_top, bottom, mw, r = 66, 124, 120, 204, 32, 12
    gap = (w - 3 * mw) / 2
    d = rrect(x0, body_top, w, bottom - body_top, r)
    d += "".join(rrect(x0 + i * (mw + gap), t, mw, body_top - t + 2 * r, r) for i, t in enumerate((84, 60, 72)))
    door = "M108 204V162A20 20 0 0 1 148 162V204Z"
    return f'<path d="{d}" fill="#000"/><path d="{door}" fill="#fff"/>'


def held_dot():
    """Two cupped hands (arcs meeting at the bottom) around one dot."""
    T, R, cx, cy = 26, 70, 128, 128
    left = arc_pts(cx, cy, R, 96, 192, 12)
    right = arc_pts(cx, cy, R, 84, -12, 12)
    return (stroke("M" + "L".join(P(p) for p in left), T, "round")
            + stroke("M" + "L".join(P(p) for p in right), T, "round")
            + '<circle cx="128" cy="132" r="30" fill="#000"/>')


def bookmark_k():
    """A stem plus a ribbon tail with a swallowtail notch: the notch makes the K's arms."""
    x0, y0, h, r, sw, slit, x1, vx = 70, 53, 150, 14, 44, 12, 186, 140
    tx = x0 + sw + slit
    d = rrect(x0, y0, sw, h, r)
    d += (f"M{tx} {y0 + r}A{r} {r} 0 0 1 {tx + r} {y0}H{x1}L{vx} {y0 + h / 2}L{x1} {y0 + h}"
          f"H{tx + r}A{r} {r} 0 0 1 {tx} {y0 + h - r}Z")
    return f'<path d="{d}" fill="#000" stroke="#000" stroke-width="10" stroke-linejoin="round"/>'


def main():
    # Shared cups W: the round-1 variants plus the outlined master.
    variants = {
        "cups-v1-even.svg": (30, 32, 74, 74, 148),        # all three stems the same height ("uu")
        "cups-v2-low-middle.svg": (32, 32, 70, 104, 150),  # lower shared stem: reads as W
        "cups-v3-heavy.svg": (36, 36, 76, 120, 144),
        "cups-v4-lowest-middle.svg": (32, 32, 70, 112, 150),
        "cups-v5-light-wide.svg": (28, 34, 72, 104, 146),
    }
    for name, args in variants.items():
        write("shared-cups-w", name, double_u_stroke(*args), "Wage — Shared cups W")
    write("shared-cups-w", "cups-master.svg", f'<path d="{double_u_outline(34, 35, 64, 102, 148)}" fill="#000"/>',
          "Wage — Shared cups W")

    write("keep-round1", "concept-1-k-cradle.svg", k_cradle(), frame=True, title="Keep — K-cradle")
    write("keep-round1", "concept-2-the-keep.svg", keep_tower(), frame=True, title="Keep — The keep")
    write("keep-round1", "concept-3-held-dot.svg", held_dot(), frame=True, title="Keep — Held dot")
    write("keep-round1", "concept-7-bookmark-k.svg", bookmark_k(), frame=True, title="Keep — Bookmark K")


if __name__ == "__main__":
    main()
