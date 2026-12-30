"""The tools that look for packages by path find them in ios/ and shared/ (ADR 0087): one that misses a folder still passes.

Run: python3 -I -m unittest discover -s scripts/tests -t scripts/tests
"""

import ast
import importlib.util
import re
import subprocess
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("xcstrings_io", REPO / "scripts/xcstrings_io.py")
xcstrings_io = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(xcstrings_io)


def tracked(*pathspec):
    listed = subprocess.run(["git", "-C", str(REPO), "ls-files", "--", *pathspec], check=True, capture_output=True, text=True)
    return listed.stdout.splitlines()


class PackageFolderTests(unittest.TestCase):
    def test_android_dependency_scripts_read_the_pins_of_the_packages_that_use_them(self):
        for script, package in (("build-automerge.sh", "AutomergeStore"), ("prepare-grdb.sh", "SQLiteStore")):
            with self.subTest(script):
                text = (REPO / "android/scripts" / script).read_text(encoding="utf-8")
                arguments = re.search(r'"ls-files", "-z", ([^\]]+)\]', text).group(1)
                files = tracked(*re.findall(r'"([^"]+)"', arguments))
                self.assertIn(f"shared/Packages/Services/{package}/Package.resolved", files)
                self.assertIn("ios/Keep.xcworkspace/xcshareddata/swiftpm/Package.resolved", files)

    def test_string_catalogs_of_both_folders_are_found(self):
        found = {Path(path).resolve().relative_to(REPO).as_posix() for path in xcstrings_io.catalog_paths()}
        expected = tracked("ios/Packages/*.xcstrings", "shared/Packages/*.xcstrings", "ios/Keep/*.xcstrings")
        self.assertTrue(any(path.startswith("shared/") for path in expected))
        self.assertEqual(set(expected) - found, set())

    def test_nightly_ships_a_change_in_the_app_or_a_shared_package_but_not_in_docs(self):
        fastfile = (REPO / "ios/fastlane/Fastfile").read_text(encoding="utf-8")
        pathspec = ast.literal_eval(re.search(r"^NIGHTLY_PATHSPEC = (\[.+\])\.freeze$", fastfile, re.MULTILINE).group(1))
        files = tracked(*pathspec)
        for prefix, ships in (("ios/Keep/", True), ("ios/Packages/", True), ("shared/Packages/", True), ("ios/doc/", False)):
            with self.subTest(prefix):
                self.assertEqual(any(path.startswith(prefix) for path in files), ships)

    def test_fastlane_finds_packages_in_both_folders(self):
        fastfile = (REPO / "ios/fastlane/Fastfile").read_text(encoding="utf-8")
        folders = re.search(r"^PACKAGE_DIRS = (.+)$", fastfile, re.MULTILINE).group(1)
        self.assertIn('File.join(IOS_ROOT, "Packages")', folders)
        self.assertIn('"shared", "Packages"', folders)


if __name__ == "__main__":
    unittest.main()
