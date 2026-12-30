"""Tests of the comment-convention checks in scripts/check_swift_style.py.

Run from ios/: python3 -I -m unittest discover -s scripts/tests -t scripts/tests
"""

import importlib.util
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "check_swift_style.py"
_spec = importlib.util.spec_from_file_location("check_swift_style", SCRIPT)
style = importlib.util.module_from_spec(_spec)
import sys  # noqa: E402

sys.modules["check_swift_style"] = style
_spec.loader.exec_module(style)


def flagged(source: str, test_source: bool = False) -> list[str]:
    return [message for _, message, _ in style.check_comment_convention(source, test_source)]


class UndashedMarkTests(unittest.TestCase):
    def test_undashed_mark_is_flagged(self):
        for line in (
            "// MARK: Search",
            "    // MARK: Derived state cache",
            "// MARK: Entry table",
        ):
            with self.subTest(line=line):
                self.assertEqual(len(flagged(line)), 1)

    def test_dashed_mark_passes(self):
        self.assertEqual(flagged("// MARK: - Search"), [])
        self.assertEqual(flagged("    // MARK: - Derived state cache"), [])


class CommentedOutCodeTests(unittest.TestCase):
    def test_dead_statements_are_flagged(self):
        for line in (
            '//        print("[\\(level)] \\(message)")',
            "//        selectedPeriod = period",
            "// print(\"debug\")",
            "// Logger.shared.error(\"boom\")",
            "// self.isFinished = true",
        ):
            with self.subTest(line=line):
                self.assertEqual(len(flagged(line)), 1)

    def test_prose_and_markers_pass(self):
        source = "\n".join((
            '// value = "YYYY-MM"; the month title ("LLLLyyyy").',
            "// 1 USD = 1.1 EUR",
            "// Rate is \"amount in source per 1 default\", so amountInDefault = amountInSource / rate.",
            "// raw-color: system dimming that matches UIKit's",
            "// swiftlint:disable:next force_try",
            "// MARK: - Constants",
            "/// The day sections of the list, newest first.",
        ))
        self.assertEqual(flagged(source), [])


class TrivialDocTests(unittest.TestCase):
    def test_name_restating_docs_are_flagged(self):
        for line in (
            "/// ViewModel for the DateSwitcher component",
            "/// Implementation of CreateTransactionUseCase protocol",
            "/// The ID of the last used account for transactions.",
            "/// The identifier of the row.",
            "/// This class handles validation.",
            "/// Empty state view for when there's no data",
            "/// Protocol for creating a new transaction",
            "/// Helpers that copy and compare Automerge subtrees.",
        ):
            with self.subTest(line=line):
                self.assertEqual(len(flagged(line)), 1)

    def test_contract_docs_pass(self):
        source = "\n\n".join((
            "/// A filtered, ordered read of transactions: newest first (`date`, then `id`).",
            "/// Returns the day sections of the list, newest first.",
            "/// Creates a transaction and stores it; throws `TransactionError` on an invalid one.",
            "/// Whether the query has text: the list shows results and the summary their count.",
        ))
        self.assertEqual(flagged(source), [])


class NarrationTests(unittest.TestCase):
    def test_step_narration_is_flagged(self):
        for line in (
            "// Create lookup dictionaries for accounts and categories",
            "// Build row view models with account and category data",
            "// Get category info",
            "// Format date header",
            "// Subscribe to changes in dateSwitcherViewModel's selectedPeriod",
            "// For transfers, apply special logic",
            "// First load: set the authoritative document reference",
            "// Write current document and create bookmark while folder scope is active",
            "// Subsequent load: merge external changes using Automerge CRDT",
            "// Always write current state to the local file",
            "// If transfer is FROM the selected account, use the amount",
        ):
            with self.subTest(line=line):
                self.assertEqual(len(flagged(line)), 1)

    def test_whys_are_not_flagged(self):
        source = "\n".join((
            "// The store's order (`date DESC, id DESC`), whatever order the day's rows came in.",
            "// Read while `body` runs: the presenter calls back outside it, where a `@StateObject` isn't installed.",
            "// Open new doc first, then close the old one: the completion keeps it alive until closed.",
            "// Apply each op to the in-memory store so subsequent reads see the committed state,",
            "// Parse type before amounts: the primary leg columns differ by type.",
            "// Only discard the copies once every one of them merged successfully.",
            "// Clear any in-app language override the user picked in Settings — it's stored in UserDefaults and survives the reset.",
            "// Read first: if the document can't be read, the store keeps its data.",
            "// Drafts are local-only and stored apart from transactions (ADR 0037), so the list's",
            "// Not for drafts: the favorite form reads saved transactions only (ADR 0037).",
        ))
        self.assertEqual(flagged(source), [])

    def test_labels_and_continuations_are_not_flagged(self):
        # A lone word is a section label; narration is a phrase (the >= 2 words rule keeps labels out).
        source = "\n".join((
            "// the document, so check anyway rather than trap.",
            "// Handled above",
        ))
        self.assertEqual(flagged(source), [])


class TaskIdTests(unittest.TestCase):
    def test_task_ids_in_comments_are_flagged(self):
        for line in (
            "// MARK: - Drafts (KEEP-077)",
            "    // Tracking this is an open question (KEEP-062 notes).",
            "/// The category the user picked (KEEP-104, ADR 0053).",
            "let x = 1 // KEEP-050",
        ):
            with self.subTest(line=line):
                self.assertTrue(any("task id" in m for m in flagged(line)), line)

    def test_task_ids_are_flagged_in_tests_too(self):
        self.assertEqual(len(flagged("// Regression test for KEEP-073.", test_source=True)), 1)

    def test_open_work_and_adr_links_pass(self):
        source = "\n".join((
            "// TODO(KEEP-200): show the failure to the user.",
            "// FIXME(KEEP-201): wrong for leap days.",
            "// The decision is in ADR 0067.",
            'let id = "KEEP-050"',
        ))
        self.assertEqual(flagged(source), [])

    def test_todo_without_a_task_is_flagged(self):
        for line in ("// TODO: handle this", "// FIXME fix later", "    // TODO handle"):
            with self.subTest(line=line):
                self.assertTrue(any("TODO" in m for m in flagged(line)), line)


class DocStructureTests(unittest.TestCase):
    def test_summary_without_period_is_flagged(self):
        self.assertTrue(any("period" in m for m in flagged("/// Deletes one transaction")))

    def test_summary_over_the_limit_is_flagged(self):
        long = "/// " + " ".join(["word"] * 30) + "."
        self.assertTrue(any("words" in m for m in flagged(long)))

    def test_details_without_empty_line_are_flagged(self):
        source = "/// Confirms a draft.\n/// The transaction is saved under the draft's id."
        self.assertTrue(any("empty `///`" in m for m in flagged(source)))

    def test_wrapped_summary_and_structured_docs_pass(self):
        source = "\n\n".join((
            "/// Replaces a draft only while it still waits for interpretation, and returns `false` when\n"
            "/// the user deleted or confirmed it meanwhile.",
            "/// Confirms a draft.\n///\n/// The transaction is saved under the draft's id.\n"
            "///\n/// - Parameter transaction: The confirmed transaction.\n/// - Throws: A storage error.",
            "/// Whether the draft waits for interpretation:\n/// - `true`: it does.",
        ))
        self.assertEqual(flagged(source), [])

    def test_docs_in_tests_are_not_checked(self):
        self.assertEqual(flagged("/// A helper without a period", test_source=True), [])


class GroupLabelAndImpossibleBranchTests(unittest.TestCase):
    def test_group_labels_are_flagged(self):
        for line in ("    // Amounts", "// Favorites", "// Type, category, To account", "// Split"):
            with self.subTest(line=line):
                self.assertTrue(any("group label" in m for m in flagged(line)), line)

    def test_labels_in_localization_files_and_real_comments_pass(self):
        self.assertEqual(flagged("// Screen titles", test_source=False), [
            m for m in flagged("// Screen titles")])  # flagged outside localization files
        self.assertEqual(
            [m for _, m, _ in style.check_comment_convention("// Screen titles", False, localization=True)], [])
        self.assertEqual(
            [m for _, m, _ in style.check_comment_convention("// Group headers", False, localization=True)], [])
        self.assertEqual(flagged("// A split row keeps its group id.\n// Second line of the same comment"), [])

    def test_impossible_branch_comments_are_flagged(self):
        for line in (
            "// Shouldn't happen: the list is filtered to the selected account.",
            "// Should never happen",
            "// Can't happen after the guard above.",
        ):
            with self.subTest(line=line):
                self.assertTrue(any("assertionFailure" in m for m in flagged(line)), line)


class TestSourceExemptions(unittest.TestCase):
    def test_narration_and_trivial_docs_are_not_checked_in_tests(self):
        source = "\n".join((
            "// Set default currency",
            "// Wait for initialization",
            "/// ViewModel for the list",
        ))
        self.assertEqual(flagged(source, test_source=True), [])

    def test_undashed_mark_and_dead_code_are_checked_in_tests(self):
        self.assertEqual(len(flagged("// MARK: Helpers", test_source=True)), 1)
        self.assertEqual(len(flagged("// print(\"x\")", test_source=True)), 1)


class CheckedFilesTests(unittest.TestCase):
    """A folder that drops out makes the checks pass while they read less."""

    def test_every_folder_with_checked_swift_is_covered(self):
        for path in (
            "ios/Keep/A.swift",
            "ios/Packages/App/AppUI/Sources/AppUI/A.swift",
            "shared/Packages/Core/CoreDomain/Sources/CoreDomain/A.swift",
            "android/Tests/AndroidTests/LocalFileStorage/A.swift",
        ):
            with self.subTest(path):
                self.assertTrue(style.is_checked(path))

    def test_the_android_app_build_output_and_other_files_are_not(self):
        for path in (
            "android/Sources/Keep/A.swift",
            "shared/Packages/Core/CoreDomain/.build/checkouts/A.swift",
            "ios/build/A.swift",
            "shared/Packages/Core/CoreDomain/README.md",
            "web/A.swift",
        ):
            with self.subTest(path):
                self.assertFalse(style.is_checked(path))

    def test_every_android_module_but_the_app_is_read_by_all_checks(self):
        colors = (SCRIPT.parent / "check_raw_colors.py").read_text(encoding="utf-8")
        swiftlint = (style.IOS_ROOT / ".swiftlint.yml").read_text(encoding="utf-8")
        modules = {path.name for path in (style.REPO_ROOT / "android/Sources").glob("*") if any(path.rglob("*.swift"))}
        self.assertIn("LocalFileStorage", modules)
        for module in modules - {"Keep", "SharedPackages"}:
            with self.subTest(module):
                self.assertTrue(style.is_checked(f"android/Sources/{module}/A.swift"))
                self.assertIn(f'"android/Sources/{module}"', colors)
                self.assertIn(f"- ../android/Sources/{module}\n", swiftlint)

    def test_source_folders_exist(self):
        """`rglob` on a missing folder finds nothing and reports nothing."""
        for folder in style.SOURCE_DIRS:
            with self.subTest(folder):
                self.assertTrue((style.REPO_ROOT / folder).is_dir())
        self.assertIn("shared/Packages", style.SOURCE_DIRS)


if __name__ == "__main__":
    unittest.main()
