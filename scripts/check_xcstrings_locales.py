#!/usr/bin/env python3
r"""Checks that every translatable key in every `.xcstrings` catalog has all supported locales.

Usage: python3 -I scripts/check_xcstrings_locales.py

Per key it checks:
- all LOCALES are present (no English fallback at runtime),
- plural variants carry the plural categories the locale needs (`sr-Latn`: one, few, other),
- format specifiers (`%@`, `%lld`, `%1$@`) and `${...}` parameters match the English text,
- no translated value is empty,
- a shared string with plural forms takes its count through interpolation (`defaultValue: "\(count) rows"`): on
  Android `localizedStringWithFormat` puts the catalog's raw plural pattern on screen (KEEP-146).

Skipped on purpose:
- entries without any localization (Xcode leaves the English text of a SwiftUI literal as a key),
- `AppShortcuts.xcstrings` for locales Siri doesn't support (see ADR 0035 and KEEP-101 notes),
- `shouldTranslate: false` keys.
"""

import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import xcstrings_io  # noqa: E402

LOCALES = ["en", "en-GB", "pt-BR", "ru", "de", "es", "fr", "it", "pt", "nl", "sv", "nb", "da", "fi", "pl", "cs",
           "sk", "uk", "ro", "hu", "sr-Latn"]
# Locales Siri can't use for App Shortcuts phrases; `AppShortcuts.xcstrings` is not required to have them.
NO_SIRI = {"sr-Latn"}
PLURAL_CATEGORIES = {"sr-Latn": {"one", "few", "other"}}
DEFAULT_PLURAL_CATEGORIES = {"one", "other"}

APP_CONSTANTS = os.path.join(xcstrings_io.REPO, "shared", "Core", "Assets", "Sources", "Assets", "AppConstants.swift")
NAME_TOKEN = "{appName}"
# The strings the system reads without running our code can't use the token and hold the name itself; a
# unit test of the app keeps them equal to `AppConstants.name`. `InfoPlist.xcstrings` is skipped as a whole,
# `Localizable.xcstrings` of the app target only for the App Intent text.
STATIC_NAME_FILES = {"InfoPlist.xcstrings"}
STATIC_NAME_KEYS = {"walletPayment.intent.description"}
ENGLISH = ("en", "en-GB")

SPECIFIER_RE = re.compile(r"%(?:\d+\$)?(?:l{0,2}[dDuUxXfFeEgGcCsS@])|%%|\$\{[A-Za-z0-9_]+\}")

# `String(localized: "key", defaultValue: "text"`, on one line or several.
LOCALIZED_RE = re.compile(r'localized:\s*"([^"]+)"\s*,\s*defaultValue:\s*"((?:[^"\\]|\\.)*)"')


def values(localization):
    """Yields every text of one localization: a plain string, plural variants or a string set."""
    if "stringUnit" in localization:
        yield None, localization["stringUnit"].get("value", "")
    elif "stringSet" in localization:
        for text in localization["stringSet"].get("values", []):
            yield None, text
    elif "variations" in localization:
        for category, inner in localization["variations"].get("plural", {}).items():
            yield category, inner.get("stringUnit", {}).get("value", "")


def specifiers(texts):
    found = []
    for text in texts:
        found.extend(SPECIFIER_RE.findall(text))
    return sorted(found)


def app_name():
    with open(APP_CONSTANTS, encoding="utf-8") as handle:
        match = re.search(r'static let name = "([^"]+)"', handle.read())
    return match.group(1) if match else None


def name_errors(path, key, locale, localization, name, where):
    """A string holds the app's name only through the token, except the ones the system reads statically.

    In English a sentence may start with the verb "Keep" ("Keep this month"), which isn't the name."""
    in_app_target = os.path.basename(os.path.dirname(path)) == "Keep"
    if in_app_target and (os.path.basename(path) in STATIC_NAME_FILES or key in STATIC_NAME_KEYS):
        return []
    word = re.compile(r"\b" + re.escape(name) + r"\b")
    errors = []
    for _, text in values(localization):
        if locale in ENGLISH:
            text = re.sub(r"(^|[.!?…]\s+)" + re.escape(name) + r"\b", r"\1", text)
        if word.search(text):
            errors.append(f"{where}: holds the app name '{name}'; use {NAME_TOKEN} (resolved by resolvingAppName())")
    return errors


def check_catalog(path):
    errors = []
    data, _ = xcstrings_io.load(path)
    is_shortcuts = os.path.basename(path) == "AppShortcuts.xcstrings"
    name = os.path.relpath(path, xcstrings_io.REPO)
    app = app_name()
    for key, entry in data["strings"].items():
        localizations = entry.get("localizations")
        if entry.get("shouldTranslate") is False or not localizations or "en" not in localizations:
            continue
        if key.startswith("CFBundle"):
            # The app name isn't translated (state "new" in the catalog, same in every locale).
            continue
        english = [text for _, text in values(localizations["en"])]
        for locale in LOCALES:
            if is_shortcuts and locale in NO_SIRI:
                continue
            where = f"{name}: {key!r} [{locale}]"
            localization = localizations.get(locale)
            if localization is None:
                errors.append(f"{where}: missing")
                continue
            if app and not is_shortcuts:
                errors.extend(name_errors(path, key, locale, localization, app, where))
            pairs = list(values(localization))
            if not pairs or any(not text.strip() for _, text in pairs):
                errors.append(f"{where}: empty")
                continue
            if "variations" in localization:
                needed = PLURAL_CATEGORIES.get(locale, DEFAULT_PLURAL_CATEGORIES)
                have = {category for category, _ in pairs}
                if not needed <= have:
                    errors.append(f"{where}: plural categories {sorted(have)}, need {sorted(needed)}")
            if specifiers(text for _, text in pairs[:1]) != specifiers(english[:1]) and "variations" not in localization:
                errors.append(f"{where}: placeholders differ from English")
    errors.extend(plural_format_errors(path, data["strings"]))
    return errors


def plural_format_errors(path, strings):
    """Plural keys of a shared package whose accessor passes the count to a format string."""
    shared = os.path.join(xcstrings_io.REPO, "shared") + os.sep
    plural = {key for key, entry in strings.items()
              if any("plural" in localization.get("variations", {})
                     for localization in entry.get("localizations", {}).values())}
    if not path.startswith(shared) or not plural:
        return []
    errors = []
    target = os.path.dirname(os.path.dirname(path))
    for folder, _, files in os.walk(target):
        for file in sorted(name for name in files if name.endswith(".swift")):
            source = os.path.join(folder, file)
            with open(source, encoding="utf-8") as handle:
                text = handle.read()
            for match in LOCALIZED_RE.finditer(text):
                if match[1] in plural and SPECIFIER_RE.search(match[2]):
                    line = text.count("\n", 0, match.start()) + 1
                    errors.append(f"{os.path.relpath(source, xcstrings_io.REPO)}:{line}: {match[1]!r} has plural forms: "
                                  "interpolate the count in defaultValue, a format string shows the raw pattern on Android")
    return errors


def main():
    errors = []
    paths = xcstrings_io.catalog_paths()
    for path in paths:
        errors.extend(check_catalog(path))
    for error in errors:
        print(error)
    print(f"{len(errors)} problems in {len(paths)} catalogs")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
