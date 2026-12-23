"""Tests of scripts/check_module_graph.py on a small fixture project.

Run from ios/: python3 -I -m unittest discover -s scripts/tests -t scripts/tests
"""

import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "check_module_graph.py"
_spec = importlib.util.spec_from_file_location("check_module_graph", SCRIPT)
graph = importlib.util.module_from_spec(_spec)
sys.modules["check_module_graph"] = graph  # dataclasses look the module up while the class is created
_spec.loader.exec_module(graph)

GROUPS = {
    "AppUI": "App",
    "Integration": "App",
    "CoreDomain": "Core",
    "CoreUI": "Core",
    "Accounts": "Features",
    "AccountsApi": "Features",
    "Tags": "Features",
    "SettingsApi": "Features",
    "AppLock": "Services",
    "SQLiteStore": "Services",
    "AutomergeStore": "Services",
    "AppleFileStorage": "Services",
    "StorageApi": "Services",
    "DevTools": "Support",
    "PreviewMocks": "Support",
    "TestSupport": "Support",
}


class GraphTestCase(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        for name in GROUPS:
            self.package(name)
        (self.root / "Packages/Services/AppLock/Sources/AppLockApi").mkdir()

    def package(self, name, *dependencies):
        directory = self.root / "Packages" / GROUPS[name] / name
        (directory / "Sources" / name).mkdir(parents=True, exist_ok=True)
        deps = "\n".join(f'        .package(path: "../../{GROUPS[d]}/{d}"),' for d in dependencies)
        (directory / "Package.swift").write_text(f"let package = Package(\n    dependencies: [\n{deps}\n    ]\n)\n")

    def source(self, package, path, text):
        file = self.root / "Packages" / GROUPS[package] / package / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text)

    def assertFinding(self, *fragments):
        findings = graph.check(self.root)
        self.assertEqual(len(findings), 1, findings)
        for fragment in fragments:
            self.assertIn(fragment, findings[0])

    def assertClean(self):
        self.assertEqual(graph.check(self.root), [])


class ModuleGraphTests(GraphTestCase):
    def test_allowed_edges_pass(self):
        self.package("Integration", "AppUI", "Accounts", "SQLiteStore", "AccountsApi")
        self.package("AppUI", "AccountsApi", "CoreUI", "AppLock", "TestSupport")
        self.package("Accounts", "AccountsApi", "CoreUI", "AppLock", "StorageApi", "PreviewMocks", "TestSupport")
        self.package("SettingsApi", "AppLock", "CoreUI")
        self.package("SQLiteStore", "StorageApi", "CoreDomain")
        self.package("PreviewMocks", "AccountsApi")
        self.assertClean()

    def test_shell_may_not_depend_on_a_feature(self):
        self.package("AppUI", "Accounts")
        self.assertFinding("AppUI/Package.swift:3", "may not depend on Accounts")

    def test_shell_may_not_depend_on_storage_or_integration(self):
        self.package("AppUI", "SQLiteStore", "Integration")
        self.assertEqual(len(graph.check(self.root)), 2)

    def test_feature_may_not_depend_on_a_sibling_or_storage(self):
        self.package("Tags", "Accounts", "SQLiteStore")
        self.assertEqual(len(graph.check(self.root)), 2)

    def test_core_may_not_depend_on_a_feature_api(self):
        self.package("CoreUI", "AccountsApi")
        self.assertFinding("CoreUI (core)", "AccountsApi (api)")

    def test_storage_may_not_depend_on_a_feature_api(self):
        self.package("SQLiteStore", "AccountsApi")
        self.assertFinding("SQLiteStore (storage)", "AccountsApi")

    def test_undeclared_import_is_found(self):
        self.source("AppUI", "Sources/AppUI/Router.swift", "import CoreUI\nimport Accounts\n")
        self.assertFinding("Router.swift:2", "may not import Accounts")

    def test_testable_import_in_tests_is_found(self):
        self.source("Tags", "Tests/TagsTests/T.swift", "@testable import Accounts\n@testable import Tags\n")
        self.assertFinding("T.swift:1", "may not import Accounts")

    def test_api_may_import_only_the_api_of_a_platform_service(self):
        self.source("SettingsApi", "Sources/SettingsApi/A.swift", "import AppLockApi\n")
        self.assertClean()
        self.source("SettingsApi", "Sources/SettingsApi/A.swift", "import AppLock\n")
        self.assertFinding("may not import AppLock")

    def test_domain_may_not_import_ui(self):
        for module in ("SwiftUI", "UIKit", "CoreUI"):
            with self.subTest(module):
                self.source("Accounts", "Sources/Accounts/Domain/UseCases/A.swift", f"import Foundation\nimport {module}\n")
                self.assertFinding("A.swift:2", f"may not import {module}")

    def test_ui_imports_outside_domain_sources_pass(self):
        self.source("Accounts", "Sources/Accounts/Presentation/A.swift", "import SwiftUI\nimport CoreUI\n")
        self.source("Accounts", "Tests/AccountsTests/Domain/A.swift", "import UIKit\n")
        self.assertClean()


class SupportRulesTests(GraphTestCase):
    def test_test_support_is_only_for_tests(self):
        self.source("Accounts", "Tests/AccountsTests/T.swift", "import TestSupport\n")
        self.assertClean()
        self.source("Accounts", "Sources/Accounts/A.swift", "import TestSupport\n")
        self.assertFinding("A.swift:1", "Sources/ may not import it")

    def test_dev_tools_are_only_for_integration(self):
        self.package("Integration", "DevTools", "AppUI")
        self.package("DevTools", "StorageApi", "CoreDomain")
        self.assertClean()
        self.package("AppUI", "DevTools")
        self.assertFinding("AppUI (shell)", "DevTools (dev-tools)")

    def test_dev_tools_may_not_depend_on_a_feature(self):
        self.package("DevTools", "Accounts")
        self.assertFinding("DevTools (dev-tools)", "Accounts (feature)")

    def test_support_package_needs_a_rule(self):
        (self.root / "Packages/Support/Stubs/Sources/Stubs").mkdir(parents=True)
        (self.root / "Packages/Support/Stubs/Package.swift").write_text("let package = Package()\n")
        self.assertFinding("Support/Stubs", "no rule")


class StorageProviderSeamTests(GraphTestCase):
    def test_document_core_and_provider_pass_with_their_own_imports(self):
        self.package("AutomergeStore", "StorageApi")
        self.package("AppleFileStorage", "StorageApi")
        self.source("AutomergeStore", "Sources/AutomergeStore/Doc.swift", "import Automerge\nimport Foundation\n")
        self.source(
            "AppleFileStorage",
            "Sources/AppleFileStorage/File.swift",
            "import UIKit\nlet document: UIDocument? = nil\n",
        )
        self.assertClean()

    def test_provider_may_not_depend_on_the_document_core(self):
        self.package("AppleFileStorage", "AutomergeStore")
        self.assertFinding("AppleFileStorage/Package.swift:3", "may not depend on AutomergeStore")

    def test_provider_may_not_import_automerge_even_in_tests(self):
        self.source("AppleFileStorage", "Tests/AppleFileStorageTests/T.swift", "import Automerge\n")
        self.assertFinding("T.swift:1", "may not import Automerge")

    def test_document_core_may_not_import_ui_or_os(self):
        self.source("AutomergeStore", "Sources/AutomergeStore/A.swift", "import os\n")
        self.assertFinding("A.swift:1", "may not import os")

    def test_document_core_may_not_use_apple_file_apis(self):
        self.source(
            "AutomergeStore",
            "Sources/AutomergeStore/A.swift",
            "// UIDocument is mentioned in a comment\nlet v = url.isUbiquitousItem\n",
        )
        self.assertFinding("A.swift:2", "may not use isUbiquitousItem")


if __name__ == "__main__":
    unittest.main()
