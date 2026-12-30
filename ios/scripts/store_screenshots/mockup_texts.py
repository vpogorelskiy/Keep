#!/usr/bin/env python3
"""Texts for the Penpot App Store mockups in every store language.

The English boards on the Penpot page "App Store Screenshots" are the template. This script maps each of
their English texts to the text of another store language: interface strings from the app's string
catalogs, category names from DefaultCategories.json, captions and demo texts from languages.json, the
rest from mockup_extras.json. Amounts are converted to the language's currency (rate and step from
languages.json) and formatted like the app (format_amounts.swift), with sums recomputed from the
converted parts so every screen still adds up.

Usage (from ios/): python3 -I scripts/store_screenshots/mockup_texts.py <out.json> [locale...]
Output: {"<locale>": {"<key>": "<text>"}}. A key is "<board>:<English text>" for a text that depends on
its board (1 Shared … 7 Overview), otherwise the English text; "7:@compactTotal" is the donut total in
short form, for when the full amount doesn't fit.
"""
import glob
import json
import os
import subprocess
import sys
from decimal import ROUND_HALF_UP, Decimal

HERE = os.path.dirname(os.path.abspath(__file__))
IOS = os.path.dirname(os.path.dirname(HERE))
MINUS = "−"

# The English dataset (USD), as on the English boards.
ROWS_TODAY = {"Morning coffee": "4.50", "Lunch delivery": "15.00", "Metro": "2.50"}
SALARY, TRANSFER, SUPERMARKET = "5000", "1000", "64.30"
DRAFTS = {"Groceries": "23.40", "Restaurants & cafes": "6.50", "Shopping": "34.90", "City Parking": "8.00"}
FAVORITES = {"Coffee": "4.50", "Lunch": "15.00", "Transport": "2.50", "Gym": "50.00", "Streaming": "9.99",
             "Savings": "100.00"}
ADD_AMOUNT = "18.40"
SPLIT_TOTAL, SPLIT_PARTS = "120.00", {"Groceries": "62.40", "Books & education": "33.00"}
CATEGORIES = {"Food": "642.30", "Transport": "215.00", "Entertainment & lifestyle": "120.50",
              "Shopping": "98.20", "Health": "50.00"}
BUDGET_PLAN, SAVINGS_PLAN = "3100", "1500"
CATEGORY_PLANS = {"Food": "900", "Transport": "300", "Entertainment & lifestyle": "200"}
DAYS_LEFT = 22
MONTH = "2026-12"

# English demo texts → languages.json "texts" key, and category names in DefaultCategories.json.
DESCRIPTIONS = ["Morning coffee", "Lunch delivery", "Metro", "Supermarket", "Salary"]
CATEGORY_NAMES = ["Restaurants & cafes", "Takeaway & delivery", "Public transport", "Groceries", "Food",
                  "Entertainment & lifestyle", "Transport", "Shopping", "Health", "Books & education"]

# Plural category for the counts the boards show (CLDR).
PLURAL = {5: {"ru": "many", "uk": "many", "pl": "many", "ro": "few"},
          22: {"ru": "few", "uk": "few", "pl": "few"}}


def load_catalog():
    strings = {}
    for path in glob.glob(f"{IOS}/Packages/**/*.xcstrings", recursive=True) \
            + glob.glob(f"{IOS}/../shared/Packages/**/*.xcstrings", recursive=True) + glob.glob(f"{IOS}/Keep/*.xcstrings"):
        with open(path, encoding="utf-8") as f:
            for key, value in json.load(f).get("strings", {}).items():
                strings.setdefault(key, value)
    return strings


def load_categories():
    path = glob.glob(f"{IOS}/../shared/Packages/**/DefaultCategories.json", recursive=True)[0]
    with open(path, encoding="utf-8") as f:
        return {c["name"]["en"]: c["name"] for c in json.load(f)}


class Language:
    def __init__(self, tag, spec, extras, catalog, categories):
        self.tag, self.spec, self.extras = tag, spec, extras
        self.catalog, self.categories = catalog, categories
        self.app = spec["appLanguage"]
        self.rate, self.step = Decimal(str(spec["rate"])), Decimal(str(spec["step"]))
        self.requests, self.texts = [], {}

    # Strings

    def ui(self, key, count=None):
        entry = self.catalog.get(key)
        if entry is None:
            sys.exit(f"{self.tag}: no string {key}")
        loc = entry.get("localizations", {})
        unit = loc.get(self.app) or loc.get(self.app.split("-")[0]) or loc.get("en")
        if unit is None:
            sys.exit(f"{self.tag}: {key} has no {self.app} or en text")
        if "variations" in unit:
            forms = unit["variations"]["plural"]
            form = PLURAL.get(count, {}).get(self.app, "other")
            unit = forms.get(form) or forms["other"]
        return unit["stringUnit"]["value"]

    def fill(self, template, *args):
        for i, arg in enumerate(args, 1):
            template = template.replace(f"%{i}$@", arg).replace(f"%{i}$lld", arg)
        for arg in args:
            template = template.replace("%@", arg, 1).replace("%lld", arg, 1)
        return template

    def category(self, name):
        names = self.categories[name]
        return names.get(self.spec["categoryLanguage"], names["en"])

    def upper(self, text):
        return text.upper()

    # Amounts

    def convert(self, usd, significant=None):
        value = Decimal(usd) * self.rate
        if significant:
            exp = value.adjusted() - significant + 1
            return value.scaleb(-exp).quantize(Decimal(1), ROUND_HALF_UP).scaleb(exp)
        return (value / self.step).quantize(Decimal(1), ROUND_HALF_UP) * self.step

    def amount(self, value, kind="cur"):
        rid = f"{kind}:{value}"
        self.requests.append({"id": rid, "locale": self.spec["locale"], "currency": self.spec["currency"],
                              "value": str(value), "kind": kind})
        return lambda formatted: formatted[rid]

    def plain(self, value):
        return str(int(value)) if self.step >= 1 else f"{value:.2f}"


def build(lang):
    """Returns {key: text or formatter-callback}."""
    t, cur, out = lang, lang.amount, {}
    card, _, savings = lang.spec["accounts"]
    work, family, _, vacation = lang.spec["tags"]
    caption = lang.spec["captions"]
    extra = lang.extras
    texts = lang.spec.get("texts", {})
    describe = {d: texts.get(d, d) for d in DESCRIPTIONS}
    cats = {c: t.category(c) for c in CATEGORY_NAMES}
    details = lambda a, b: t.fill(t.ui("common.subtitle.details"), a, b)  # noqa: E731

    def neg(value):
        f = cur(value)
        return lambda formatted: MINUS + f(formatted)

    def pos(value):
        f = cur(value)
        return lambda formatted: "+" + f(formatted)

    c = t.convert
    today = {k: c(v) for k, v in ROWS_TODAY.items()}
    salary, transfer, supermarket = c(SALARY), c(TRANSFER), c(SUPERMARKET)
    categories = {k: c(v) for k, v in CATEGORIES.items()}
    spent = sum(categories.values())
    drafts = {k: c(v) for k, v in DRAFTS.items()}
    favorites = {k: c(v) for k, v in FAVORITES.items()}
    split_total = c(SPLIT_TOTAL)
    split_parts = {k: c(v) for k, v in SPLIT_PARTS.items()}
    assigned = sum(split_parts.values())
    plan, savings_plan = c(BUDGET_PLAN, 2), c(SAVINGS_PLAN, 2)
    category_plans = {k: c(v, 2) for k, v in CATEGORY_PLANS.items()}
    whole = lambda v: v.quantize(Decimal(1), ROUND_HALF_UP)  # noqa: E731
    spent_whole = whole(spent)
    left = plan - spent_whole

    # Captions
    out["One budget\nfor the family"] = caption["shared"]
    out["Synced through your own iCloud Drive"] = caption["sharedLine"]
    out["Add an expense\nin seconds"] = caption["addExpense"]
    out["Just say what\nyou spent"] = caption["voice"]
    out["One receipt,\nmany categories"] = caption["split"]
    out["Apple Pay purchases,\nready to confirm"] = caption["drafts"]
    out["iOS 27 or later"] = caption["draftsLine"]
    out["Plan your\nmonth"] = caption["budget"]
    out["See where\nit goes"] = caption["overview"]

    # Shared interface
    month = t.amount(MONTH, "month")
    out["December 2026"] = month
    out["Transactions"] = t.ui("common.transactions_title")
    out["Total"] = t.ui("transactions.total")
    out["7:Total"] = extra.get("totalCaption", t.ui("transactions.total"))
    out["Income"] = t.ui("transactions.summary.income")
    out["Expenses"] = t.ui("transactions.summary.expenses")
    out["7:Income"] = t.ui("overview.type.income")
    out["7:Expenses"] = t.ui("overview.type.expense")
    out["2:Income"] = t.ui("transactions.type.income")
    out["Expense"] = t.ui("transactions.type.expense")
    out["Transfer"] = t.ui("transactions.type.transfer")
    out["TODAY"] = t.upper(t.ui("transactions.today"))
    out["YESTERDAY"] = t.upper(t.ui("transactions.yesterday"))
    out["Today"] = t.ui("transactions.today")
    out["DRAFTS"] = t.upper(t.ui("transactions.drafts"))
    out["Note"] = t.ui("transactions.form.notesPlaceholder")
    out["Save Expense"] = t.ui("transactions.form.saveExpense")
    out["Save"] = t.ui("transactions.form.save")
    out["USD"] = lang.spec["currency"]
    out["Favorites"] = t.ui("favorites.title")
    out["Edit"] = t.ui("common.edit")
    out["Grid"] = t.ui("favorites.segment.grid")
    out["List"] = t.ui("favorites.segment.list")
    out["Any amount"] = t.ui("common.any_amount")
    out["New Favorite"] = t.ui("common.new_favorite")
    out["Listening · 0:04"] = t.fill(t.ui("voiceInput.status.listening"), "0:04")
    out["Cancel"] = t.ui("common.cancel")
    out["Done"] = t.ui("common.done")
    out["Split Transaction"] = t.ui("transactions.split.title")
    out["SPLIT BY CATEGORY"] = t.upper(t.ui("transactions.split.header"))
    out["Assign remaining"] = t.ui("transactions.split.assignRemaining")
    out["Choose a category"] = t.ui("transactions.split.assignRemainingSubtitle")
    out["Add category"] = t.ui("transactions.split.addCategory")
    out["Budget"] = t.ui("budgets.title")
    out["SPENDING"] = t.upper(t.ui("budgets.section_spending"))
    out["INCOME"] = t.upper(t.ui("budgets.section_income"))
    out["SAVINGS"] = t.upper(t.ui("budgets.section_savings"))
    out["6:BY CATEGORY"] = t.upper(t.ui("budgets.section_by_category"))
    out["7:BY CATEGORY"] = t.upper(t.ui("overview.byCategory"))
    out["spent"] = t.ui("budgets.spent")
    out["plan"] = t.ui("budgets.plan_caption")
    out["received"] = t.ui("budgets.received_caption")
    out["expected"] = t.ui("budgets.expected_caption")
    out["saved so far"] = t.ui("budgets.saved_so_far")
    out["left"] = t.ui("budgets.left_word")
    out["Overview"] = t.ui("overview.title")
    out["5 categories"] = t.fill(t.ui("overview.categoryCount", 5), "5")

    # Demo data
    for d in DESCRIPTIONS:
        out[d] = describe[d]
    for name in CATEGORY_NAMES:
        out[name] = cats[name]
    out["Card"] = card
    out["Savings"] = savings
    out["Card → Savings"] = f"{card} → {savings}"
    out["Restaurants & cafes · Card"] = details(cats["Restaurants & cafes"], card)
    out["Takeaway & delivery · Card"] = details(cats["Takeaway & delivery"], card)
    out["Public transport · Card"] = details(cats["Public transport"], card)
    out["Groceries · Card"] = details(cats["Groceries"], card)
    out["family"], out["work"], out["vacation"] = family, work, vacation
    out["monthly"] = extra["monthly"]
    for name in ("Coffee", "Lunch", "Books", "Gym", "Streaming", "City Parking"):
        out[name] = extra[name]
    account = card if lang.app == "de" else card.lower()
    out["Groceries, forty-two eighty, card"] = f"{cats['Groceries']}, {extra['spokenAmount']}, {account}"

    # Amounts: Transactions (boards 1 and 5)
    out["$3,874.00"] = cur(salary - spent)
    out["+$5,000.00"] = pos(salary)
    out["−$1,126.00"] = neg(spent)
    out["−$22.00"] = neg(sum(today.values()))
    for name, english in (("Morning coffee", "−$4.50"), ("Lunch delivery", "−$15.00"), ("Metro", "−$2.50")):
        out[english] = neg(today[name])
    out["+$4,935.70"] = pos(salary - supermarket)
    out["$1,000.00"] = cur(transfer)
    out["−$64.30"] = neg(supermarket)
    for name, english in (("Groceries", "−$23.40"), ("Restaurants & cafes", "−$6.50"),
                          ("Shopping", "−$34.90"), ("City Parking", "−$8.00")):
        out[english] = neg(drafts[name])
    # Favorites (board 3)
    out["3:−$4.50"], out["3:−$15.00"], out["3:−$2.50"] = (neg(favorites[k]) for k in ("Coffee", "Lunch", "Transport"))
    out["−$50.00"] = neg(favorites["Gym"])
    out["−$9.99"] = neg(favorites["Streaming"])
    out["$100.00"] = cur(favorites["Savings"])
    # Add (board 2) and Split (board 4)
    out["18.40"] = t.plain(c(ADD_AMOUNT))
    out["120.00"] = t.plain(split_total)
    out["$95.40 of $120.00"] = (lambda a, b: lambda f: t.fill(t.ui("transactions.split.progress"), a(f), b(f)))(
        cur(assigned), cur(split_total))
    out["−$62.40"] = neg(split_parts["Groceries"])
    out["−$33.00"] = neg(split_parts["Books & education"])
    out["−$24.60"] = neg(split_total - assigned)
    # Budget (board 6)
    out["$1,126"] = cur(spent_whole, "cur0")
    out["$3,100"] = cur(plan, "cur0")
    out["$1,974 left"] = (lambda a: lambda f: t.fill(t.ui("budgets.line_left"), a(f)))(cur(left, "cur0"))
    per_day = whole(left / DAYS_LEFT)
    out["22 days left · $90 a day"] = (lambda a: lambda f: t.fill(t.ui("common.subtitle.details"),
                                                             t.fill(t.ui("budgets.days_left", DAYS_LEFT), str(DAYS_LEFT)),
                                                             t.fill(t.ui("budgets.per_day"), a(f))))(cur(per_day, "cur0"))
    out["$5,000"] = cur(whole(salary), "cur0")
    out["$3,874"] = cur(whole(salary) - spent_whole, "cur0")
    out["$1,500"] = cur(savings_plan, "cur0")
    for name, of_text, left_text in (("Food", "$642 of $900", "$258"), ("Transport", "$215 of $300", "$85"),
                                     ("Entertainment & lifestyle", "$121 of $200", "$79")):
        spent_line = whole(categories[name])
        out[of_text] = (lambda a, b: lambda f: t.fill(t.ui("budgets.amount_of_amount"), a(f), b(f)))(
            cur(spent_line, "cur0"), cur(category_plans[name], "cur0"))
        out[left_text] = cur(category_plans[name] - spent_line, "cur0")
    # Overview (board 7)
    out["$1,126.00"] = cur(spent)
    out["7:@compactTotal"] = cur(spent, "compact")
    for name, english, share in (("Food", "$642.30", "57%"), ("Transport", "$215.00", "19%"),
                                 ("Entertainment & lifestyle", "$120.50", "11%"), ("Shopping", "$98.20", "9%"),
                                 ("Health", "$50.00", "4%")):
        out[english] = cur(categories[name])
        out[share] = cur((categories[name] / spent).quantize(Decimal("0.01"), ROUND_HALF_UP), "pct")
    return out


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    with open(f"{HERE}/languages.json", encoding="utf-8") as f:
        languages = json.load(f)["languages"]
    with open(f"{HERE}/mockup_extras.json", encoding="utf-8") as f:
        extras = json.load(f)
    wanted = sys.argv[2:] or list(languages)
    catalog, categories = load_catalog(), load_categories()
    langs, built = [], {}
    for tag in wanted:
        if tag not in extras:
            sys.exit(f"{tag}: missing in mockup_extras.json")
        lang = Language(tag, languages[tag], extras[tag], catalog, categories)
        langs.append(lang)
        built[tag] = build(lang)
    requests = [r for lang in langs for r in lang.requests]
    for r in requests:
        r["id"] = f"{r['locale']}|{r['currency']}|{r['id']}"
    swift = subprocess.run(["xcrun", "swift", f"{HERE}/format_amounts.swift"], input=json.dumps(requests),
                           capture_output=True, text=True, check=True)
    formatted = json.loads(swift.stdout)
    result = {}
    for lang in langs:
        prefix = f"{lang.spec['locale']}|{lang.spec['currency']}|"
        view = {k[len(prefix):]: v for k, v in formatted.items() if k.startswith(prefix)}
        result[lang.tag] = {k: (v(view) if callable(v) else v) for k, v in built[lang.tag].items()}
    with open(sys.argv[1], "w", encoding="utf-8") as f:
        json.dump(result, f, ensure_ascii=False, indent=1)
    print(f"{len(result)} languages → {sys.argv[1]}")


if __name__ == "__main__":
    main()
