"""Pack exported SF Symbol SVGs into compact JSON chunks for import into Penpot.

Usage: python3 -I pack_svgs.py <svgRoot> <knockout.txt> <outDir> <chunkBytes>

Each entry: [weight, name, width, height, [[d, role], ...]] where role is "f" (fill) or,
for knockout symbols rendered in palette mode, "c" (cutter: black layer) / "b" (base layer).
Coordinates are rounded to 2 decimals.
"""
import json
import os
import re
import sys
import xml.etree.ElementTree as ET

SVG = "{http://www.w3.org/2000/svg}"


def round_d(d):
    return re.sub(r"-?\d+\.\d+", lambda m: f"{float(m.group()):.2f}".rstrip("0").rstrip("."), d)


def main(root_dir, knockout_file, out_dir, chunk_bytes):
    knockout = set(open(knockout_file).read().split()) if os.path.exists(knockout_file) else set()
    order = ["ultralight", "thin", "light", "regular", "medium", "semibold", "bold", "heavy", "black"]
    present = [w for w in order if os.path.isdir(os.path.join(root_dir, w))]
    entries = []
    for weight in present:
        folder = os.path.join(root_dir, weight)
        for file in sorted(os.listdir(folder)):
            name = file[:-4]
            svg = ET.parse(os.path.join(folder, file)).getroot()
            _, _, w, h = (float(v) for v in svg.get("viewBox").split())
            paths = []
            for p in svg.iter(f"{SVG}path"):
                fill = p.get("fill", "")
                if name in knockout:
                    role = "c" if fill.startswith("rgb(0%, 0%, 0%)") else "b"
                else:
                    role = "f"
                paths.append([round_d(p.get("d")), role])
            entries.append([weight, name, w, h, paths])
    os.makedirs(out_dir, exist_ok=True)
    chunk, size, index = [], 0, 0
    for e in entries + [None]:
        encoded = json.dumps(e, separators=(",", ":")) if e else ""
        if e is None or (size + len(encoded) > chunk_bytes and chunk):
            with open(os.path.join(out_dir, f"chunk_{index:02d}.json"), "w") as f:
                json.dump(chunk, f, separators=(",", ":"))
            chunk, size, index = [], 0, index + 1
        if e:
            chunk.append(e)
            size += len(encoded)
    print(f"{len(entries)} entries in {index} chunks")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]))
