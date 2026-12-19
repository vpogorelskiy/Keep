#!/usr/bin/env python3
"""Export the English source of `.xcstrings` catalogs for translation into `sr-Latn`, and import the result.

  python3 -I scripts/sr_latn_work.py export <out.json> <catalog-substring>...
  python3 -I scripts/sr_latn_work.py import <translated.json>

The export lists, per catalog, every key that has an English text but no `sr-Latn` yet:
`{"catalog": {"key": {"comment": ..., "en": <text | {"one": ..., "other": ...} | [phrases]>}}}`.
The translated file has the same shape with `"sr-Latn"` next to `"en"`: a text, plural variants
(`one`, `few`, `other`) or a list of phrases. Import checks the placeholders and writes the catalogs.
"""

import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_xcstrings_locales as checks  # noqa: E402
import xcstrings_io  # noqa: E402

LOCALE = "sr-Latn"


def en_payload(localization):
    if "stringUnit" in localization:
        return localization["stringUnit"]["value"]
    if "stringSet" in localization:
        return list(localization["stringSet"]["values"])
    return {category: inner["stringUnit"]["value"]
            for category, inner in localization["variations"]["plural"].items()}


def export(out_path, filters):
    result = {}
    for path in xcstrings_io.catalog_paths():
        rel = os.path.relpath(path, xcstrings_io.REPO)
        if filters and not any(f in rel for f in filters):
            continue
        if os.path.basename(path) == "AppShortcuts.xcstrings":
            continue
        data, _ = xcstrings_io.load(path)
        entries = {}
        for key, entry in data["strings"].items():
            localizations = entry.get("localizations") or {}
            if "en" not in localizations or LOCALE in localizations or entry.get("shouldTranslate") is False:
                continue
            entries[key] = {"comment": entry.get("comment", ""), "en": en_payload(localizations["en"])}
        if entries:
            result[rel] = entries
    with open(out_path, "w", encoding="utf-8") as handle:
        json.dump(result, handle, ensure_ascii=False, indent=1)
    print(f"{sum(len(v) for v in result.values())} strings in {len(result)} catalogs -> {out_path}")


def to_localization(payload):
    if isinstance(payload, str):
        return {"stringUnit": {"state": "translated", "value": payload}}
    if isinstance(payload, list):
        return {"stringSet": {"state": "translated", "values": payload}}
    return {"variations": {"plural": {category: {"stringUnit": {"state": "translated", "value": text}}
                                      for category, text in payload.items()}}}


def texts(payload):
    if isinstance(payload, str):
        return [payload]
    if isinstance(payload, list):
        return payload
    return list(payload.values())


def import_file(in_path):
    with open(in_path, encoding="utf-8") as handle:
        translated = json.load(handle)
    problems = []
    loaded = {}
    for rel, entries in translated.items():
        path = os.path.join(xcstrings_io.REPO, rel)
        data, style = xcstrings_io.load(path)
        loaded[rel] = (path, data, style)
        for key, item in entries.items():
            payload = item.get(LOCALE)
            entry = data["strings"].get(key)
            where = f"{rel}: {key!r}"
            if entry is None or payload in (None, "", {}, []):
                problems.append(f"{where}: no translation")
                continue
            english = item["en"]
            if isinstance(english, dict) != isinstance(payload, dict):
                problems.append(f"{where}: plural shape differs from English")
                continue
            if isinstance(payload, dict):
                if set(payload) != {"one", "few", "other"}:
                    problems.append(f"{where}: plural categories {sorted(payload)}")
                    continue
                for category, text in payload.items():
                    base = english.get(category, english["other"])
                    if checks.specifiers([text]) != checks.specifiers([base]):
                        problems.append(f"{where}: placeholders differ in {category}")
            elif checks.specifiers(texts(payload)[:1]) != checks.specifiers(texts(english)[:1]):
                problems.append(f"{where}: placeholders differ from English")
            if any(not t.strip() for t in texts(payload)):
                problems.append(f"{where}: empty text")
    if not problems:
        for rel, entries in translated.items():
            path, data, style = loaded[rel]
            for key, item in entries.items():
                data["strings"][key]["localizations"][LOCALE] = to_localization(item[LOCALE])
            xcstrings_io.dump(path, data, style)
    for problem in problems:
        print(problem)
    print(f"{len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    if len(sys.argv) >= 3 and sys.argv[1] == "export":
        export(sys.argv[2], sys.argv[3:])
    elif len(sys.argv) == 3 and sys.argv[1] == "import":
        sys.exit(import_file(sys.argv[2]))
    else:
        print(__doc__)
        sys.exit(2)
