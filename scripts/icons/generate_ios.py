"""Generate the iOS glyph asset catalog from design/icons/icons.json and the vendored Phosphor SVGs.

Every glyph weight becomes one asset named `glyph.<id>` (regular), `glyph.<id>.bold` or `glyph.<id>.fill`.
Glyphs with an `ios.system` override (Apple-only features such as Face ID) are skipped: iOS draws the
SF Symbol for them. So are glyphs with `ios.symbol` (Keep's own drawings that already ship as custom
symbols with real weight masters, such as `custom.arrow.split`).

Two output formats (KEEP-115 compares them):
  imageset   Template-rendered SVG image sets (vector data kept). They draw at a fixed 24 pt unless the
             caller sizes them; they don't follow Dynamic Type or the font weight by themselves.
  symbolset  Custom SF Symbol templates. They scale with the font like SF Symbols (Dynamic Type,
             text-style sizes, baseline alignment, imageScale). Phosphor's thin/regular/bold drawings
             aren't point-compatible, so Xcode can't interpolate weights: each template repeats one
             drawing in its Ultralight/Regular/Black masters and the weight comes from the asset name.

Usage:
    python3 -I scripts/icons/generate_ios.py --format symbolset --out <dir>/Glyphs.xcassets
Options: --manifest (default design/icons/icons.json), --template (symbolset skeleton, default the
repo's custom.arrow.split template). The output folder is replaced only after every glyph converted.
"""
import argparse, json, math, os, re, shutil, sys, tempfile

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
DEFAULT_MANIFEST = os.path.join(REPO, "design", "icons", "icons.json")
DEFAULT_TEMPLATE = os.path.join(REPO, "shared", "Packages", "Core", "Assets", "Sources", "Assets", "Resources",
                                "Symbols.xcassets", "custom.arrow.split.symbolset", "custom.arrow.split.svg")
WEIGHTS = ("regular", "bold", "fill")
GRID = 256.0
# Phosphor's 256 grid keeps a 16-unit margin, so a Phosphor icon matches an SF Symbol optically when its
# box is 32/28 of the symbol's point size (measured side by side in Penpot, KEEP-115).
BOX_PER_POINT = 32.0 / 28.0
# Template geometry (SF Symbols template v3, small scale at 100 pt; see generate_split_symbol.py).
SMALL_SCALE = 0.79
HALF_CAP = 70.459 / 2
BASELINE_S = 696.0
COLUMNS = {"Ultralight": 559.711, "Regular": 1449.84, "Black": 2933.4}
PATH_CLASS = "monochrome-0 multicolor-0:tintColor hierarchical-0:primary SFSymbolsPreview000000"


class GlyphError(Exception):
    pass


def shown(path):
    """A path relative to the repo when it's inside it, else as given."""
    rel = os.path.relpath(os.path.abspath(path), REPO)
    return path if rel.startswith("..") else rel


def asset_name(glyph_id, weight):
    return f"glyph.{glyph_id}" + ("" if weight == "regular" else f".{weight}")


def glyph_source(glyph):
    """("Phosphor", name) for a Phosphor glyph, ("Keep", name) for one of Keep's own drawings."""
    if ("phosphor" in glyph) == ("custom" in glyph):
        raise GlyphError(f"{glyph['id']}: needs exactly one of `phosphor` and `custom`")
    return ("Phosphor", glyph["phosphor"]) if "phosphor" in glyph else ("Keep", glyph["custom"])


def load_manifest(path, platform="ios"):
    """(id, weight, svg path, source) for every glyph weight, validated. On iOS, glyphs that draw a
    system or existing custom symbol (`ios.system`, `ios.symbol`) are skipped."""
    with open(path) as f:
        manifest = json.load(f)
    base = os.path.dirname(path)
    dirs = {"Phosphor": os.path.join(base, manifest["source"]["svgDir"]),
            "Keep": os.path.join(base, manifest["custom"]["svgDir"])}
    seen, jobs = set(), []
    for g in manifest["glyphs"]:
        gid = g["id"]
        if gid in seen:
            raise GlyphError(f"duplicate glyph id {gid}")
        seen.add(gid)
        source, name = glyph_source(g)
        for w in g["weights"]:
            if w not in WEIGHTS:
                raise GlyphError(f"{gid}: unknown weight {w}")
            src = os.path.join(dirs[source], w, name + ".svg")
            if not os.path.isfile(src):
                raise GlyphError(f"{gid}: missing {shown(src)}")
            ios = g.get("ios", {})
            if platform == "ios" and (ios.get("system") or ios.get("symbol")):
                continue
            jobs.append((gid, w, src, source))
    return jobs


def read_paths(svg_file):
    with open(svg_file) as f:
        text = f.read()
    if 'viewBox="0 0 256 256"' not in text:
        raise GlyphError(f"{svg_file}: expected a 256 viewBox")
    paths = re.findall(r'<path d="([^"]+)"', text)
    if not paths or re.search(r"<(rect|circle|ellipse|line|polyline|polygon)\b", text):
        raise GlyphError(f"{svg_file}: expected only <path> elements")
    return paths


# --- Path data: parse, make absolute, convert to M/L/C/Z, transform -------------------------------

TOKEN = re.compile(r"[MmLlHhVvCcSsQqTtAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?")
ARGS = {"M": 2, "L": 2, "H": 1, "V": 1, "C": 6, "S": 4, "Q": 4, "T": 2, "A": 7, "Z": 0}


def parse(d):
    tokens = TOKEN.findall(d)
    out, i, cmd = [], 0, None
    while i < len(tokens):
        if tokens[i].isalpha():
            cmd = tokens[i]
            i += 1
            if cmd in "Zz":
                out.append((cmd, []))
                continue
        if cmd is None:
            raise GlyphError(f"path data starts without a command: {d[:30]}")
        n = ARGS[cmd.upper()]
        if n == 0 or i + n > len(tokens):
            raise GlyphError(f"bad path data near {' '.join(tokens[i:i + 8])}")
        out.append((cmd, [float(t) for t in tokens[i:i + n]]))
        i += n
        if cmd == "M":
            cmd = "L"
        elif cmd == "m":
            cmd = "l"
    return out


def arc_to_cubics(p0, rx, ry, phi, large, sweep, p1):
    """SVG endpoint arc → cubic Béziers (W3C SVG implementation notes, F.6)."""
    if p0 == p1:
        return []
    if rx == 0 or ry == 0:
        return [(p0, p1, p1)]
    rx, ry = abs(rx), abs(ry)
    c, s = math.cos(math.radians(phi)), math.sin(math.radians(phi))
    dx, dy = (p0[0] - p1[0]) / 2, (p0[1] - p1[1]) / 2
    x1p, y1p = c * dx + s * dy, -s * dx + c * dy
    lam = (x1p / rx) ** 2 + (y1p / ry) ** 2
    if lam > 1:
        rx, ry = rx * math.sqrt(lam), ry * math.sqrt(lam)
    num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p
    den = rx * rx * y1p * y1p + ry * ry * x1p * x1p
    coef = math.sqrt(max(0.0, num / den)) * (-1 if large == sweep else 1)
    cxp, cyp = coef * rx * y1p / ry, -coef * ry * x1p / rx
    cx = c * cxp - s * cyp + (p0[0] + p1[0]) / 2
    cy = s * cxp + c * cyp + (p0[1] + p1[1]) / 2

    def angle(u, v):
        a = math.atan2(u[0] * v[1] - u[1] * v[0], u[0] * v[0] + u[1] * v[1])
        return a

    t1 = angle((1, 0), ((x1p - cxp) / rx, (y1p - cyp) / ry))
    dt = angle(((x1p - cxp) / rx, (y1p - cyp) / ry), ((-x1p - cxp) / rx, (-y1p - cyp) / ry))
    if not sweep and dt > 0:
        dt -= 2 * math.pi
    elif sweep and dt < 0:
        dt += 2 * math.pi
    segs = max(1, math.ceil(abs(dt) / (math.pi / 2) - 1e-9))
    step = dt / segs
    k = 4 / 3 * math.tan(step / 4)

    def point(t):
        x, y = rx * math.cos(t), ry * math.sin(t)
        return (c * x - s * y + cx, s * x + c * y + cy)

    def deriv(t):
        x, y = -rx * math.sin(t), ry * math.cos(t)
        return (c * x - s * y, s * x + c * y)

    out, t = [], t1
    for _ in range(segs):
        a, b = point(t), point(t + step)
        da, db = deriv(t), deriv(t + step)
        out.append(((a[0] + k * da[0], a[1] + k * da[1]), (b[0] - k * db[0], b[1] - k * db[1]), b))
        t += step
    out[-1] = (out[-1][0], out[-1][1], p1)
    return out


def to_absolute_cubic(d):
    """Return [(cmd, points)] with cmd in M/L/C/Z and absolute points."""
    out = []
    cur = start = (0.0, 0.0)
    prev_c2 = prev_q = None
    for cmd, a in parse(d):
        rel = cmd.islower()
        C = cmd.upper()
        ox, oy = cur if rel else (0.0, 0.0)
        if C == "M":
            cur = start = (a[0] + ox, a[1] + oy)
            out.append(("M", [cur]))
            prev_c2 = prev_q = None
        elif C == "L":
            cur = (a[0] + ox, a[1] + oy)
            out.append(("L", [cur]))
            prev_c2 = prev_q = None
        elif C == "H":
            cur = (a[0] + ox, cur[1])
            out.append(("L", [cur]))
            prev_c2 = prev_q = None
        elif C == "V":
            cur = (cur[0], a[0] + (cur[1] if rel else 0.0))
            out.append(("L", [cur]))
            prev_c2 = prev_q = None
        elif C == "C":
            p1, p2, p = (a[0] + ox, a[1] + oy), (a[2] + ox, a[3] + oy), (a[4] + ox, a[5] + oy)
            out.append(("C", [p1, p2, p]))
            cur, prev_c2, prev_q = p, p2, None
        elif C == "S":
            p1 = (2 * cur[0] - prev_c2[0], 2 * cur[1] - prev_c2[1]) if prev_c2 else cur
            p2, p = (a[0] + ox, a[1] + oy), (a[2] + ox, a[3] + oy)
            out.append(("C", [p1, p2, p]))
            cur, prev_c2, prev_q = p, p2, None
        elif C in "QT":
            if C == "Q":
                q, p = (a[0] + ox, a[1] + oy), (a[2] + ox, a[3] + oy)
            else:
                q = (2 * cur[0] - prev_q[0], 2 * cur[1] - prev_q[1]) if prev_q else cur
                p = (a[0] + ox, a[1] + oy)
            p1 = (cur[0] + 2 / 3 * (q[0] - cur[0]), cur[1] + 2 / 3 * (q[1] - cur[1]))
            p2 = (p[0] + 2 / 3 * (q[0] - p[0]), p[1] + 2 / 3 * (q[1] - p[1]))
            out.append(("C", [p1, p2, p]))
            cur, prev_c2, prev_q = p, None, q
        elif C == "A":
            p = (a[5] + ox, a[6] + oy)
            for c1, c2, e in arc_to_cubics(cur, a[0], a[1], a[2], int(a[3]), int(a[4]), p):
                out.append(("C", [c1, c2, e]))
            cur, prev_c2, prev_q = p, None, None
        elif C == "Z":
            out.append(("Z", []))
            cur, prev_c2, prev_q = start, None, None
    return out


def format_path(cmds, fx):
    parts = []
    for c, pts in cmds:
        parts.append(c + ("" if not pts else " " + " ".join("%.3f %.3f" % fx(p) for p in pts)))
    return " ".join(parts)


# --- Writers ----------------------------------------------------------------------------------------

def write_json(path, obj):
    with open(path, "w") as f:
        json.dump(obj, f, indent=2)
        f.write("\n")


def write_imageset(root, name, paths):
    folder = os.path.join(root, f"{name}.imageset")
    os.makedirs(folder)
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 256 256">'
           + "".join(f'<path fill="#000000" d="{d}"/>' for d in paths) + "</svg>\n")
    with open(os.path.join(folder, f"{name}.svg"), "w") as f:
        f.write(svg)
    write_json(os.path.join(folder, "Contents.json"), {
        "images": [{"filename": f"{name}.svg", "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1},
        "properties": {"preserves-vector-representation": True, "template-rendering-intent": "template"},
    })


def symbol_template(skeleton, name, paths):
    """One drawing in the Ultralight/Regular/Black small-scale masters of the SF Symbols template."""
    f = BOX_PER_POINT * 64 * (100 / 64 * SMALL_SCALE) / GRID
    width = GRID * f
    cmds = [to_absolute_cubic(d) for d in paths]
    fx = lambda p: (p[0] * f, (p[1] - GRID / 2) * f - HALF_CAP)
    margins, groups = [], []
    style = "fill:none;stroke:#00AEEF;stroke-width:0.5;opacity:1.0;"
    body = "\n".join(f'   <path class="{PATH_CLASS}" d="{format_path(c, fx)}"/>' for c in cmds)
    for master, centre in COLUMNS.items():
        left = centre - width / 2
        margins.append(f'  <line id="left-margin-{master}-S" style="{style}" x1="{left:.3f}" x2="{left:.3f}" y1="600.785" y2="720.121"/>')
        margins.append(f'  <line id="right-margin-{master}-S" style="{style}" x1="{left + width:.3f}" x2="{left + width:.3f}" y1="600.785" y2="720.121"/>')
        groups.append(f'  <g id="{master}-S" transform="matrix(1 0 0 1 {left:.3f} {BASELINE_S:.0f})">\n{body}\n  </g>')
    t = re.sub(r'\s*<line id="(left|right)-margin-[^>]*/>', "", skeleton)
    t = re.sub(r"<!--glyph:.*?-->", f"<!--Keep glyph {name}: Phosphor, generated by scripts/icons/generate_ios.py-->", t)
    t = t.replace(" </g>\n <g id=\"Symbols\">", "\n".join(margins) + "\n </g>\n <g id=\"Symbols\">", 1)
    t, n = re.subn(r'<g id="Symbols">.*</g>\s*</svg>', lambda _: '<g id="Symbols">\n' + "\n".join(groups) + "\n </g>\n</svg>", t, flags=re.S)
    if n != 1 or len(margins) != 6:
        raise GlyphError("the symbol template skeleton doesn't have the expected Guides/Symbols groups")
    return t


def write_symbolset(root, name, paths, skeleton):
    folder = os.path.join(root, f"{name}.symbolset")
    os.makedirs(folder)
    with open(os.path.join(folder, f"{name}.svg"), "w") as f:
        f.write(symbol_template(skeleton, name, paths))
    write_json(os.path.join(folder, "Contents.json"), {
        "info": {"author": "xcode", "version": 1},
        "symbols": [{"filename": f"{name}.svg", "idiom": "universal"}],
    })


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--manifest", default=DEFAULT_MANIFEST)
    ap.add_argument("--format", choices=("imageset", "symbolset"), required=True)
    ap.add_argument("--template", default=DEFAULT_TEMPLATE)
    ap.add_argument("--out", required=True, help="the .xcassets folder to (re)create")
    args = ap.parse_args()
    if not args.out.endswith(".xcassets"):
        sys.exit("--out must be an .xcassets folder")
    try:
        jobs = load_manifest(args.manifest)
        skeleton = open(args.template).read() if args.format == "symbolset" else None
        parent = os.path.dirname(os.path.abspath(args.out))
        os.makedirs(parent, exist_ok=True)
        tmp = tempfile.mkdtemp(prefix=".glyphs-", dir=parent)
        try:
            write_json(os.path.join(tmp, "Contents.json"), {"info": {"author": "xcode", "version": 1}})
            for gid, weight, src, _ in jobs:
                name = asset_name(gid, weight)
                try:
                    paths = read_paths(src)
                    if args.format == "imageset":
                        write_imageset(tmp, name, paths)
                    else:
                        write_symbolset(tmp, name, paths, skeleton)
                except GlyphError as e:
                    raise GlyphError(f"{name}: {e}")
            if os.path.exists(args.out):
                shutil.rmtree(args.out)
            os.rename(tmp, args.out)
        except BaseException:
            shutil.rmtree(tmp, ignore_errors=True)
            raise
    except GlyphError as e:
        sys.exit(f"error: {e}")
    print(f"{len(jobs)} {args.format}s → {shown(args.out)}")


if __name__ == "__main__":
    main()
