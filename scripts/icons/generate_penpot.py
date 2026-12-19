"""Export the glyph set for Penpot: design/icons/icons.json → <out>/phosphor_glyphs.json.

The file lists every drawing the manifest uses once, as [weight, name, [path data…], group], Phosphor's
first (regular, bold, fill), then Keep's own (`custom`, group "Keep"). `scripts/icons/penpot_import.js`
reads it through a local HTTP server and creates the components `<group> / <weight> / <name>` on the
Penpot page "Phosphor".
Steps: design/icons/README.md → Penpot.

Usage:
    python3 -I scripts/icons/generate_penpot.py --out <dir>
"""
import argparse, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generate_ios import DEFAULT_MANIFEST, WEIGHTS, GlyphError, load_manifest, read_paths, shown  # noqa: E402


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--manifest", default=DEFAULT_MANIFEST)
    ap.add_argument("--out", required=True, help="folder for phosphor_glyphs.json")
    args = ap.parse_args()
    try:
        entries, seen = [], set()
        for _, weight, src, group in load_manifest(args.manifest, platform="penpot"):
            name = os.path.splitext(os.path.basename(src))[0]
            if (group, weight, name) in seen:  # several ids can share one drawing (eye, optic-id)
                continue
            seen.add((group, weight, name))
            entries.append([weight, name, read_paths(src), group])
    except GlyphError as e:
        sys.exit(f"error: {e}")
    entries.sort(key=lambda e: (e[3] != "Phosphor", WEIGHTS.index(e[0]), e[1]))
    os.makedirs(args.out, exist_ok=True)
    out = os.path.join(args.out, "phosphor_glyphs.json")
    with open(out, "w") as f:
        json.dump(entries, f)
    counts = {f"{g}/{w}": n for g in ("Phosphor", "Keep") for w in WEIGHTS
              if (n := sum(1 for e in entries if e[3] == g and e[0] == w))}
    print(f"{len(entries)} drawings {counts} → {shown(out)}")


if __name__ == "__main__":
    main()
