#!/usr/bin/env python3
"""
Validate the category icon metadata (names and keywords per locale).

Inputs:
  - shared/Packages/Core/Icons/Sources/Icons/Resources/IconCatalog.json             (catalogue ids)
  - shared/Packages/Core/Icons/Sources/Icons/Resources/IconMetadata/IconMetadata-<locale>.json
  - shared/Packages/Services/SQLiteStore/Sources/SQLiteStore/Resources/DefaultCategories.json
    and DefaultAccounts.json                                                     (default-name coverage)
  - shared/Packages/Core/Icons/Tests/IconsTests/Fixtures/IconGoldenQueries.json     (golden queries)
  - shared/Packages/Core/Icons/Sources/Icons/Resources/IconStopWords.json           (filler words per language)

Usage (from repo root):
  python3 -I scripts/validate_icon_metadata.py               # all 21 locales
  python3 -I scripts/validate_icon_metadata.py en de         # only these locales

Rules:
  - Base locales list every catalogue id; regional override files (en-GB, pt-BR) list only icons whose
    words differ and must not list ids outside the catalogue.
  - name: non-empty, unique within a locale (it is the VoiceOver label).
  - keywords: 4-15, lowercase, no duplicates, none equal to the whole name.
  - Default-name coverage: for every default category/account, at least one word of its localized name
    (stop words removed) appears in the name or keywords of its icon.
  - Golden queries: expected icons contain the query as a whole word or phrase; excluded ones don't.
"""

from __future__ import annotations

import json
import os
import re
import sys
import unicodedata
from typing import Dict, List, Optional, Set

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICONS_RESOURCES = os.path.join(REPO_ROOT, "shared", "Packages", "Core", "Icons", "Sources", "Icons", "Resources")
CATALOG_PATH = os.path.join(ICONS_RESOURCES, "IconCatalog.json")
METADATA_DIR = os.path.join(ICONS_RESOURCES, "IconMetadata")
SEED_DIR = os.path.join(
    REPO_ROOT, "shared", "Packages", "Services", "SQLiteStore", "Sources", "SQLiteStore", "Resources"
)
GOLDEN_PATH = os.path.join(
    REPO_ROOT, "shared", "Packages", "Core", "Icons", "Tests", "IconsTests", "Fixtures", "IconGoldenQueries.json"
)

BASE_LOCALES = ["en", "de", "es", "fr", "it", "pt", "nl", "sv", "nb", "da", "fi", "pl", "cs", "sk", "uk",
                "ru", "ro", "hu", "sr-Latn"]
REGIONAL_LOCALES = {"en-GB": "en", "pt-BR": "pt"}
ALL_LOCALES = BASE_LOCALES + list(REGIONAL_LOCALES)
KEYWORD_COUNT = (4, 15)

# Small connector words that never identify an icon, shared with the app's icon suggestions. Seed names use
# "&" and "/" too; those are not words.
STOP_WORDS_PATH = os.path.join(ICONS_RESOURCES, "IconStopWords.json")

WORD_RE = re.compile(r"[^\W_]+(?:['’-][^\W_]+)*", re.UNICODE)


def normalize(text: str) -> str:
    """Lowercase and strip diacritics, as search will do at runtime."""
    decomposed = unicodedata.normalize("NFD", text.lower())
    return "".join(ch for ch in decomposed if unicodedata.category(ch) != "Mn")


def words(text: str) -> List[str]:
    return WORD_RE.findall(normalize(text))


def load_json(path: str):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


STOP_WORDS: Dict[str, Set[str]] = {
    language: set(stop_words) for language, stop_words in load_json(STOP_WORDS_PATH)["languages"].items()
}


def metadata_path(locale: str) -> str:
    return os.path.join(METADATA_DIR, f"IconMetadata-{locale}.json")


def load_metadata(locale: str) -> Optional[Dict[str, dict]]:
    path = metadata_path(locale)
    if not os.path.exists(path):
        return None
    data = load_json(path)
    if data.get("locale") != locale:
        raise SystemExit(f"{path}: 'locale' must be {locale!r}")
    return data["icons"]


def resolve(tables: Dict[str, Optional[Dict[str, dict]]], locale: str, icon_id: str) -> Optional[dict]:
    chain = [locale] + ([REGIONAL_LOCALES[locale]] if locale in REGIONAL_LOCALES else []) + ["en"]
    for candidate in chain:
        table = tables.get(candidate)
        if table and icon_id in table:
            return table[icon_id]
    return None


def check_entries(locale: str, table: Dict[str, dict], catalog_ids: List[str], errors: List[str]) -> None:
    is_base = locale in BASE_LOCALES
    catalog_set = set(catalog_ids)
    if is_base:
        for icon_id in catalog_ids:
            if icon_id not in table:
                errors.append(f"{locale}: {icon_id}: missing")
    names: Dict[str, str] = {}
    for icon_id, entry in table.items():
        prefix = f"{locale}: {icon_id}"
        if icon_id not in catalog_set:
            errors.append(f"{prefix}: not in the catalogue")
        name = entry.get("name", "")
        keywords = entry.get("keywords", [])
        if not name.strip():
            errors.append(f"{prefix}: empty name")
        key = normalize(name)
        if key in names:
            errors.append(f"{prefix}: name {name!r} also used by {names[key]}")
        names[key] = icon_id
        if not KEYWORD_COUNT[0] <= len(keywords) <= KEYWORD_COUNT[1]:
            errors.append(f"{prefix}: {len(keywords)} keywords, expected {KEYWORD_COUNT[0]}-{KEYWORD_COUNT[1]}")
        if len(set(keywords)) != len(keywords):
            errors.append(f"{prefix}: duplicate keywords")
        for keyword in keywords:
            if keyword != keyword.lower() or keyword != keyword.strip() or not keyword:
                errors.append(f"{prefix}: keyword {keyword!r} must be lowercase and trimmed")
            if normalize(keyword) == key:
                errors.append(f"{prefix}: keyword {keyword!r} repeats the name")


def icon_word_set(entry: dict) -> Set[str]:
    result = set(words(entry["name"]))
    for keyword in entry["keywords"]:
        result.update(words(keyword))
    return result


def icon_phrases(entry: dict) -> Set[str]:
    return {" ".join(words(text)) for text in [entry["name"], *entry["keywords"]]}


def matches_query(entry: dict, query: str) -> bool:
    query_words = words(query)
    if len(query_words) == 1:
        return query_words[0] in icon_word_set(entry)
    phrase = " ".join(query_words)
    return any(phrase == p or f" {phrase} " in f" {p} " for p in icon_phrases(entry))


def check_default_coverage(locale: str, tables, catalog_set: Set[str], errors: List[str]) -> None:
    seed_locale = REGIONAL_LOCALES.get(locale, locale)
    # Stop words are keyed by language ("sr" for "sr-Latn"), as the app looks them up.
    stop = STOP_WORDS.get(seed_locale) or STOP_WORDS.get(re.split(r"[-_]", seed_locale)[0], set())
    seeds = load_json(os.path.join(SEED_DIR, "DefaultCategories.json")) + load_json(
        os.path.join(SEED_DIR, "DefaultAccounts.json")
    )
    for seed in seeds:
        icon_id = seed.get("icon")
        # A regional locale uses its own seed name when the seed has one (pt-BR), else its base language's.
        name = seed["name"].get(locale) or seed["name"].get(seed_locale) or seed["name"]["en"]
        if not icon_id:
            continue
        prefix = f"{locale}: default {seed['id']} ({name})"
        if icon_id not in catalog_set:
            errors.append(f"{prefix}: icon {icon_id!r} is not in the catalogue")
            continue
        entry = resolve(tables, locale, icon_id)
        if entry is None:
            continue
        name_words = [w for w in words(name) if w not in {normalize(s) for s in stop}]
        if name_words and not set(name_words) & icon_word_set(entry):
            errors.append(f"{prefix}: no word of the name in {icon_id}'s name or keywords")


def check_golden(locale: str, tables, errors: List[str]) -> None:
    if not os.path.exists(GOLDEN_PATH):
        errors.append(f"missing {GOLDEN_PATH}")
        return
    for case in load_json(GOLDEN_PATH).get(locale, []):
        query = case["query"]
        for icon_id in case.get("expect", []):
            entry = resolve(tables, locale, icon_id)
            if entry is None or not matches_query(entry, query):
                errors.append(f"{locale}: golden {query!r}: {icon_id} should match")
        for icon_id in case.get("exclude", []):
            entry = resolve(tables, locale, icon_id)
            if entry is not None and matches_query(entry, query):
                errors.append(f"{locale}: golden {query!r}: {icon_id} must not match")


def main(argv: List[str]) -> int:
    locales = argv[1:] or ALL_LOCALES
    unknown = [loc for loc in locales if loc not in ALL_LOCALES]
    if unknown:
        print(f"unknown locales: {unknown}")
        return 2
    catalog_ids = [icon for section in load_json(CATALOG_PATH)["sections"] for icon in section["icons"]]
    catalog_set = set(catalog_ids)
    tables = {loc: load_metadata(loc) for loc in ALL_LOCALES}
    errors: List[str] = []
    for locale in locales:
        table = tables[locale]
        if table is None:
            if locale in BASE_LOCALES:
                errors.append(f"{locale}: missing {metadata_path(locale)}")
            continue
        check_entries(locale, table, catalog_ids, errors)
        check_default_coverage(locale, tables, catalog_set, errors)
        check_golden(locale, tables, errors)
    for error in errors:
        print(error)
    print(f"{len(errors)} problems in {', '.join(locales)}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
