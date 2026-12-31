#!/usr/bin/env python3
"""Keep raw colors out of app code: every color comes from the design tokens (`AppColors`, `ColorToken`).

Runs on the whole codebase, as part of `fastlane lint` and in Xcode Cloud (`ci_scripts/ci_post_clone.sh`).
Checks the Swift sources of features, services and the app shell in `shared/` and `ios/Packages`, CoreUI
outside `DesignSystem/`, the app target (`ios/Keep/`) and Android's storage modules. Not checked: `Tests/` folders,
CoreUI's `DesignSystem/` (where the tokens are defined), the Support packages (preview data) and the Android app.

Flagged, outside comments:
  1. A color built from components, a name or a platform color: `Color(red:…)`, `Color(white:…)`,
     `Color(hue:…)`, `Color(hex:…)`, `Color(uiColor:…)`, `Color(cgColor:…)`, `Color(.sRGB, …)`,
     `Color(.systemGray)`, `Color("Name")`, and `UIColor(red:…)`, `UIColor(white:…)`, `UIColor(named:…)`.
  2. A system color: `Color.red`, `Color.primary`, `UIColor.black`, `UIColor.systemBackground`,
     `UIColor.label`, …
  3. A system color passed as a shorthand: `.foregroundStyle(.red)`, `.tint(.green)`, `.fill(.gray)`,
     `.shadow(color: .black…)`, …
  4. A hex color literal: `"#RRGGBB"` or `"#RRGGBBAA"`.

`Color.clear` and `UIColor.clear` pass. A deliberate exception carries `// raw-color: <reason>` on the same line or
on the line above.

Prints `path:line: <what>` per finding and exits 1; exits 0 silently when there is none. A missing scan root or an
unreadable file exits 2: the check never reports "no issues" for code it didn't read.

Usage: check_raw_colors.py [--root REPO_DIR]
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SCAN_ROOTS = (
    "shared/Features", "shared/Services", "shared/Core/CoreUI/Sources",
    "ios/Packages/Features", "ios/Packages/Services", "ios/Packages/App", "ios/Keep",
    "android/Sources/DocumentFileStorage", "android/Sources/LocalFileStorage",
    "android/Sources/ReminderAlarms",
    "android/Sources/SpeechInput", "android/Sources/UsageReporting",
)
EXCLUDED_DIR_PARTS = {"Tests", "DesignSystem", "build", ".build", "DerivedData", "checkouts", "SourcePackages"}
EXEMPTION = re.compile(r"//\s*raw-color:\s*\S")

_SYSTEM_COLORS = (
    "red|orange|yellow|green|mint|teal|cyan|blue|indigo|purple|pink|brown|gray|grey|black|white|"
    "primary|secondary|tertiary|quaternary|accentColor|darkGray|lightGray|magenta"
)
_UIKIT_COLORS = r"system\w+|label|secondaryLabel|tertiaryLabel|quaternaryLabel|placeholderText|link|separator|" \
                r"opaqueSeparator|darkText|lightText|tintColor"

RULES: list[tuple[re.Pattern[str], str]] = [
    (re.compile(r"\bColor\(\s*(?:\.\w|\"|(?:red|white|hue|hex|uiColor|cgColor)\s*:)"),
     "Color built from components, a name or a platform color"),
    (re.compile(r"\bUIColor\(\s*(?:red|white|hue|named|displayP3Red|cgColor)\s*:"),
     "UIColor built from components or a name"),
    (re.compile(r"\b(?:SwiftUI\.)?Color\.(?:" + _SYSTEM_COLORS + r")\b"), "system color"),
    (re.compile(r"\bUIColor\.(?:" + _SYSTEM_COLORS + "|" + _UIKIT_COLORS + r")\b"), "system color"),
    (re.compile(r"\.(?:foregroundColor|foregroundStyle|tint|fill|stroke|background|border|accentColor|"
                r"listRowBackground|backgroundStyle|overlay|shadow)\(\s*(?:color:\s*)?\.(?:" + _SYSTEM_COLORS + r")\b"),
     "system color shorthand"),
    (re.compile(r"\bcolor:\s*\.(?:" + _SYSTEM_COLORS + r")\b"), "system color shorthand"),
    (re.compile(r"\"#[0-9A-Fa-f]{6}(?:[0-9A-Fa-f]{2})?\""), "hex color literal"),
]


class ScanError(Exception):
    """A root or file that couldn't be read."""


def code_part(line: str) -> str:
    """The line without a trailing `//` comment (one outside a string literal)."""
    in_string = False
    escaped = False
    for index, char in enumerate(line):
        if escaped:
            escaped = False
            continue
        if char == "\\":
            escaped = True
        elif char == '"':
            in_string = not in_string
        elif not in_string and line.startswith("//", index):
            return line[:index]
    return line


def findings_in_text(text: str) -> list[tuple[int, str]]:
    """(line number, description) of each raw color in `text`, outside comments and exempted lines."""
    found: list[tuple[int, str]] = []
    lines = text.splitlines()
    in_block_comment = False
    for number, line in enumerate(lines, start=1):
        code = line
        if in_block_comment:
            end = code.find("*/")
            if end < 0:
                continue
            code = code[end + 2:]
            in_block_comment = False
        while "/*" in code_part(code):
            start = code.find("/*")
            end = code.find("*/", start + 2)
            if end < 0:
                code = code[:start]
                in_block_comment = True
                break
            code = code[:start] + code[end + 2:]
        code = code_part(code)
        if not code.strip():
            continue
        previous = lines[number - 2] if number > 1 else ""
        if EXEMPTION.search(line) or EXEMPTION.search(previous):
            continue
        for pattern, description in RULES:
            match = pattern.search(code)
            if match:
                found.append((number, f"{description}: {match.group(0).strip()}"))
                break
    return found


def swift_files(root: Path) -> list[Path]:
    files: list[Path] = []
    for relative in SCAN_ROOTS:
        base = root / relative
        if not base.is_dir():
            raise ScanError(f"scan root missing: {base}")
        for path in sorted(base.rglob("*.swift")):
            parts = set(path.relative_to(base).parts[:-1])
            if parts & EXCLUDED_DIR_PARTS:
                continue
            files.append(path)
    return files


def check(root: Path) -> list[str]:
    report: list[str] = []
    for path in swift_files(root):
        try:
            text = path.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError) as error:
            raise ScanError(f"can't read {path}: {error}") from error
        for number, description in findings_in_text(text):
            report.append(f"{path.relative_to(root)}:{number}: {description}")
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description="Keep raw colors out of app code (use AppColors tokens)")
    parser.add_argument("--root", type=Path, default=REPO_ROOT, help="the repo's root")
    args = parser.parse_args()
    try:
        report = check(args.root.resolve())
    except ScanError as error:
        print(f"check_raw_colors: {error}", file=sys.stderr)
        return 2
    if report:
        print("Raw colors: use AppColors tokens (design/DESIGN_TOKENS.md), or add `// raw-color: <reason>`.")
        print("\n".join(report))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
