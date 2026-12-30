"""Read and write `.xcstrings` catalogs without reformatting them.

Xcode writes ` : ` between key and value and `{\n\n}` for an empty object; some catalogs in this repo were
written by Python tools instead (`: `). `dump` keeps whichever style the file already had, so a change shows
up in git as the changed strings only.
"""

import glob
import json
import os

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def catalog_paths():
    paths = [
        path
        for folder in ("ios", "shared")
        for path in glob.glob(os.path.join(REPO, folder, "Packages", "**", "*.xcstrings"), recursive=True)
    ]
    paths += glob.glob(os.path.join(REPO, "ios", "Keep", "*.xcstrings"))
    return sorted(paths)


def load(path):
    """Returns (data, style) where style records how to write the file back."""
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    style = {"xcode": '" : ' in text, "newline": text.endswith("\n")}
    return json.loads(text), style


def _dump(value, style, level):
    pad = "  " * (level + 1)
    close = "  " * level
    colon = " : " if style["xcode"] else ": "
    if isinstance(value, dict):
        if not value:
            return "{\n\n" + close + "}" if style["xcode"] else "{}"
        items = [f"{pad}{json.dumps(k, ensure_ascii=False)}{colon}{_dump(v, style, level + 1)}"
                 for k, v in value.items()]
        return "{\n" + ",\n".join(items) + "\n" + close + "}"
    if isinstance(value, list):
        if not value:
            return "[]"
        items = [pad + _dump(v, style, level + 1) for v in value]
        return "[\n" + ",\n".join(items) + "\n" + close + "]"
    return json.dumps(value, ensure_ascii=False)


def dump(path, data, style):
    text = _dump(data, style, 0) + ("\n" if style["newline"] else "")
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text)


def is_roundtrip(path):
    data, style = load(path)
    with open(path, encoding="utf-8") as handle:
        original = handle.read()
    return _dump(data, style, 0) + ("\n" if style["newline"] else "") == original
