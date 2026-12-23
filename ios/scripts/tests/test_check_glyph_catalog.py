"""ios/scripts/check_glyph_catalog.py: the committed glyph catalog must match the manifest."""

import importlib.util
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "check_glyph_catalog.py"
spec = importlib.util.spec_from_file_location("check_glyph_catalog", SCRIPT)
check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check)


def tree(root: Path, files: dict[str, str]) -> Path:
    for name, text in files.items():
        path = root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
    return root


class DifferencesTests(unittest.TestCase):
    def test_reports_missing_stale_and_changed(self):
        with tempfile.TemporaryDirectory() as a, tempfile.TemporaryDirectory() as b:
            fresh = tree(Path(a), {"x.symbolset/x.svg": "1", "y.symbolset/y.svg": "1", "Contents.json": "{}"})
            committed = tree(Path(b), {"x.symbolset/x.svg": "2", "z.symbolset/z.svg": "1", "Contents.json": "{}"})
            self.assertEqual(
                check.differences(fresh, committed),
                ["changed: x.symbolset/x.svg", "missing: y.symbolset", "stale: z.symbolset"],
            )

    def test_identical_trees_pass(self):
        with tempfile.TemporaryDirectory() as a, tempfile.TemporaryDirectory() as b:
            files = {"x.symbolset/x.svg": "1", "Contents.json": "{}"}
            self.assertEqual(check.differences(tree(Path(a), files), tree(Path(b), files)), [])


class CommittedCatalogTests(unittest.TestCase):
    def test_committed_catalog_is_current(self):
        self.assertEqual(check.main(), 0)


if __name__ == "__main__":
    unittest.main()
