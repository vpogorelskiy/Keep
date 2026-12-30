"""Tests of scripts/test_selection.py on a small fixture project.

Run from ios/: python3 -I -m unittest discover -s scripts/tests -t scripts/tests
"""

import importlib.util
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "test_selection.py"
_spec = importlib.util.spec_from_file_location("test_selection", SCRIPT)
ts = importlib.util.module_from_spec(_spec)
sys.modules["test_selection"] = ts  # dataclasses look the module up while the class is created
_spec.loader.exec_module(ts)

# name -> (group, dependencies, has Tests/)
PACKAGES = {
    "CoreDomain": ("Core", [], True),
    "TestSupport": ("Core", ["CoreDomain"], False),
    "AccountsApi": ("Features", ["CoreDomain"], False),
    "Accounts": ("Features", ["CoreDomain", "AccountsApi", "TestSupport"], True),
    "Tags": ("Features", ["CoreDomain"], True),
    "AppUI": ("App", ["Accounts", "AccountsApi", "Tags", "CoreDomain"], True),
}
# The others are in ios/.
SHARED = {"CoreDomain", "TestSupport", "AccountsApi", "Accounts"}
UI_SUITES = ["AppLaunchUITests", "AccountsUITests", "TagsUITests"]
UI_MAP = {
    "smoke": "AppLaunchUITests",
    "suites": {
        "AppLaunchUITests": ["AppUI"],
        "AccountsUITests": ["Accounts", "AccountsApi"],
        "TagsUITests": ["Tags"],
    },
}


def package_path(name):
    """The package's folder from ios/, as in the test plans."""
    return f"{'../shared/' if name in SHARED else ''}Packages/{PACKAGES[name][0]}/{name}"


def target(container, name):
    return {"target": {"containerPath": container, "identifier": name, "name": name}}


class FixtureProject:
    def __init__(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.ios = Path(self._tmp.name) / "ios"
        unit_targets = [target("container:Keep.xcodeproj", "KeepTests")]
        workspace = ['<Workspace version = "1.0">']
        for name, (_, dependencies, has_tests) in PACKAGES.items():
            directory = Path(os.path.normpath(self.ios / package_path(name)))
            (directory / "Sources" / name).mkdir(parents=True)
            deps = "\n".join(
                f'        .package(path: "{os.path.relpath(self.ios / package_path(d), self.ios / package_path(name))}"),' for d in dependencies
            )
            (directory / "Package.swift").write_text(f"let package = Package(\n    dependencies: [\n{deps}\n    ]\n)\n")
            if has_tests:
                (directory / "Tests").mkdir()
                unit_targets.append(target(f"container:{package_path(name)}", f"{name}Tests"))
                workspace.append(f'   <FileRef location = "group:{package_path(name)}"></FileRef>')
        workspace.append("</Workspace>")
        (self.ios / "Keep.xcworkspace").mkdir()
        (self.ios / ts.WORKSPACE_DATA).write_text("\n".join(workspace))
        ui_entry = {**target("container:Keep.xcodeproj", "KeepUITests"), "selectedTests": UI_SUITES}
        plans = self.ios / ts.PLANS_DIR
        plans.mkdir()
        self.write_plan(ts.UNIT_PLAN, unit_targets)
        self.write_plan(ts.UI_PLAN, [ui_entry])
        self.write_plan(ts.CI_PLAN, unit_targets + [ui_entry])
        (self.ios / "scripts").mkdir()
        self.write_map(UI_MAP)

    def write_plan(self, name, targets):
        (self.ios / ts.PLANS_DIR / name).write_text(json.dumps({"testTargets": targets, "version": 1}))

    def write_map(self, ui_map):
        (self.ios / ts.MAP_FILE).write_text(json.dumps(ui_map))

    def plan(self, name):
        return json.loads((self.ios / ts.PLANS_DIR / name).read_text())

    def cleanup(self):
        self._tmp.cleanup()


class SelectTests(unittest.TestCase):
    def setUp(self):
        self.project = FixtureProject()
        self.addCleanup(self.project.cleanup)

    def select(self, *files):
        return ts.select(list(files), self.project.ios)

    def test_feature_change_runs_its_tests_its_dependents_and_its_ui_suite(self):
        selection = self.select("shared/Packages/Features/Accounts/Sources/Accounts/View.swift")
        self.assertFalse(selection.full)
        self.assertEqual(selection.changed_packages, ["Accounts"])
        self.assertEqual(selection.unit_targets, ["AccountsTests", "AppUITests"])
        self.assertEqual(selection.ui_suites, ["AppLaunchUITests", "AccountsUITests"])
        self.assertEqual(selection.local_ui_suites, ["AccountsUITests"])

    def test_api_change_runs_direct_dependents_but_not_their_ui_suites(self):
        selection = self.select("shared/Packages/Features/AccountsApi/Sources/AccountsApi/Api.swift")
        self.assertEqual(selection.unit_targets, ["AccountsTests", "AppUITests"])
        # AppUI is only a dependent: its UI suites beyond the smoke suite don't run.
        self.assertEqual(selection.ui_suites, ["AppLaunchUITests", "AccountsUITests"])
        self.assertEqual(selection.local_ui_suites, ["AccountsUITests"])

    def test_core_change_runs_direct_dependents_only(self):
        selection = self.select("shared/Packages/Core/CoreDomain/Sources/CoreDomain/Model.swift")
        # Direct dependents of CoreDomain: TestSupport (no tests), AccountsApi (no tests), Accounts, Tags, AppUI.
        self.assertEqual(selection.unit_targets, ["AccountsTests", "AppUITests", "CoreDomainTests", "TagsTests"])
        self.assertEqual(selection.ui_suites, ["AppLaunchUITests"])
        self.assertEqual(selection.local_ui_suites, [])
        self.assertIn("ask the user", selection.local_ui_reason)

    def test_dependent_of_a_dependent_is_not_selected(self):
        selection = self.select("shared/Packages/Core/TestSupport/Sources/TestSupport/Fake.swift")
        self.assertEqual(selection.unit_targets, ["AccountsTests"])
        self.assertNotIn("AppUITests", selection.unit_targets)

    def test_package_tests_change_runs_only_that_target(self):
        selection = self.select("ios/Packages/Features/Tags/Tests/TagsTests/TagTests.swift")
        self.assertEqual(selection.unit_targets, ["TagsTests"])
        self.assertEqual(selection.ui_suites, [])

    def test_ui_suite_change_runs_that_suite(self):
        selection = self.select("ios/KeepUITests/TagsUITests.swift")
        self.assertEqual(selection.unit_targets, [])
        self.assertEqual(selection.ui_suites, ["TagsUITests"])
        self.assertEqual(selection.local_ui_suites, ["TagsUITests"])

    def test_directly_edited_suite_narrows_the_local_selection(self):
        selection = self.select(
            "shared/Packages/Features/Accounts/Sources/Accounts/View.swift",
            "ios/KeepUITests/TagsUITests.swift",
        )
        self.assertEqual(selection.local_ui_suites, ["TagsUITests"])

    def test_several_feature_suites_require_asking(self):
        ui_map = json.loads(json.dumps(UI_MAP))
        ui_map["suites"]["HomeUITests"] = ["AppUI"]
        ui_map["suites"]["AppIntentsUITests"] = ["AppUI"]
        self.project.write_map(ui_map)
        selection = self.select("ios/Packages/App/AppUI/Sources/AppUI/View.swift")
        self.assertEqual(selection.local_ui_suites, [])
        self.assertIn("several edited-feature UI suites", selection.local_ui_reason)
        self.assertIn("ask the user", selection.local_ui_reason)

    def test_screenshot_test_change_gets_a_smoke_run(self):
        selection = self.select("ios/KeepUITests/Screenshots/TagsScreenshotTests.swift")
        self.assertEqual(selection.ui_suites, ["AppLaunchUITests"])
        self.assertEqual(selection.local_ui_suites, [])

    def test_app_unit_test_change_runs_app_unit_tests(self):
        selection = self.select("ios/KeepTests/StorageIntegrationTests.swift")
        self.assertEqual(selection.unit_targets, ["KeepTests"])

    def test_project_wide_changes_run_everything(self):
        for path in (
            "ios/Keep.xcodeproj/project.xcproj",
            "ios/Keep.xcworkspace/xcshareddata/swiftpm/Package.resolved",
            "ios/KeepTests/CI.xctestplan",
            "ios/KeepUITests/Support/BaseUITest.swift",
            "ios/KeepUITests/SnapshotHelper.swift",
            "ios/Keep/KeepApp.swift",
            "ios/ci_scripts/ci_post_clone.sh",
            "ios/scripts/ui_test_map.json",
        ):
            with self.subTest(path=path):
                selection = self.select("ios/Packages/Features/Tags/Sources/Tags/X.swift", path)
                self.assertTrue(selection.full)
                self.assertEqual(len(selection.unit_targets), 5)
                self.assertEqual(selection.ui_suites, UI_SUITES)
                self.assertEqual(selection.local_ui_suites, ["TagsUITests"])

    def test_project_wide_change_without_a_feature_requires_asking(self):
        selection = self.select("ios/Keep.xcodeproj/project.xcproj")
        self.assertTrue(selection.full)
        self.assertEqual(selection.local_ui_suites, [])
        self.assertIn("ask the user", selection.local_ui_reason)

    def test_files_outside_ios_and_docs_select_nothing(self):
        selection = self.select(
            "backlog/tasks/keep-1.md",
            "ios/doc/ARCHITECTURE.md",
            "ios/fastlane/Fastfile",
            "ios/Packages/Features/Tags/README.md",
            "shared/Packages/Features/Accounts/README.md",
            "android/Sources/Keep/KeepApp.swift",
        )
        self.assertTrue(selection.empty)

    def test_unreadable_diff_runs_everything(self):
        # The fixture isn't a git repository, so the diff fails.
        selection = ts.select_between("origin/main", "HEAD", self.project.ios)
        self.assertTrue(selection.full)
        self.assertIn("can't diff", selection.reasons[-1])
        self.assertIn("ask the user", selection.local_ui_reason)


class WritePlanTests(unittest.TestCase):
    def setUp(self):
        self.project = FixtureProject()
        self.addCleanup(self.project.cleanup)

    def names(self):
        return [entry["target"]["name"] for entry in self.project.plan(ts.CI_PLAN)["testTargets"]]

    def test_prunes_the_ci_plan_to_the_selection(self):
        selection = ts.select(["ios/Packages/Features/Tags/Sources/Tags/X.swift"], self.project.ios)
        ts.write_plan(selection, self.project.ios)
        self.assertEqual(self.names(), ["TagsTests", "AppUITests", "KeepUITests"])
        self.assertEqual(ts.plan_ui_suites(self.project.plan(ts.CI_PLAN)), ["AppLaunchUITests", "TagsUITests"])

    def test_drops_the_ui_target_without_suites(self):
        selection = ts.select(["ios/Packages/Features/Tags/Tests/TagsTests/T.swift"], self.project.ios)
        ts.write_plan(selection, self.project.ios)
        self.assertEqual(self.names(), ["TagsTests"])

    def test_empty_selection_keeps_a_smoke_run(self):
        ts.write_plan(ts.Selection(), self.project.ios)
        self.assertEqual(self.names(), ["KeepTests", "KeepUITests"])
        self.assertEqual(ts.plan_ui_suites(self.project.plan(ts.CI_PLAN)), ["AppLaunchUITests"])

    def test_full_selection_leaves_the_plan_alone(self):
        before = self.project.plan(ts.CI_PLAN)
        ts.write_plan(ts.select(["ios/Keep.xcodeproj/project.xcproj"], self.project.ios), self.project.ios)
        self.assertEqual(self.project.plan(ts.CI_PLAN), before)


class CheckTests(unittest.TestCase):
    def setUp(self):
        self.project = FixtureProject()
        self.addCleanup(self.project.cleanup)

    def test_complete_project_passes(self):
        self.assertEqual(ts.check(self.project.ios), [])

    def test_shared_package_missing_from_the_unit_plan_fails(self):
        directory = self.project.ios.parent / "shared/Packages/Features/Budgets"
        (directory / "Tests").mkdir(parents=True)
        (directory / "Package.swift").write_text("let package = Package()\n")
        self.assertIn(
            f"BudgetsTests (container:../shared/Packages/Features/Budgets) is not in {ts.UNIT_PLAN}",
            ts.check(self.project.ios),
        )

    def test_unmapped_ui_suite_fails(self):
        ui_map = json.loads(json.dumps(UI_MAP))
        del ui_map["suites"]["TagsUITests"]
        self.project.write_map(ui_map)
        self.assertIn(f"UI suite TagsUITests has no entry in {ts.MAP_FILE}", ts.check(self.project.ios))

    def test_unknown_package_in_map_fails(self):
        ui_map = json.loads(json.dumps(UI_MAP))
        ui_map["suites"]["TagsUITests"] = ["Tagz"]
        self.project.write_map(ui_map)
        self.assertIn(f"{ts.MAP_FILE}: TagsUITests names unknown package Tagz", ts.check(self.project.ios))

    def test_target_missing_from_ci_plan_fails(self):
        plan = self.project.plan(ts.CI_PLAN)
        plan["testTargets"] = [e for e in plan["testTargets"] if e["target"]["name"] != "TagsTests"]
        self.project.write_plan(ts.CI_PLAN, plan["testTargets"])
        self.assertIn(f"TagsTests is missing from {ts.CI_PLAN}", ts.check(self.project.ios))

    def test_package_missing_from_unit_plan_and_workspace_fails(self):
        directory = self.project.ios / "Packages" / "Features" / "Budgets"
        (directory / "Tests").mkdir(parents=True)
        (directory / "Package.swift").write_text("let package = Package()\n")
        problems = ts.check(self.project.ios)
        self.assertIn(f"BudgetsTests (container:Packages/Features/Budgets) is not in {ts.UNIT_PLAN}", problems)
        self.assertIn("Packages/Features/Budgets is not in Keep.xcworkspace", problems)


if __name__ == "__main__":
    unittest.main()
