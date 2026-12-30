#!/usr/bin/env python3
"""
Fetch circulating currencies from Wikipedia and generate a bundled JSON file.

Source:
  - https://en.wikipedia.org/wiki/List_of_circulating_currencies

Output:
  - shared/Packages/Core/Assets/Sources/Assets/Resources/currencies.json

Usage (from repo root):
  python3 scripts/fetch_currencies.py

Notes:
  - Produces ONE entry per ISO 4217 3-letter code (deduplicated by id).
  - Rows with ISO code '(*none*)' are skipped.
  - For currencies used in many countries, the first country encountered is used,
    but a small override map prefers the primary issuing country for some codes
    (e.g. USD -> United States, CHF -> Switzerland). EUR is labeled as 'Eurozone'.
"""

from __future__ import annotations

import json
import os
import re
import sys
import urllib.parse
import urllib.request
from dataclasses import dataclass
from html.parser import HTMLParser
from typing import Any, Dict, List, Optional, Tuple


WIKI_API_URL = "https://en.wikipedia.org/w/api.php"
PAGE_TITLE = "List_of_circulating_currencies"

OUTPUT_JSON_PATH = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "shared",
    "Packages",
    "Core",
    "Assets",
    "Sources",
    "Assets",
    "Resources",
    "currencies.json",
)


ISO_RE = re.compile(r"^[A-Z]{3}$")

# Prefer the primary issuing country when the same ISO code appears under many territories.
# This is especially important because the Wikipedia table is ordered by state/territory name,
# so e.g. USD might otherwise map to "Bonaire" instead of "United States".
PREFERRED_COUNTRY_BY_ISO: Dict[str, str] = {
    "USD": "United States",
    "CHF": "Switzerland",
    "EUR": "Eurozone",
    "GBP": "United Kingdom",
    "AUD": "Australia",
    "CAD": "Canada",
    "JPY": "Japan",
    "CNY": "China",
    "INR": "India",
    "RUB": "Russia",
}


def _fetch_parse_html() -> str:
    """
    Fetch parsed HTML for the target Wikipedia page via MediaWiki API.
    """
    query = {
        "action": "parse",
        "page": PAGE_TITLE,
        "prop": "text",
        "format": "json",
        "formatversion": "2",
    }
    url = WIKI_API_URL + "?" + urllib.parse.urlencode(query)
    req = urllib.request.Request(
        url,
        headers={
            "User-Agent": "KeepCurrencyFetcher/1.0 (local script)",
        },
    )
    with urllib.request.urlopen(req, timeout=60) as resp:
        data = resp.read().decode("utf-8", errors="replace")
    parsed = json.loads(data)
    html = parsed.get("parse", {}).get("text", "")
    if not isinstance(html, str) or not html.strip():
        raise RuntimeError("Wikipedia API returned empty HTML payload.")
    return html


@dataclass(frozen=True)
class CurrencyEntry:
    id: str
    name: str
    symbol: str
    country: str


class _WikiTableHTMLParser(HTMLParser):
    """
    Collects all tables with class containing 'wikitable' as a list of rows,
    each row being a list of cell strings.

    This is intentionally simple (stdlib only). We extract visible text and
    also consider certain <img alt="..."> values (excluding flags).
    """

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.tables: List[List[List[str]]] = []

        self._in_table: bool = False
        self._current_table_is_wikitable: bool = False
        self._current_table: List[List[str]] = []

        self._in_row: bool = False
        self._current_row: List[str] = []

        self._in_cell: bool = False
        self._cell_buf: List[str] = []

        self._skip_depth: int = 0  # e.g. inside <sup class="reference">

    def handle_starttag(self, tag: str, attrs: List[Tuple[str, Optional[str]]]) -> None:
        attrs_dict = {k: v for k, v in attrs}

        if tag == "table":
            classes = (attrs_dict.get("class") or "").split()
            self._current_table_is_wikitable = any("wikitable" == c or c.startswith("wikitable") for c in classes)
            self._in_table = True
            if self._current_table_is_wikitable:
                self._current_table = []

        if not self._in_table or not self._current_table_is_wikitable:
            return

        if tag == "tr":
            self._in_row = True
            self._current_row = []

        if tag in ("td", "th"):
            self._in_cell = True
            self._cell_buf = []

        if tag == "sup":
            # Footnote markers and references should be ignored.
            self._skip_depth += 1

        if tag == "img" and self._in_cell and self._skip_depth == 0:
            alt = attrs_dict.get("alt") or ""
            alt = alt.strip()
            # Avoid flag image alt texts polluting the country column.
            if alt and not alt.lower().startswith("flag of"):
                self._cell_buf.append(alt)

        if tag == "br" and self._in_cell and self._skip_depth == 0:
            self._cell_buf.append(" ")

    def handle_endtag(self, tag: str) -> None:
        if tag == "sup" and self._skip_depth > 0:
            self._skip_depth -= 1

        if not self._in_table or not self._current_table_is_wikitable:
            if tag == "table":
                self._in_table = False
                self._current_table_is_wikitable = False
            return

        if tag in ("td", "th") and self._in_cell:
            text = "".join(self._cell_buf)
            text = _normalize_whitespace(text)
            self._current_row.append(text)
            self._in_cell = False
            self._cell_buf = []

        if tag == "tr" and self._in_row:
            # Keep even empty rows; filtering happens later.
            self._current_table.append(self._current_row)
            self._in_row = False
            self._current_row = []

        if tag == "table":
            if self._current_table_is_wikitable and self._current_table:
                self.tables.append(self._current_table)
            self._in_table = False
            self._current_table_is_wikitable = False
            self._current_table = []

    def handle_data(self, data: str) -> None:
        if self._in_cell and self._skip_depth == 0:
            self._cell_buf.append(data)


def _normalize_whitespace(s: str) -> str:
    return re.sub(r"\s+", " ", s.replace("\xa0", " ")).strip()


def _clean_cell_text(s: str) -> str:
    s = _normalize_whitespace(s)
    # Remove common footnote markers and leftover bracket artifacts.
    s = re.sub(r"\[\s*[A-Za-z0-9]+\s*\]", "", s)
    s = s.replace("(*)", "").strip()
    return _normalize_whitespace(s)


def _pick_symbol(raw: str, iso: str) -> str:
    s = _clean_cell_text(raw)
    if not s or s.lower() in {"(none)", "none", "(*none*)"}:
        return _fallback_symbol(iso)

    # If multiple alternatives are provided, take the first one.
    # e.g. "Rl or Rls (pl.)" -> "Rl"
    # e.g. "$, S$" -> "$"
    s = s.split(" or ")[0]
    s = s.split(",")[0]
    s = s.split(" (")[0]
    s = s.strip()

    if not s or s.lower() in {"(none)", "none", "(*none*)"}:
        return _fallback_symbol(iso)

    # If the symbol is a verbose alt text (e.g. "Saudi Riyal Symbol"), prefer fallback.
    if len(s) > 8 and "symbol" in s.lower():
        return _fallback_symbol(iso)

    return s


def _fallback_symbol(iso: str) -> str:
    # A tiny mapping for cases where Wikipedia represents the symbol via an image
    # or produces an unhelpful alt label in the HTML.
    fallback = {
        "AED": "د.إ",
        "SAR": "﷼",
        "CVE": "Esc",
    }
    return fallback.get(iso, iso)


def _select_table(tables: List[List[List[str]]]) -> List[List[str]]:
    """
    Choose the wikitable that contains the 'State or territory / Currency / Symbol / ISO code' header.
    """
    for table in tables:
        for row in table[:5]:
            header = " | ".join(_normalize_whitespace(c).lower() for c in row)
            if "iso code" in header and "currency" in header and "state" in header:
                return table
    raise RuntimeError("Could not find the currencies wikitable in parsed HTML.")


def _extract_entries(table: List[List[str]]) -> List[CurrencyEntry]:
    # Determine header column indices.
    header_row: Optional[List[str]] = None
    header_idx = -1
    for i, row in enumerate(table[:10]):
        joined = " | ".join(row).lower()
        if "iso code" in joined and "currency" in joined and "state" in joined:
            header_row = row
            header_idx = i
            break

    if header_row is None:
        raise RuntimeError("Could not locate header row in currencies table.")

    def col_index(needle: str) -> int:
        for j, cell in enumerate(header_row or []):
            if needle in (cell or "").lower():
                return j
        return -1

    state_col = col_index("state")
    currency_col = col_index("currency")
    symbol_col = col_index("symbol")
    iso_col = col_index("iso")

    if min(state_col, currency_col, symbol_col, iso_col) < 0:
        raise RuntimeError("Header columns not found as expected (state/currency/symbol/iso).")

    last_state: str = ""
    by_iso: Dict[str, CurrencyEntry] = {}

    for row in table[header_idx + 1 :]:
        if not row:
            continue

        # Skip meta rows like "Colour key and notes"
        if len(row) == 1 and "colour key" in row[0].lower():
            continue

        cells = [_clean_cell_text(c) for c in row]
        cells = [c for c in cells]  # keep alignment; not filtering empties

        # Common shapes:
        # - Full row: [state, currency, symbol, iso, fractional, number]
        # - Continuation row (no state): [currency, symbol, iso, fractional, number]
        state = ""
        currency = ""
        symbol = ""
        iso = ""

        if len(cells) >= 4 and state_col < len(cells) and iso_col < len(cells):
            # Full row with state present.
            state = cells[state_col]
            currency = cells[currency_col] if currency_col < len(cells) else ""
            symbol = cells[symbol_col] if symbol_col < len(cells) else ""
            iso = cells[iso_col] if iso_col < len(cells) else ""
        elif len(cells) >= 3:
            # Likely continuation row: shift left.
            state = ""
            currency = cells[0]
            symbol = cells[1]
            iso = cells[2]
        else:
            continue

        state = state or last_state
        state = _clean_cell_text(state)
        currency = _clean_cell_text(currency)
        iso = _clean_cell_text(iso).upper()

        if state:
            last_state = state

        if not iso or iso.lower() in {"(*none*)", "(none)", "none"}:
            continue

        if not ISO_RE.match(iso):
            continue

        if not currency:
            continue

        country = state or ""
        preferred_country = PREFERRED_COUNTRY_BY_ISO.get(iso)
        if preferred_country is not None:
            # If EUR, force Eurozone label; otherwise prefer the explicit country row later in the table.
            if iso == "EUR":
                country = preferred_country
            elif state == preferred_country:
                country = preferred_country

        entry = CurrencyEntry(id=iso, name=currency, symbol=_pick_symbol(symbol, iso), country=country)

        existing = by_iso.get(iso)
        if existing is None:
            by_iso[iso] = entry
            continue

        # Upgrade the country if we later see the preferred issuer.
        if preferred_country and existing.country != preferred_country and entry.country == preferred_country:
            by_iso[iso] = entry
            continue

        # Upgrade a placeholder symbol (ISO fallback) if we later see a better one.
        if existing.symbol == iso and entry.symbol != iso:
            by_iso[iso] = CurrencyEntry(
                id=existing.id,
                name=existing.name,
                symbol=entry.symbol,
                country=existing.country,
            )
            continue

    entries = list(by_iso.values())
    entries.sort(key=lambda e: e.id)
    return entries


def main() -> int:
    html = _fetch_parse_html()
    parser = _WikiTableHTMLParser()
    parser.feed(html)
    table = _select_table(parser.tables)
    entries = _extract_entries(table)

    payload: List[Dict[str, str]] = [
        {"id": e.id, "name": e.name, "symbol": e.symbol, "country": e.country} for e in entries
    ]

    os.makedirs(os.path.dirname(OUTPUT_JSON_PATH), exist_ok=True)
    with open(OUTPUT_JSON_PATH, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, indent=2)
        f.write("\n")

    print(f"Wrote {len(payload)} currencies to {OUTPUT_JSON_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

