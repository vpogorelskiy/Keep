"""Run from the repo root: python3 -m unittest discover -s android/scripts/tests"""

import struct
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import check_bundle  # noqa: E402

MB = check_bundle.MB


def elf(*alignments, bits=64):
    """An ELF header and one PT_LOAD program header per alignment, plus one of another type."""
    header = bytearray(64)
    header[:5] = b"\x7fELF" + bytes([2 if bits == 64 else 1])
    struct.pack_into("<Q", header, 32, 64)
    struct.pack_into("<HH", header, 54, 56, len(alignments) + 1)
    segments = [(check_bundle.PT_LOAD, alignment) for alignment in alignments] + [(4, 4)]
    return bytes(header) + b"".join(struct.pack("<IIQQQQQQ", kind, 0, 0, 0, 0, 0, 0, align) for kind, align in segments)


class CheckBundleTests(unittest.TestCase):
    def bundle(self, files):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        path = Path(folder.name) / "app.aab"
        with zipfile.ZipFile(path, "w") as archive:
            for name, data in files.items():
                archive.writestr(name, data)
        return path

    def test_install_size_counts_shared_files_and_one_abi(self):
        path = self.bundle({
            "base/dex/classes.dex": b"x" * 10,
            "base/lib/arm64-v8a/a.so": b"x" * 100,
            "base/lib/armeabi-v7a/a.so": b"x" * 50,
            "BUNDLE-METADATA/symbols": b"x" * 1000,
        })
        self.assertEqual(check_bundle.install_sizes(path), {"arm64-v8a": 110, "armeabi-v7a": 60})

    def test_budget(self):
        budget = {"arm64-v8a": {"install_mb": 100, "download_mb": 30}}
        self.assertEqual(check_bundle.budget_problems(budget, {"arm64-v8a": 100 * MB}, {"arm64-v8a": 30 * MB}), [])
        over = check_bundle.budget_problems(budget, {"arm64-v8a": 101 * MB}, {"arm64-v8a": 31 * MB})
        self.assertEqual(len(over), 2)
        self.assertIn("101.0 MB, over the budget of 100.0 MB", over[0])

    def test_budget_with_an_abi_missing_on_either_side(self):
        budget = {"arm64-v8a": {"install_mb": 100, "download_mb": 30}}
        self.assertEqual(len(check_bundle.budget_problems(budget, {}, {})), 2)
        problems = check_bundle.budget_problems({}, {"x86_64": 1}, {"x86_64": 1})
        self.assertEqual(problems, ["x86_64 has no budget in size-budget.json"])

    def test_alignment(self):
        self.assertEqual(check_bundle.load_alignments(elf(0x4000, 0x10000)), [0x4000, 0x10000])
        self.assertIsNone(check_bundle.load_alignments(elf(0x1000, bits=32)))
        path = self.bundle({
            "base/lib/arm64-v8a/good.so": elf(0x4000),
            "base/lib/arm64-v8a/old.so": elf(0x4000, 0x1000),
            "base/lib/arm64-v8a/text.so": b"not a library",
            "base/lib/armeabi-v7a/old.so": elf(0x1000, bits=32),
        })
        found = check_bundle.misaligned_libraries(path)
        self.assertEqual([line.split(":")[0] for line in found],
                         ["base/lib/arm64-v8a/old.so", "base/lib/arm64-v8a/text.so"])

    def test_download_sizes(self):
        text = "ABI,MIN,MAX\narm64-v8a,10,20\narmeabi-v7a,5,8\n"
        self.assertEqual(check_bundle.parse_download_sizes(text), {"arm64-v8a": 20, "armeabi-v7a": 8})
        with self.assertRaises(check_bundle.CheckError):
            check_bundle.parse_download_sizes("nothing")

    def test_fingerprints(self):
        value = ":".join(["AB"] * 32)
        self.assertEqual(check_bundle.fingerprints(f"\t SHA1: 00\n\t SHA256: {value}\n"), {value})


if __name__ == "__main__":
    unittest.main()
