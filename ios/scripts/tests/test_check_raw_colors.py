"""Tests of scripts/check_raw_colors.py.

Run from ios/: python3 -I -m unittest discover -s scripts/tests -t scripts/tests
"""

import importlib.util
import io
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

SCRIPT = Path(__file__).resolve().parent.parent / "check_raw_colors.py"
_spec = importlib.util.spec_from_file_location("check_raw_colors", SCRIPT)
raw_colors = importlib.util.module_from_spec(_spec)
sys.modules["check_raw_colors"] = raw_colors
_spec.loader.exec_module(raw_colors)


def lines_flagged(source: str) -> list[int]:
    return [number for number, _ in raw_colors.findings_in_text(source)]


class FindingsInTextTests(unittest.TestCase):
    def test_colors_built_from_components_names_or_platform_colors(self):
        for line in (
            "let c = Color(red: 1, green: 0, blue: 0)",
            "let c = Color(white: 0.5)",
            "let c = Color(hue: 0.1, saturation: 1, brightness: 1)",
            'let c = Color(hex: "FF0000")',
            "let c = Color(uiColor: .systemBackground)",
            "let c = Color(.sRGB, red: 1, green: 0, blue: 0)",
            "let c = Color(.systemGray)",
            'let c = Color("Primary")',
            "let c = UIColor(red: 1, green: 0, blue: 0, alpha: 1)",
            'let c = UIColor(named: "Primary")',
        ):
            with self.subTest(line=line):
                self.assertEqual(lines_flagged(line), [1])

    def test_system_colors(self):
        for line in (
            "Text(x).foregroundColor(Color.red)",
            "Text(x).foregroundStyle(Color.primary)",
            "view.layer.shadowColor = UIColor.black.cgColor",
            "view.backgroundColor = UIColor.systemBackground",
            "label.textColor = UIColor.secondaryLabel",
            "Color.black.opacity(0.4)",
        ):
            with self.subTest(line=line):
                self.assertEqual(lines_flagged(line), [1])

    def test_system_color_shorthands(self):
        for line in (
            ".foregroundStyle(.red)",
            ".foregroundStyle(.secondary)",
            ".tint(.green)",
            ".fill(.gray)",
            ".background(.white)",
            ".shadow(color: .black.opacity(0.15), radius: 10)",
            "Label(x).listRowBackground(.blue)",
        ):
            with self.subTest(line=line):
                self.assertEqual(lines_flagged(line), [1])

    def test_hex_literals(self):
        self.assertEqual(lines_flagged('let hex = "#FF6B6B"'), [1])
        self.assertEqual(lines_flagged('let hex = "#FF6B6B80"'), [1])

    def test_tokens_and_allowed_forms_pass(self):
        source = "\n".join((
            ".foregroundColor(AppColors.Text.primary)",
            ".background(AppColors.Background.surface)",
            ".tint(AppColors.accent)",
            "UIColor(AppColors.Background.sheet)",
            "Color.clear.contentShape(Rectangle())",
            "view.backgroundColor = UIColor.clear",
            "ColorToken.accent.color",
            ".fill(.tint)",
            ".foregroundStyle(.tint)",
            "let redTotal = total.red",
            'let id = "#tag"',
            'let code = "#12345"',
        ))
        self.assertEqual(lines_flagged(source), [])

    def test_comments_are_not_checked(self):
        source = "\n".join((
            "// Color.red was the old expense color",
            "/// Use AppColors instead of Color.black",
            "/* Color(red: 1, green: 0, blue: 0)",
            "   UIColor.black */",
            "let x = 1 // .tint(.green) used to be here",
        ))
        self.assertEqual(lines_flagged(source), [])

    def test_code_after_a_closed_block_comment_is_checked(self):
        self.assertEqual(lines_flagged("/* note */ .tint(.green)"), [1])

    def test_comment_marker_inside_a_string_is_not_a_comment(self):
        self.assertEqual(lines_flagged('let url = "https://example.com"; Text(url).foregroundStyle(.red)'), [1])

    def test_exemption_on_the_line_or_the_line_above(self):
        source = "\n".join((
            "shadow = UIColor.black.cgColor // raw-color: UIKit layer shadow, no token",
            "// raw-color: system dimming that matches UIKit's",
            "Color.black.opacity(0.4)",
            "Color.black.opacity(0.4)",
        ))
        self.assertEqual(lines_flagged(source), [4])

    def test_exemption_needs_a_reason(self):
        self.assertEqual(lines_flagged("Color.black // raw-color:"), [1])

    def test_one_finding_per_line(self):
        findings = raw_colors.findings_in_text(".foregroundStyle(.red).background(Color.blue)")
        self.assertEqual(len(findings), 1)


class CheckTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        for relative in raw_colors.SCAN_ROOTS:
            (self.root / relative).mkdir(parents=True)

    def write(self, relative: str, text: str) -> None:
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")

    def test_reports_path_and_line(self):
        self.write("shared/Features/Tags/Sources/Tags/TagsView.swift", "import SwiftUI\n.tint(.green)\n")
        self.assertEqual(
            raw_colors.check(self.root),
            ["shared/Features/Tags/Sources/Tags/TagsView.swift:2: system color shorthand: .tint(.green"],
        )

    def test_scans_every_root(self):
        for relative in (
            "shared/Features/A/Sources/A/V.swift",
            "ios/Packages/Services/B/Sources/B/V.swift",
            "ios/Packages/App/AppUI/Sources/AppUI/V.swift",
            "shared/Core/CoreUI/Sources/CoreUI/Components/V.swift",
            "ios/Keep/V.swift",
            "ios/Packages/Features/C/Sources/C/V.swift",
            "shared/Services/D/Sources/D/V.swift",
            "android/Sources/LocalFileStorage/V.swift",
            "android/Sources/DocumentFileStorage/V.swift",
            "android/Sources/ReminderAlarms/V.swift",
            "android/Sources/SpeechInput/V.swift",
            "android/Sources/UsageReporting/V.swift",
        ):
            self.write(relative, "Color.red\n")
        self.assertEqual(len(raw_colors.check(self.root)), len(raw_colors.SCAN_ROOTS))

    def test_skips_tests_design_system_and_other_packages(self):
        self.write("shared/Features/A/Tests/ATests/VTests.swift", "Color.red\n")
        self.write("shared/Core/CoreUI/Sources/CoreUI/DesignSystem/AppColors.swift", "Color(uiColor: .label)\n")
        self.write("shared/Support/PreviewMocks/Sources/PreviewMocks/Data.swift", 'let c = "#1A73E8"\n')
        self.write("shared/Features/A/.build/checkouts/Dep/Sources/X.swift", "Color.red\n")
        self.assertEqual(raw_colors.check(self.root), [])

    def test_missing_root_is_an_error(self):
        (self.root / "ios/Keep").rmdir()
        with self.assertRaises(raw_colors.ScanError):
            raw_colors.check(self.root)

    def test_unreadable_file_is_an_error(self):
        self.write("ios/Keep/Bad.swift", "")
        (self.root / "ios/Keep/Bad.swift").write_bytes(b"\xff\xfe\x00bad")
        with self.assertRaises(raw_colors.ScanError):
            raw_colors.check(self.root)


class MainTests(unittest.TestCase):
    def run_main(self, root: Path) -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with mock.patch.object(sys, "argv", ["check_raw_colors.py", "--root", str(root)]), \
                redirect_stdout(out), redirect_stderr(err):
            code = raw_colors.main()
        return code, out.getvalue(), err.getvalue()

    def make_root(self) -> Path:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        root = Path(tmp.name).resolve()
        for relative in raw_colors.SCAN_ROOTS:
            (root / relative).mkdir(parents=True)
        return root

    def test_clean_codebase_exits_0_silently(self):
        self.assertEqual(self.run_main(self.make_root()), (0, "", ""))

    def test_findings_exit_1(self):
        root = self.make_root()
        (root / "ios/Keep/V.swift").write_text("Color.red\n", encoding="utf-8")
        code, out, _ = self.run_main(root)
        self.assertEqual(code, 1)
        self.assertIn("ios/Keep/V.swift:1: system color: Color.red", out)

    def test_scan_error_exits_2(self):
        root = self.make_root()
        (root / "ios/Keep").rmdir()
        code, out, err = self.run_main(root)
        self.assertEqual((code, out), (2, ""))
        self.assertIn("scan root missing", err)


if __name__ == "__main__":
    unittest.main()
