"""The `sf_symbol_literal` SwiftLint rule (ios/.swiftlint.yml): app chrome draws Phosphor glyphs, not SF Symbols."""

import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

CONFIG = Path(__file__).resolve().parents[2] / ".swiftlint.yml"


def violations(source: str, name: str = "Probe.swift") -> list[str]:
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / name
        path.write_text(source)
        result = subprocess.run(
            ["swiftlint", "lint", "--quiet", "--no-cache", "--config", str(CONFIG), str(path)],
            capture_output=True,
            text=True,
            check=False,
        )
    return [line for line in result.stdout.splitlines() if "sf_symbol_literal" in line]


@unittest.skipUnless(shutil.which("swiftlint"), "swiftlint is not installed")
class SFSymbolLiteralTests(unittest.TestCase):
    def test_sf_symbol_calls_are_flagged(self):
        for line in (
            'Image(systemName: "gear")',
            'UIImage(systemName: name)',
            'Label("Title", systemImage: "gear")',
            'Button("Title", systemImage: "gear") {}',
            'ContentUnavailableView("Title", systemImage: "gear")',
        ):
            with self.subTest(line=line):
                self.assertEqual(len(violations(f"import SwiftUI\n\nlet view = {line}\n")), 1)

    def test_glyph_calls_pass(self):
        for line in (
            "Image(icon: Icons.Settings.tags)",
            'Label("Title", icon: Icons.Settings.tags)',
            "// Image(systemName: \"gear\") was the SF Symbol",
        ):
            with self.subTest(line=line):
                self.assertEqual(violations(f"import SwiftUI\n\nlet view = {line}\n"), [])

    def test_the_helper_and_the_catalogue_icon_may_draw_sf_symbols(self):
        source = 'import SwiftUI\n\nlet view = Image(systemName: "faceid")\n'
        self.assertEqual(violations(source, "Image+Glyph.swift"), [])
        self.assertEqual(violations(source, "CatalogOrSystemIcon.swift"), [])


if __name__ == "__main__":
    unittest.main()
