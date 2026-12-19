"""Collect candidate SF Symbol names from Swift sources.

Usage:
  python3 -I collect_symbol_names.py <sourceRoot> [--literals-path SUBSTR ...] > names.txt

Collects:
  * every `systemName: "…"` / `systemImage: "…"` literal in any .swift file under <sourceRoot>;
  * every string literal shaped like a symbol name ("star.fill", "plus") in .swift files whose path
    contains one of the --literals-path substrings (e.g. an Icons/ constants folder).

Skips .build/, DerivedData/ and Pods/. Output is deduplicated and sorted; it is only a candidate list —
the exporter drops names that are not real SF Symbols (e.g. asset-catalog image names).
"""
import argparse
import os
import re
import sys

SYMBOL_ARG = re.compile(r'(?:systemName|systemImage)\s*:\s*"([^"\\]+)"')
LITERAL = re.compile(r'"([a-z0-9]+(?:\.[a-z0-9]+)*)"')
SKIP_DIRS = {".build", "DerivedData", "Pods", ".git", "node_modules"}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("root")
    parser.add_argument("--literals-path", nargs="*", default=[],
                        help="path substrings whose files contribute all symbol-shaped string literals")
    args = parser.parse_args()

    names = set()
    for dirpath, dirnames, filenames in os.walk(args.root):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for file in filenames:
            if not file.endswith(".swift"):
                continue
            path = os.path.join(dirpath, file)
            with open(path, encoding="utf-8", errors="ignore") as f:
                source = f.read()
            names.update(SYMBOL_ARG.findall(source))
            if any(sub in path for sub in args.literals_path):
                names.update(LITERAL.findall(source))

    valid = sorted(n for n in names if re.fullmatch(r"[a-z0-9]+(\.[a-z0-9]+)*", n))
    sys.stdout.write("\n".join(valid) + "\n")
    print(f"{len(valid)} candidate names", file=sys.stderr)


if __name__ == "__main__":
    main()
