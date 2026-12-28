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
    "AppleSystemUI": "Services",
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

    def test_platform_ui_is_only_for_integration(self):
        self.package("Integration", "AppleSystemUI", "AppUI")
        self.package("AppleSystemUI", "CoreUI")
        self.assertClean()
        self.package("AppUI", "AppleSystemUI")
        self.assertFinding("AppUI (shell)", "AppleSystemUI (platform-ui)")

    def test_feature_may_not_import_platform_ui(self):
        self.source("Accounts", "Sources/Accounts/A.swift", "import AppleSystemUI\n")
        self.assertFinding("A.swift:1", "AppleSystemUI (platform-ui)")

    def test_platform_ui_may_depend_only_on_core(self):
        self.package("AppleSystemUI", "AccountsApi")
        self.assertFinding("AppleSystemUI (platform-ui)", "AccountsApi (api)")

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


class AppleOnlyImportTests(GraphTestCase):
    def test_shared_sources_may_not_import_an_apple_only_framework(self):
        shared = {
            "CoreDomain": "Sources/CoreDomain/ValueObjects/A.swift",
            "AccountsApi": "Sources/AccountsApi/Presentation/A.swift",
            "StorageApi": "Sources/StorageApi/A.swift",
            "SQLiteStore": "Sources/SQLiteStore/Repositories/A.swift",
            "Accounts": "Sources/Accounts/Domain/UseCases/A.swift",
        }
        for package, path in shared.items():
            for module in sorted(graph.APPLE_ONLY_MODULES):
                with self.subTest(package=package, module=module):
                    self.source(package, path, f"import Foundation\nimport {module}\n")
                    if package == "Accounts" and module == "UIKit":
                        # A Domain/ folder's own UI rule reports it, once.
                        self.assertFinding("A.swift:2", "a Domain/ folder may not import UIKit")
                    else:
                        self.assertFinding("A.swift:2", f"shared code may not import {module}", "ADR 0081")
                    (self.root / "Packages" / GROUPS[package] / package / path).unlink()

    def test_submodule_import_counts_as_its_framework(self):
        self.source("CoreDomain", "Sources/CoreDomain/A.swift", "import os.log\n")
        self.assertFinding("A.swift:1", "may not import os")

    def test_attributes_and_access_levels_do_not_hide_an_import(self):
        self.source("CoreDomain", "Sources/CoreDomain/A.swift", "@preconcurrency import UserNotifications\n")
        self.assertFinding("A.swift:1", "may not import UserNotifications")

    def test_apple_only_imports_pass_outside_shared_code(self):
        self.source("CoreUI", "Sources/CoreUI/A.swift", "import UIKit\n")
        self.source("CoreDomain", "Sources/CoreDomain/Presentation/A.swift", "import UIKit\n")
        self.source("Accounts", "Sources/Accounts/Presentation/A.swift", "import UIKit\nimport Speech\n")
        self.source("Accounts", "Sources/Accounts/A.swift", "import UserNotifications\n")
        self.source("AppUI", "Sources/AppUI/A.swift", "import UIKit\nimport UserNotifications\n")
        self.source("Integration", "Sources/Integration/A.swift", "import UIKit\nimport Network\nimport os\n")
        self.source("AppLock", "Sources/AppLock/A.swift", "import LocalAuthentication\n")
        self.source("AppleFileStorage", "Sources/AppleFileStorage/A.swift", "import UIKit\n")
        self.source("DevTools", "Sources/DevTools/A.swift", "import CryptoKit\n")
        self.assertClean()

    def test_tests_may_import_an_apple_only_framework(self):
        self.source("CoreDomain", "Tests/CoreDomainTests/A.swift", "import CryptoKit\n")
        self.source("Accounts", "Tests/AccountsTests/Domain/A.swift", "import UserNotifications\n")
        self.assertClean()

    def test_document_core_reports_a_banned_import_once(self):
        self.package("AutomergeStore", "StorageApi")
        self.source("AutomergeStore", "Sources/AutomergeStore/A.swift", "import os\n")
        self.assertFinding("A.swift:1", "AutomergeStore may not import os (ADR 0073)")


class NoCombineTests(GraphTestCase):
    def test_combine_and_its_stand_ins_fail_in_sources_and_tests(self):
        imports = (
            "import Combine",
            "@preconcurrency import Combine",
            "public import CombineCompat",
            "import class Combine.AnyCancellable",
            "import OpenCombineDispatch",
        )
        for path in ("Sources/Accounts/Presentation/A.swift", "Tests/AccountsTests/A.swift"):
            for line in imports:
                with self.subTest(path=path, line=line):
                    self.source("Accounts", path, f"{line}\n")
                    self.assertFinding("A.swift:1", "ADR 0074")
                    (self.root / "Packages/Features/Accounts" / path).unlink()

    def test_observable_object_and_published_fail_in_sources_and_tests(self):
        for path in ("Sources/Accounts/Presentation/A.swift", "Tests/AccountsTests/A.swift"):
            for line in ("final class A: ObservableObject {}", "    @Published private(set) var a = 0"):
                with self.subTest(path=path, line=line):
                    self.source("Accounts", path, f"{line}\n")
                    self.assertFinding("A.swift:1", "ADR 0074")
                    (self.root / "Packages/Features/Accounts" / path).unlink()

    def test_combine_api_without_an_import_fails(self):
        for path in ("Sources/Accounts/Presentation/A.swift", "Tests/AccountsTests/A.swift"):
            for line in (
                "    .onReceive(changes) { _ in }",
                "let a = NotificationCenter.default.publisher(for: name)",
                "let a = Timer.publish(every: 1, on: .main, in: .common)",
            ):
                with self.subTest(path=path, line=line):
                    self.source("Accounts", path, f"{line}\n")
                    self.assertFinding("A.swift:1", "ADR 0074")
                    (self.root / "Packages/Features/Accounts" / path).unlink()

    def test_mentions_in_comments_and_strings_pass(self):
        self.source(
            "Accounts",
            "Sources/Accounts/A.swift",
            '/// It replaces an `ObservableObject` without Combine.\n// import Combine\nlet a = "@Published"\n',
        )
        self.assertClean()


class CodebaseTests(unittest.TestCase):
    def test_the_codebase_is_clean(self):
        """What `fastlane lint` runs: a new Apple-only import in shared code fails it."""
        self.assertEqual(graph.check(graph.IOS_ROOT), [])


if __name__ == "__main__":
    unittest.main()
