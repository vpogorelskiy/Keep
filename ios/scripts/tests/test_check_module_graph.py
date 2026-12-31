"""Tests of scripts/check_module_graph.py on a small fixture project.

Run from ios/: python3 -I -m unittest discover -s scripts/tests -t scripts/tests
"""

import importlib.util
import os
import subprocess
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
    "AppLockApi": "Services",
    "SQLiteStore": "Services",
    "AutomergeStore": "Services",
    "AppleFileStorage": "Services",
    "AppleSystemUI": "Services",
    "StorageApi": "Services",
    "DevTools": "Support",
    "PreviewMocks": "Support",
    "TestSupport": "Support",
}
SHARED = {
    "CoreDomain", "CoreUI", "AccountsApi", "SettingsApi", "AppLockApi", "SQLiteStore", "AutomergeStore", "StorageApi",
    "PreviewMocks", "TestSupport",
}


def folder(name):
    """The package's folder, from the repo root."""
    return f"{'shared' if name in SHARED else 'ios/Packages'}/{GROUPS[name]}/{name}"


# Package → its target that builds for Android.
ANDROID_TARGETS = {
    "CoreDomain": "CoreDomain",
    "CoreUI": "CoreUI",
    "AccountsApi": "AccountsApi",
    "SettingsApi": "SettingsApi",
    "AppLockApi": "AppLockApi",
    "SQLiteStore": "SQLiteStore",
    "AutomergeStore": "AutomergeStore",
    "StorageApi": "StorageApi",
}
ANDROID_BLOCK = """
if Context.environment["KEEP_ANDROID"] == "1" {
    package.dependencies += [
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse.git", from: "1.0.0")
    ]
    for target in package.targets where target.name == "TARGET" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
"""


class GraphTestCase(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        for name in GROUPS:
            self.package(name)
        for name, target in ANDROID_TARGETS.items():
            self.source(name, f"Sources/{target}/Skip/skip.yml", "skip:\n  mode: 'native'\n")
        self.umbrella(ANDROID_TARGETS)

    def package(self, name, *dependencies):
        directory = self.root / folder(name)
        (directory / "Sources" / name).mkdir(parents=True, exist_ok=True)
        deps = "\n".join(f'        .package(path: "{os.path.relpath(folder(d), folder(name))}"),' for d in dependencies)
        block = ANDROID_BLOCK.replace("TARGET", ANDROID_TARGETS[name]) if name in ANDROID_TARGETS else ""
        (directory / "Package.swift").write_text(
            f"let package = Package(\n    dependencies: [\n{deps}\n    ]\n)\n{block}"
        )

    def umbrella(self, targets):
        products = ",\n".join(f'.product(name: "{t}", package: "{p}")' for p, t in targets.items())
        self.android_manifest(f'.target(name: "SharedPackages", dependencies: [\n{products}\n])')

    def android_manifest(self, *declarations, dependencies=()):
        file = self.root / "android/Package.swift"
        file.parent.mkdir(parents=True, exist_ok=True)
        paths = "\n".join(f'    .package(path: "../{folder(d)}"),' for d in dependencies)
        file.write_text(f"let package = Package(dependencies: [\n{paths}\n], targets: [\n" + ",\n".join(declarations) + "\n])\n")

    def android_source(self, path, text):
        file = self.root / "android" / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text)

    def source(self, package, path, text):
        file = self.root / folder(package) / path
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
        self.package("SettingsApi", "AppLockApi", "CoreUI")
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

    def test_api_may_not_depend_on_a_platform_service(self):
        self.source("AccountsApi", "Sources/AccountsApi/A.swift", "import AppReview\n")
        directory = self.root / "shared/Services/AppReview"
        (directory / "Sources/AppReview/Skip").mkdir(parents=True)
        (directory / "Sources/AppReview/Skip/skip.yml").write_text("")
        (directory / "Package.swift").write_text(ANDROID_BLOCK.replace("TARGET", "AppReview"))
        self.umbrella({**ANDROID_TARGETS, "AppReview": "AppReview"})
        self.assertFinding("AccountsApi (api) may not import AppReview (platform)")

    def test_domain_may_not_import_ui(self):
        for module in ("SwiftUI", "UIKit", "CoreUI"):
            with self.subTest(module):
                self.source("Accounts", "Sources/Accounts/Domain/UseCases/A.swift", f"import Foundation\nimport {module}\n")
                self.assertFinding("A.swift:2", f"may not import {module}")

    def test_ui_imports_outside_domain_sources_pass(self):
        self.source("Accounts", "Sources/Accounts/Presentation/A.swift", "import SwiftUI\nimport CoreUI\n")
        self.source("Accounts", "Tests/AccountsTests/Domain/A.swift", "import UIKit\n")
        self.assertClean()


class FolderTests(GraphTestCase):
    """Which app ships a package is its folder (ADR 0087)."""

    def test_shared_may_not_depend_on_ios(self):
        self.package("SettingsApi", "Accounts")
        self.assertFinding("SettingsApi/Package.swift:3", "shared/ may not depend on ios/ (Accounts)")

    def test_shared_may_not_import_from_ios(self):
        self.source("SettingsApi", "Tests/SettingsApiTests/A.swift", "import Accounts\n")
        self.assertFinding("A.swift:1", "shared/ may not import Accounts from ios/")

    def test_shared_may_not_depend_on_android(self):
        file = self.root / folder("CoreDomain") / "Package.swift"
        file.write_text('let a: Package.Dependency = .package(path: "../../../android")\n' + file.read_text())
        self.assertFinding("CoreDomain/Package.swift:1", "shared/ may not depend on android/")

    def test_shared_may_not_import_from_android(self):
        self.android_source("Sources/LocalFileStorage/Skip/skip.yml", "")
        self.source("SQLiteStore", "Sources/SQLiteStore/A.swift", "import LocalFileStorage\n")
        self.assertFinding("A.swift:1", "shared/ may not import LocalFileStorage from android/")

    def test_ios_may_not_depend_on_android(self):
        file = self.root / folder("Integration") / "Package.swift"
        file.write_text('let a: Package.Dependency = .package(path: "../../../../android")\n')
        self.assertFinding("Integration/Package.swift:1", "ios/ may not depend on android/")

    def test_ios_may_not_import_from_android(self):
        self.android_source("Sources/LocalFileStorage/Skip/skip.yml", "")
        self.source("Integration", "Tests/IntegrationTests/A.swift", "import LocalFileStorage\n")
        self.assertFinding("A.swift:1", "ios/ may not import LocalFileStorage from android/")

    def test_android_may_not_depend_on_ios(self):
        manifest = self.root / "android/Package.swift"
        manifest.write_text(f'// umbrella below\nlet a = [.package(path: "../{folder("AppleFileStorage")}")]\n' + manifest.read_text())
        self.assertFinding("android/Package.swift:2", "android/ may not depend on ios/ (AppleFileStorage)")

    def test_android_may_not_import_from_ios(self):
        for path in ("Sources/Keep/A.swift", "Tests/AndroidTests/SharedDocumentStore/A.swift"):
            with self.subTest(path):
                self.android_source("Sources/Keep/Skip/skip.yml", "")
                self.android_source(path, "import CoreDomain\nimport Integration\n")
                self.assertFinding("A.swift:2", "android/ may not import Integration from ios/")
                (self.root / "android" / path).unlink()

    def test_shared_package_that_does_not_build_for_android_is_found(self):
        """Any package, not only the kinds that always were shared."""
        directory = self.root / "shared/Features/Budgets"
        (directory / "Sources/Budgets").mkdir(parents=True)
        (directory / "Package.swift").write_text("let package = Package()\n")
        self.assertFinding("Budgets is in shared/", "no KEEP_ANDROID block")

    def test_shared_support_packages_need_no_android_part(self):
        self.assertTrue({"PreviewMocks", "TestSupport"} <= SHARED - ANDROID_TARGETS.keys())
        self.assertClean()


class AndroidModuleTests(GraphTestCase):
    """The modules of android/Package.swift follow the rules of their kind."""

    def setUp(self):
        super().setUp()
        self.android_source("Sources/LocalFileStorage/Skip/skip.yml", "")

    def test_storage_module_and_its_own_test_target_pass(self):
        self.android_source("Sources/LocalFileStorage/A.swift", "import Foundation\nimport StorageApi\n")
        self.android_source("Tests/AndroidTests/LocalFileStorage/T.swift", "@testable import LocalFileStorage\n")
        self.android_source("Tests/AndroidTests/SharedDocumentStore/T.swift", "import Automerge\n@testable import AutomergeStore\n")
        self.assertClean()

    def test_storage_module_may_not_import_automerge_even_in_tests(self):
        for path in ("Sources/LocalFileStorage/A.swift", "Tests/AndroidTests/LocalFileStorage/A.swift"):
            with self.subTest(path):
                self.android_source(path, "import Automerge\n")
                self.assertFinding(path, "LocalFileStorage may not import Automerge")
                (self.root / "android" / path).unlink()

    def test_storage_module_may_not_import_an_apple_only_framework_or_combine(self):
        self.android_source("Sources/LocalFileStorage/A.swift", "import os\nimport Combine\n")
        findings = graph.check(self.root)
        self.assertEqual(len(findings), 2, findings)

    def test_second_test_target_is_found(self):
        """Skip would run one of them and report success."""
        manifest = self.root / "android/Package.swift"
        manifest.write_text(manifest.read_text() + '.testTarget(name: "AndroidTests"),\n')
        self.assertClean()
        manifest.write_text(manifest.read_text() + '.testTarget(name: "KeepTests"),\n')
        self.assertFinding("android/Package.swift: 2 test targets")

    def test_speech_module_may_import_apis_but_no_implementation(self):
        self.android_source("Sources/SpeechInput/Skip/skip.yml", "")
        self.android_source("Sources/SpeechInput/A.swift", "import CoreDomain\nimport StorageApi\n")
        self.assertClean()
        self.android_source("Sources/SpeechInput/A.swift", "import SQLiteStore\n")
        self.assertFinding("A.swift", "may not import SQLiteStore")

    def test_unknown_module_is_found(self):
        self.android_source("Sources/DriveFileStorage/Skip/skip.yml", "")
        self.assertFinding("android/Sources/DriveFileStorage: no rule for this module")

    def test_unknown_module_may_import_nothing_of_the_app(self):
        self.android_source("Sources/DriveFileStorage/Skip/skip.yml", "")
        self.android_source("Sources/DriveFileStorage/A.swift", "import SQLiteStore\n")
        self.assertEqual(len(graph.check(self.root)), 2)

    def test_test_file_outside_a_module_folder_is_found(self):
        """The first is compiled but was never checked, the second belongs to no target and never runs."""
        for path in ("Tests/AndroidTests/Helper.swift", "Tests/LocalFileStorageTests/T.swift", "Tests/Other/Sub/T.swift"):
            with self.subTest(path):
                self.android_source(path, "import Foundation\n")
                self.assertFinding(f"android/{path}: outside the folders of android/Tests/AndroidTests")
                (self.root / "android" / path).unlink()

    def test_observable_without_skips_registrar_is_found(self):
        self.android_source("Sources/LocalFileStorage/A.swift", "import Observation\n\n@Observable\nfinal class A {}\n")
        self.assertFinding("LocalFileStorage/A.swift:3", "@Observable needs")

    def test_dependencies_are_read_when_another_target_names_the_module_first(self):
        manifest = self.root / "android/Package.swift"
        manifest.write_text(
            '.target(name: "Keep", dependencies: [.target(name: "LocalFileStorage")])\n' + manifest.read_text()
            + '.target(name: "LocalFileStorage", dependencies: [.product(name: "AccountsApi", package: "AccountsApi")])\n'
        )
        self.assertFinding("LocalFileStorage (storage) may not depend on AccountsApi (api)")

    def test_storage_module_may_not_depend_on_a_feature_api(self):
        umbrella = (self.root / "android/Package.swift").read_text()
        (self.root / "android/Package.swift").write_text(
            umbrella + '.target(name: "LocalFileStorage", dependencies: [.product(name: "AccountsApi", package: "AccountsApi")])\n'
        )
        self.assertFinding("LocalFileStorage (storage) may not depend on AccountsApi (api)")

    def test_missing_skip_yml_is_found(self):
        (self.root / "android/Sources/LocalFileStorage/Skip/skip.yml").unlink()
        self.assertFinding("android/Sources/LocalFileStorage/Skip/skip.yml", "missing")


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
        (self.root / "ios/Packages/Support/Stubs/Sources/Stubs").mkdir(parents=True)
        (self.root / "ios/Packages/Support/Stubs/Package.swift").write_text("let package = Package()\n")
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
                    (self.root / folder(package) / path).unlink()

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
                    (self.root / folder("Accounts") / path).unlink()

    def test_observable_object_and_published_fail_in_sources_and_tests(self):
        for path in ("Sources/Accounts/Presentation/A.swift", "Tests/AccountsTests/A.swift"):
            for line in ("final class A: ObservableObject {}", "    @Published private(set) var a = 0"):
                with self.subTest(path=path, line=line):
                    self.source("Accounts", path, f"{line}\n")
                    self.assertFinding("A.swift:1", "ADR 0074")
                    (self.root / folder("Accounts") / path).unlink()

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
                    (self.root / folder("Accounts") / path).unlink()

    def test_mentions_in_comments_and_strings_pass(self):
        self.source(
            "Accounts",
            "Sources/Accounts/A.swift",
            '/// It replaces an `ObservableObject` without Combine.\n// import Combine\nlet a = "@Published"\n',
        )
        self.assertClean()


class AndroidBuildTests(GraphTestCase):
    def manifest(self, name):
        return self.root / folder(name) / "Package.swift"

    def targets(self, name, declarations):
        """Gives the package's manifest these target declarations, in front of its Android block."""
        self.package(name)
        file = self.manifest(name)
        file.write_text(f"let package = Package(\n    targets: [\n{declarations}\n    ]\n)\n" + file.read_text())

    def test_allowed_dependencies_pass(self):
        self.targets("SQLiteStore", """.target(
            name: "SQLiteStore",
            dependencies: [
                "CoreDomain",
                .product(name: "StorageApi", package: "StorageApi"),
                .product(name: "GRDB", package: "GRDB.swift"),
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "SQLiteStoreTests", dependencies: ["SQLiteStore", "TestSupport"])""")
        self.assertClean()

    def test_shared_package_without_the_block_is_found(self):
        for name in ("CoreDomain", "AccountsApi", "SQLiteStore"):
            with self.subTest(name):
                self.manifest(name).write_text("let package = Package()\n")
                self.umbrella({p: t for p, t in ANDROID_TARGETS.items() if p != name})
                self.assertFinding(f"{name}/Package.swift", "no KEEP_ANDROID block")
                self.package(name)

    def test_block_without_the_plugin_does_not_count(self):
        file = self.manifest("CoreDomain")
        file.write_text(file.read_text().replace('.plugin(name: "skipstone", package: "skip")', ""))
        self.umbrella({p: t for p, t in ANDROID_TARGETS.items() if p != "CoreDomain"})
        self.assertFinding("CoreDomain/Package.swift", "no KEEP_ANDROID block with the skipstone plugin")

    def test_missing_skip_yml_is_found(self):
        (self.root / folder("AppLockApi") / "Sources/AppLockApi/Skip/skip.yml").unlink()
        self.assertFinding("Sources/AppLockApi/Skip/skip.yml", "missing")

    def test_dependency_without_an_android_part_is_found(self):
        self.targets("AccountsApi", '.target(name: "AccountsApi", dependencies: ["CoreDomain", "AppleSystemUI"])')
        self.assertFinding("AccountsApi builds for Android", "may not depend on AppleSystemUI")

    def test_unknown_external_dependency_is_found(self):
        self.targets(
            "AccountsApi",
            '.target(name: "AccountsApi", dependencies: [.product(name: "Lottie", package: "lottie-ios")])',
        )
        self.assertFinding("may not depend on lottie-ios", "ANDROID_EXTERNAL")

    def test_dependency_added_in_the_block_is_checked(self):
        file = self.manifest("AccountsApi")
        skip_fuse = '.product(name: "SkipFuse", package: "skip-fuse")'
        file.write_text(file.read_text().replace(skip_fuse, f'{skip_fuse}, .product(name: "Tags", package: "Tags")'))
        self.assertFinding("AccountsApi builds for Android", "may not depend on Tags")

    def test_ios_only_target_of_an_android_package_may_use_anything(self):
        self.targets("AppLockApi", """.target(name: "AppLockApi", dependencies: []),
        .target(name: "AppLockUI", dependencies: ["AppLockApi", "AppleSystemUI"])""")
        self.assertClean()

    def test_android_target_may_not_depend_on_its_packages_ios_only_target(self):
        self.targets("AppLockApi", """.target(name: "AppLockApi", dependencies: ["AppLockUI"]),
        .target(name: "AppLockUI", dependencies: [])""")
        self.assertFinding("AppLockApi builds for Android", "may not depend on AppLockUI")

    def test_block_that_replaces_the_targets_replaces_their_dependencies(self):
        """The form of Transactions, a feature that builds a part of itself for Android."""
        block = """
if Context.environment["KEEP_ANDROID"] == "1" {
    let shared = ["Core/CoreDomain"]
    package.targets = [
        .target(
            name: "Tags",
            dependencies: shared.map { .product(name: $0, package: $0) } + [
                .product(name: "SkipFuse", package: "skip-fuse")
            ],
            plugins: [.plugin(name: "skipstone", package: "skip")]
        )
    ]
}
"""
        self.targets("Tags", '.target(name: "Tags", dependencies: ["PreviewMocks"])')
        self.manifest("Tags").write_text(self.manifest("Tags").read_text() + block)
        self.source("Tags", "Sources/Tags/Skip/skip.yml", "")
        self.umbrella({**ANDROID_TARGETS, "Tags": "Tags"})
        self.assertClean()
        self.manifest("Tags").write_text(block.replace("Core/CoreDomain", "Services/AppleSystemUI"))
        self.assertFinding("Tags builds for Android", "may not depend on AppleSystemUI")

    def test_skip_outside_the_block_is_found(self):
        file = self.manifest("CoreDomain")
        file.write_text('let skip = Package.Dependency.package(url: "https://github.com/skiptools/skip.git", from: "1.0.0")\n'
                        + file.read_text())
        self.assertFinding("CoreDomain/Package.swift:1", "inside the KEEP_ANDROID block")

    def test_skip_in_a_package_without_a_block_is_found(self):
        self.manifest("Tags").write_text('// skiptools/skip in a comment\nlet plugin = "skipstone"\n')
        self.assertFinding("Tags/Package.swift:2", "inside the KEEP_ANDROID block")

    def test_observable_without_skips_registrar_is_found(self):
        code = "import Observation\n\n@MainActor\n@Observable\nfinal class Model {}\n"
        self.source("CoreDomain", "Sources/CoreDomain/Model.swift", code)
        self.assertFinding("CoreDomain/Model.swift:4", "@Observable needs")
        self.source("CoreDomain", "Sources/CoreDomain/Model.swift", "#if canImport(SkipFuse)\nimport SkipFuse\n#endif\n" + code)
        self.assertClean()

    def test_observable_outside_the_android_set_passes(self):
        self.source("Tags", "Sources/Tags/Model.swift", "import Observation\n\n@Observable\nfinal class Model {}\n")
        self.assertClean()

    def test_umbrella_lists_exactly_the_android_set(self):
        self.umbrella({p: t for p, t in ANDROID_TARGETS.items() if p != "AppLockApi"})
        self.assertFinding("android/Package.swift", "add AppLockApi (package AppLockApi)")
        self.umbrella({**ANDROID_TARGETS, "Tags": "Tags"})
        self.assertFinding("android/Package.swift", "remove Tags")

    def test_product_that_only_the_app_lists_is_missing_from_the_umbrella(self):
        products = ", ".join(f'.product(name: "{t}", package: "{p}")' for p, t in ANDROID_TARGETS.items() if p != "AppLockApi")
        self.android_manifest(
            '.target(name: "Keep", dependencies: [.product(name: "AppLockApi", package: "AppLockApi")])',
            f'.target(name: "SharedPackages", dependencies: [{products}])',
        )
        self.assertFinding("android/Package.swift", "add AppLockApi (package AppLockApi)")

    def test_missing_umbrella_is_found(self):
        (self.root / "android/Package.swift").unlink()
        self.assertFinding("android/Package.swift", "SharedPackages missing")


class LockFileTests(GraphTestCase):
    def git(self, *arguments):
        subprocess.run(["git", "-C", str(self.root), *arguments], check=True, capture_output=True)

    def test_tracked_lock_file_of_an_android_build_is_found(self):
        self.git("init", "-q")
        lock = self.root / folder("CoreDomain") / "Package.resolved"
        lock.write_text('{\n  "pins" : [\n    {\n      "identity" : "skip",\n    }\n  ]\n}\n')
        self.assertClean()
        self.git("add", "-A")
        self.assertFinding("CoreDomain/Package.resolved: pins Skip")

    def test_tracked_lock_file_of_the_ios_build_passes(self):
        self.git("init", "-q")
        (self.root / folder("SQLiteStore") / "Package.resolved").write_text('{ "identity" : "grdb.swift" }\n')
        self.git("add", "-A")
        self.assertClean()


class CodebaseTests(unittest.TestCase):
    def test_the_codebase_is_clean(self):
        """What `fastlane lint` runs: a new Apple-only import in shared code fails it."""
        self.assertEqual(graph.check(graph.REPO_ROOT), [])


if __name__ == "__main__":
    unittest.main()
