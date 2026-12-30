#!/usr/bin/env python3
"""Writes the App Store screenshot data of each store language (KEEP-037).

From DevTools' `appstore` and `appstore-drafts` fixtures (English, USD), `languages.json` and SQLiteStore's
`DefaultCategories.json`, it writes per language into `<out>/<locale>/`:

- `appstore.fixture.json`, `appstore-drafts.fixture.json`: the fixtures with translated texts, category
  names and account names, and amounts in the language's currency (`rate`, rounded to `step`);
- `values.json`: what `AppStoreScreenshotTests` types and looks for (the `STORE_SCREENSHOT_VALUES` file).

The app loads a fixture from an absolute path (FixtureLoader), so nothing generated is committed.
Fails, naming the language and the text, when a translation is missing.

Usage: python3 -I make_fixtures.py <out dir> [locale ...]
"""

import json
import sys
from decimal import ROUND_HALF_UP, Decimal
from pathlib import Path

HERE = Path(__file__).resolve().parent
IOS = HERE.parent.parent
FIXTURES = IOS / "Packages/Support/DevTools/Sources/DevTools/Resources/Fixtures"
DEFAULT_CATEGORIES = IOS.parent / "shared/Packages/Services/SQLiteStore/Sources/SQLiteStore/Resources/DefaultCategories.json"

ACCOUNT_IDS = ["fixture-demo-card", "fixture-demo-cash", "fixture-demo-savings"]
TAGS = ["work", "family", "subscription", "vacation"]
# What the capture tests type, in USD, and the rows they wait for.
ADD_AMOUNT = "42.80"
RECEIPT_TOTAL = "120"
GROCERIES_PART = "62.40"
PHARMACY_PART = "18"
FIRST_ROW_ID = "fixture-demo-tx-01"
EARLIER_ROW_ID = "fixture-demo-tx-04"
DRAFT_ID = "fixture-appstore-draft-1"


class DataError(Exception):
    pass


def convert(amount, language):
    """`amount` (USD string) in the language's currency, rounded to its step, never below one step."""
    step = Decimal(str(language["step"]))
    value = (Decimal(amount) * Decimal(str(language["rate"])) / step).quantize(Decimal(1), ROUND_HALF_UP) * step
    return max(value, step)


def typed(value):
    """As typed on the keypad: whole amounts bare ("190"), others with cents ("38.50", like a price)."""
    if value == value.to_integral_value():
        return str(int(value))
    return str(value.quantize(Decimal("0.01")))


def plain(value):
    """Like `Amount.plainString()`, which row identifiers use: "4.8", "190"."""
    return format(value.normalize(), "f")


def budget_amount(amount, language):
    """Planned amounts stay round: two significant digits."""
    value = Decimal(amount) * Decimal(str(language["rate"]))
    digits = value.adjusted() - 1
    unit = Decimal(10) ** digits
    return (value / unit).quantize(Decimal(1), ROUND_HALF_UP) * unit


def translate(text, locale, language):
    if text is None:
        return None
    if text in language["texts"]:
        return language["texts"][text]
    if language["categoryLanguage"] == "en":
        return text
    raise DataError(f"{locale}: no translation of '{text}' in languages.json")


def localize(fixture, locale, language, category_names):
    data = json.loads(json.dumps(fixture))
    tag_names = dict(zip(TAGS, language["tags"]))
    for category in data["categories"]:
        names = category_names.get(category["id"])
        if not names or language["categoryLanguage"] not in names:
            raise DataError(f"{locale}: category '{category['id']}' has no '{language['categoryLanguage']}' name")
        category["name"] = names[language["categoryLanguage"]]
    for account in data["accounts"]:
        account["name"] = language["accounts"][ACCOUNT_IDS.index(account["id"])]
        account["currencyCode"] = language["currency"]
        if "initialBalance" in account:
            account["initialBalance"] = str(convert(account["initialBalance"], language))
    for item in data["transactions"] + data.get("favorites", []) + data.get("drafts", []):
        if "amount" in item:
            item["amount"] = str(convert(item["amount"], language))
        if "toAmount" in item:
            # One currency for every account: the transfer arrives unchanged.
            item["toAmount"] = item["amount"]
        if "description" in item:
            item["description"] = translate(item["description"], locale, language)
        if "tags" in item:
            item["tags"] = [tag_names[tag] for tag in item["tags"]]
        for part in item.get("parts", []):
            part["amount"] = str(convert(part["amount"], language))
    for line in data.get("budgetLines", []):
        line["amount"] = str(budget_amount(line["amount"], language))
        line["currencyCode"] = language["currency"]
    return data


def values(locale, language, store, drafts, out, category_names):
    by_id = {item["id"]: item for item in store["transactions"]}
    draft = next(item for item in drafts["drafts"] if item["id"] == DRAFT_ID)
    name = lambda category_id: category_names[category_id][language["categoryLanguage"]]
    return {
        "locale": locale,
        "appLanguage": language["appLanguage"],
        "appleLocale": language["locale"],
        "fixture": str(out / "appstore.fixture.json"),
        "draftsFixture": str(out / "appstore-drafts.fixture.json"),
        "amount": typed(convert(ADD_AMOUNT, language)),
        "category": name("groceries"),
        "note": language["note"],
        "firstRowAmount": plain(Decimal(by_id[FIRST_ROW_ID]["amount"])),
        "earlierRowAmount": plain(Decimal(by_id[EARLIER_ROW_ID]["amount"])),
        "transcript": language["transcript"],
        "receiptTotal": typed(convert(RECEIPT_TOTAL, language)),
        "groceriesPart": typed(convert(GROCERIES_PART, language)),
        "pharmacyPart": typed(convert(PHARMACY_PART, language)),
        "pharmacy": name("pharmacy"),
        "clothing": name("clothing"),
        "draftAmount": plain(Decimal(draft["amount"])),
    }


def main(argv):
    if len(argv) < 2:
        print(__doc__, file=sys.stderr)
        return 2
    out_root = Path(argv[1]).resolve()
    languages = json.loads((HERE / "languages.json").read_text())["languages"]
    wanted = argv[2:] or list(languages)
    unknown = [locale for locale in wanted if locale not in languages]
    if unknown:
        print(f"Unknown store language(s): {', '.join(unknown)}", file=sys.stderr)
        return 1
    store = json.loads((FIXTURES / "appstore.fixture.json").read_text())
    drafts = json.loads((FIXTURES / "appstore-drafts.fixture.json").read_text())
    category_names = {item["id"]: item["name"] for item in json.loads(DEFAULT_CATEGORIES.read_text())}
    try:
        for locale in wanted:
            language = languages[locale]
            out = out_root / locale
            out.mkdir(parents=True, exist_ok=True)
            local_store = localize(store, locale, language, category_names)
            local_drafts = localize(drafts, locale, language, category_names)
            for name, data in [("appstore", local_store), ("appstore-drafts", local_drafts)]:
                (out / f"{name}.fixture.json").write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
            result = values(locale, language, local_store, local_drafts, out, category_names)
            (out / "values.json").write_text(json.dumps(result, indent=2, ensure_ascii=False) + "\n")
    except DataError as error:
        print(error, file=sys.stderr)
        return 1
    print(f"Wrote data for {len(wanted)} language(s) to {out_root}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
