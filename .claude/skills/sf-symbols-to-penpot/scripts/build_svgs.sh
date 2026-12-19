#!/bin/bash
# Export SF Symbols to clean vector SVGs and pack them for import into Penpot.
#
# Usage: build_svgs.sh <names.txt> <outDir> [weights]
#   weights: comma-separated (default: regular,medium,semibold,bold)
#
# Produces in <outDir>:
#   pdf/<weight>/<name>.pdf          vector PDFs (ImageRenderer, 64 pt, medium scale)
#   svg/<weight>/<name>.svg          plain vector SVGs (no <image>/<mask>)
#   knockout_symbols.txt             symbols whose SVG holds palette layers: black = cutter, other = base
#                                    (import with a boolean difference to get the true cut-out)
#   approximated_symbols.txt         symbols whose thin knockout gaps were dropped (shapes stay vector);
#                                    check these visually — some (e.g. *.stack) come out as solid blobs
#   skipped.txt                      names that are not SF Symbols on this macOS
#   chunks/chunk_NN.json             packed path data for the Penpot importer
# Requires: swift (Xcode CLT), pdftocairo (brew install poppler), python3.
set -euo pipefail

NAMES="$1"
OUT="$2"
WEIGHTS="${3:-regular,medium,semibold,bold}"
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

command -v pdftocairo >/dev/null || { echo "pdftocairo missing: brew install poppler" >&2; exit 1; }

convert_dir() { # <pdfRoot> <svgRoot>
  for wdir in "$1"/*/; do
    w="$(basename "$wdir")"
    mkdir -p "$2/$w"
    for f in "$wdir"*.pdf; do
      [ -e "$f" ] || continue
      pdftocairo -svg "$f" "$2/$w/$(basename "$f" .pdf).svg"
    done
  done
}

mkdir -p "$OUT"
rm -rf "$OUT/pdf" "$OUT/svg" "$OUT/chunks"

echo "== exporting monochrome PDFs"
swift "$HERE/export_sf_symbols.swift" "$NAMES" "$OUT/pdf" "$WEIGHTS"
mv "$OUT/pdf/skipped.txt" "$OUT/skipped.txt"
convert_dir "$OUT/pdf" "$OUT/svg"

# Symbols with knockouts come out of pdftocairo with raster masks.
grep -l '<image\|<mask' "$OUT"/svg/*/*.svg 2>/dev/null | xargs -n1 basename 2>/dev/null | sed 's/\.svg$//' | sort -u > "$WORK/masked.txt" || true
: > "$OUT/knockout_symbols.txt"
: > "$OUT/approximated_symbols.txt"

if [ -s "$WORK/masked.txt" ]; then
  echo "== $(wc -l < "$WORK/masked.txt" | tr -d ' ') symbols use knockouts; trying palette rendering"
  swift "$HERE/export_sf_symbols.swift" "$WORK/masked.txt" "$WORK/pal_pdf" "$WEIGHTS" palette
  convert_dir "$WORK/pal_pdf" "$WORK/pal_svg"
  first_weight="${WEIGHTS%%,*}"
  while read -r name; do
    if ! grep -q '<image\|<mask' "$WORK/pal_svg/$first_weight/$name.svg"; then
      echo "$name" >> "$OUT/knockout_symbols.txt"
      for wdir in "$OUT"/svg/*/; do cp "$WORK/pal_svg/$(basename "$wdir")/$name.svg" "$wdir$name.svg"; done
    else
      echo "$name" >> "$OUT/approximated_symbols.txt"
      for f in "$OUT"/svg/*/"$name.svg"; do python3 -I "$HERE/sanitize_svg.py" "$f" "$f"; done
    fi
  done < "$WORK/masked.txt"
fi

left=$( (grep -l '<image\|<mask' "$OUT"/svg/*/*.svg 2>/dev/null || true) | wc -l | tr -d ' ')
echo "== SVGs: $(ls "$OUT"/svg/*/*.svg | wc -l | tr -d ' '), still raster: $left"
echo "== knockout (exact cut-out via boolean): $(tr '\n' ' ' < "$OUT/knockout_symbols.txt")"
echo "== approximated (gaps dropped, check visually): $(tr '\n' ' ' < "$OUT/approximated_symbols.txt")"

python3 -I "$HERE/pack_svgs.py" "$OUT/svg" "$OUT/knockout_symbols.txt" "$OUT/chunks" 60000
