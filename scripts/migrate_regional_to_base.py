#!/usr/bin/env python3
"""
Migrate xcstrings from regional locale codes back to base language codes.

Regional codes added in the previous pass matched only devices with that
exact language+region combo. A device with 'ru' language + 'RS' region
(ru-RS) would not match 'ru-RU' and fell back to English.

Strategy:
  - Remove newly-added regional entries for non-English, non-pt-BR locales.
  - Keep 'en-GB' (British spelling) and 'pt-BR' (meaningfully different from pt).
  - Remove 'en-US' (redundant: source language is already 'en').
  - For each removed regional entry, add the translation under the base code
    if that base code doesn't already exist for that key.
"""

import json
import os
import sys

XCSTRINGS_PATH = os.path.join(
    os.path.dirname(__file__),
    "../shared/Packages/Core/Assets/Sources/Assets/Resources/Localizable.xcstrings",
)

# Maps the regional code we want to remove -> base code to promote to
# None means "just remove, don't add base code" (en-US is redundant with 'en')
REGIONAL_TO_BASE = {
    "en-US":  None,       # source 'en' already covers this
    "de-DE":  "de",
    "es-ES":  "es",
    "fr-FR":  "fr",
    "it-IT":  "it",
    "pt-PT":  "pt",
    "nl-NL":  "nl",
    "sv-SE":  "sv",
    "nb-NO":  "nb",
    "da-DK":  "da",
    "fi-FI":  "fi",
    "pl-PL":  "pl",
    "cs-CZ":  "cs",
    "sk-SK":  "sk",
    "uk-UA":  "uk",
    "ru-RU":  "ru",
    "ro-RO":  "ro",
    "hu-HU":  "hu",
    # en-GB and pt-BR intentionally NOT listed here — they stay as regional codes
}


def load():
    with open(XCSTRINGS_PATH, "r", encoding="utf-8") as f:
        return json.load(f)


def save(data):
    with open(XCSTRINGS_PATH, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")


def migrate(data):
    promoted = 0
    removed = 0
    skipped_existing = 0

    for key, entry in data["strings"].items():
        locs = entry.get("localizations")
        if not locs:
            continue

        for regional, base in REGIONAL_TO_BASE.items():
            if regional not in locs:
                continue  # this regional code not present, nothing to do

            regional_entry = locs[regional]

            if base is not None:
                if base in locs:
                    # Base code already has a translation — don't overwrite,
                    # just remove the redundant regional entry.
                    skipped_existing += 1
                else:
                    # Promote: copy regional entry under base code.
                    locs[base] = regional_entry
                    promoted += 1

            # Remove the regional entry.
            del locs[regional]
            removed += 1

    print(f"  Removed {removed} regional entries.")
    print(f"  Promoted {promoted} entries to base language code.")
    print(f"  Skipped {skipped_existing} (base code already existed).")
    return data


if __name__ == "__main__":
    print(f"File: {os.path.abspath(XCSTRINGS_PATH)}")
    data = load()
    print(f"Loaded {len(data['strings'])} string keys.")
    data = migrate(data)
    save(data)
    print("Done.")
