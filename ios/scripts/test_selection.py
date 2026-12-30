#!/usr/bin/env python3
"""Which tests a change affects, and checks that the test plans are complete (ADR 0054).

Used by the `affected_tests` and `cloud_tests` fastlane lanes, by `test_all` / `test_package` (the plan
check), and by Xcode Cloud's `ci_scripts/ci_post_clone.sh`, so local and cloud runs pick the same tests.
Stdlib only: Xcode Cloud runs it with the system python3, without bundler or pip.

  test_selection.py check
      Every package with Tests/ is in the workspace, UnitTests.xctestplan and CI.xctestplan; CI holds
      exactly the targets of UnitTests + UITests; every UI suite is in ui_test_map.json and the map
      names only existing suites and packages. Exits 1 with the problems.

  test_selection.py affected [--base REF] [--head REF] [--json] [--write-plan]
      Diffs <base>...<head> (default origin/main...HEAD) and prints the selection. --write-plan prunes
      CI.xctestplan in place to it (Xcode Cloud only). A diff that can't be computed selects everything.

Packages are in `ios/Packages` and `shared/Packages` (ADR 0087); a path below is relative to ios/, so a shared
package's starts with `../shared/`, as in the test plans and the workspace.

Selection rules:
- A file in a package's sources (anything but Tests/) marks the package changed. Affected packages are
  the changed ones plus the packages that list one of them in `.package(path:)` (direct dependents).
- Unit targets: `<Dir>Tests` of affected packages that have tests, plus targets whose Tests/ changed.
  `KeepTests/*.swift` selects the app's unit tests.
- UI suites: a suite runs when one of its mapped packages changed (dependents don't count) or its own
  file changed. The smoke suite runs whenever package sources changed.
- Local task checks are narrower (ADR 0063): `local_ui_suites` is the directly edited suite, or the one
  non-smoke suite mapped to the changed feature packages. No single suite, or several, means the lane
  must ask before running UI tests. Shared UI-test changes don't widen it.
- Project-wide files (FULL_RUN_PATHS) select everything in Xcode Cloud. Markdown files select nothing.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from dataclasses import dataclass, field
from pathlib import Path

IOS_ROOT = Path(__file__).resolve().parent.parent
PLANS_DIR = "KeepTests"
UNIT_PLAN = "UnitTests.xctestplan"
UI_PLAN = "UITests.xctestplan"
CI_PLAN = "CI.xctestplan"
UI_TEST_TARGET = "KeepUITests"
APP_UNIT_TEST_TARGET = "KeepTests"
MAP_FILE = "scripts/ui_test_map.json"
WORKSPACE_DATA = "Keep.xcworkspace/contents.xcworkspacedata"
SHARED_DIR = "shared"  # next to ios/
IGNORED_DIR_PARTS = {"build", ".build", "DerivedData", "checkouts", "SourcePackages"}

# Paths (relative to ios/) whose change selects every test: the build setup, the test plans, shared
# UI-test code and the app target itself. A prefix ending in "/" matches a folder.
FULL_RUN_PATHS = (
    "Keep.xcworkspace/",
    "Keep.xcodeproj/",
    "Keep/",
    "ci_scripts/",
    f"{PLANS_DIR}/{UNIT_PLAN}",
    f"{PLANS_DIR}/{UI_PLAN}",
    f"{PLANS_DIR}/{CI_PLAN}",
    "KeepUITests/Support/",
    "scripts/test_selection.py",
    MAP_FILE,
)
# UI-test files that aren't suites and that the CI plan doesn't run: compiled, so they get a smoke run.
UI_TEST_COMPILE_ONLY_PATHS = ("KeepUITests/Screenshots/",)

PACKAGE_PATH_DEPENDENCY = re.compile(r'\.package\(\s*path:\s*"([^"]+)"')


@dataclass(frozen=True)
class Package:
    name: str
    path: str  # relative to ios/, e.g. "Packages/App/AppUI" or "../shared/Packages/Features/Accounts"
    has_tests: bool
    dependencies: frozenset[str]


@dataclass
class Selection:
    full: bool = False
    reasons: list[str] = field(default_factory=list)
    changed_packages: list[str] = field(default_factory=list)
    unit_targets: list[str] = field(default_factory=list)
    ui_suites: list[str] = field(default_factory=list)
    local_ui_suites: list[str] = field(default_factory=list)
    local_ui_reason: str | None = None

    @property
    def empty(self) -> bool:
        return not self.full and not self.unit_targets and not self.ui_suites

    def as_dict(self) -> dict:
        return {
            "full": self.full,
            "empty": self.empty,
            "reasons": self.reasons,
            "changed_packages": self.changed_packages,
            "unit_targets": self.unit_targets,
            "ui_suites": self.ui_suites,
            "local_ui_suites": self.local_ui_suites,
            "local_ui_reason": self.local_ui_reason,
        }


# --- Project model --------------------------------------------------------------------------------


def discover_packages(ios_root: Path) -> dict[str, Package]:
    repo_root = ios_root.parent
    roots = [ios_root / "Packages", repo_root / SHARED_DIR / "Packages"]
    manifests = [manifest for root in roots for manifest in sorted(root.glob("**/Package.swift"))]
    dirs = [m.parent for m in manifests if not IGNORED_DIR_PARTS.intersection(m.relative_to(repo_root).parts)]
    by_dir = {d.resolve(): d for d in dirs}
    packages = {}
    for directory in dirs:
        manifest = (directory / "Package.swift").read_text(encoding="utf-8")
        dependencies = set()
        for relative in PACKAGE_PATH_DEPENDENCY.findall(manifest):
            target = by_dir.get((directory / relative).resolve())
            if target is not None:
                dependencies.add(target.name)
        packages[directory.name] = Package(
            name=directory.name,
            path=Path(os.path.relpath(directory, ios_root)).as_posix(),
            has_tests=(directory / "Tests").is_dir(),
            dependencies=frozenset(dependencies),
        )
    return packages


def direct_dependents(packages: dict[str, Package]) -> dict[str, set[str]]:
    dependents: dict[str, set[str]] = {name: set() for name in packages}
    for package in packages.values():
        for dependency in package.dependencies:
            dependents.setdefault(dependency, set()).add(package.name)
    return dependents


def load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def plan_targets(plan: dict) -> list[dict]:
    return [entry["target"] for entry in plan.get("testTargets", [])]


def plan_ui_suites(plan: dict) -> list[str]:
    for entry in plan.get("testTargets", []):
        if entry["target"]["name"] == UI_TEST_TARGET:
            return list(entry.get("selectedTests", []))
    return []


def load_ui_map(ios_root: Path) -> dict:
    return load_json(ios_root / MAP_FILE)


# --- Selection ------------------------------------------------------------------------------------


def package_for(path: str, packages: dict[str, Package]) -> Package | None:
    best = None
    for package in packages.values():
        prefix = package.path + "/"
        if path.startswith(prefix) and (best is None or len(package.path) > len(best.path)):
            best = package
    return best


def select(changed_files: list[str], ios_root: Path = IOS_ROOT) -> Selection:
    """Selection for `changed_files`, relative to the repo root (as `git diff --name-only` prints them)."""
    packages = discover_packages(ios_root)
    ui_map = load_ui_map(ios_root)
    suites = ui_map["suites"]
    smoke = ui_map["smoke"]
    selection = Selection()

    changed: set[str] = set()
    test_only_targets: set[str] = set()
    ui_suites: set[str] = set()
    edited_ui_suites: set[str] = set()
    app_unit_tests = False
    needs_smoke = False

    for raw in changed_files:
        path = raw.strip()
        if path.startswith("ios/"):
            path = path[len("ios/"):]
        elif path.startswith(f"{SHARED_DIR}/"):
            path = f"../{path}"
        else:
            continue  # android/, backlog, docs, repo scripts
        if path.endswith(".md"):
            continue  # docs (package READMEs, ADRs) select no tests

        full_match = next((p for p in FULL_RUN_PATHS if path == p or (p.endswith("/") and path.startswith(p))), None)
        if full_match:
            selection.full = True
            selection.reasons.append(f"{path}: project-wide ({full_match})")
            continue

        package = package_for(path, packages)
        if package is not None:
            if path.startswith(package.path + "/Tests/"):
                if package.has_tests:
                    test_only_targets.add(f"{package.name}Tests")
                    selection.reasons.append(f"{path}: tests of {package.name}")
            else:
                changed.add(package.name)
            continue

        if path.startswith(f"{PLANS_DIR}/") and path.endswith(".swift"):
            app_unit_tests = True
            selection.reasons.append(f"{path}: app unit tests")
            continue

        if path.startswith(f"{UI_TEST_TARGET}/"):
            suite = Path(path).stem
            if path.endswith(".swift") and suite in suites and "/" not in path[len(UI_TEST_TARGET) + 1:]:
                ui_suites.add(suite)
                edited_ui_suites.add(suite)
                selection.reasons.append(f"{path}: UI suite {suite}")
            elif any(path.startswith(p) for p in UI_TEST_COMPILE_ONLY_PATHS):
                needs_smoke = True
                selection.reasons.append(f"{path}: compiled with the UI tests, smoke run")
            else:
                selection.full = True
                selection.reasons.append(f"{path}: shared UI-test code")
            continue
        # Docs, fastlane, design tokens, other scripts: no tests.

    local_suites, local_reason = _local_ui_selection(changed, edited_ui_suites, suites, smoke, ios_root)
    selection.local_ui_suites = local_suites
    selection.local_ui_reason = local_reason

    if selection.full:
        full = _full(selection, ios_root)
        full.local_ui_suites = local_suites
        full.local_ui_reason = local_reason
        return full

    dependents = direct_dependents(packages)
    affected = set(changed)
    for name in changed:
        affected |= dependents.get(name, set())
    for name in sorted(changed):
        selection.reasons.append(
            f"{name} changed; direct dependents: {', '.join(sorted(dependents.get(name, set()))) or 'none'}"
        )

    unit = {f"{name}Tests" for name in affected if packages[name].has_tests} | test_only_targets
    if app_unit_tests:
        unit.add(APP_UNIT_TEST_TARGET)
    for suite, suite_packages in suites.items():
        if changed.intersection(suite_packages):
            ui_suites.add(suite)
    if changed or needs_smoke:
        ui_suites.add(smoke)

    selection.changed_packages = sorted(changed)
    selection.unit_targets = sorted(unit)
    selection.ui_suites = _in_plan_order(ui_suites, ios_root)
    return selection


def _full(selection: Selection, ios_root: Path, reason: str | None = None) -> Selection:
    selection.full = True
    if reason:
        selection.reasons.append(reason)
    unit_plan = load_json(ios_root / PLANS_DIR / UNIT_PLAN)
    selection.unit_targets = sorted(target["name"] for target in plan_targets(unit_plan))
    selection.ui_suites = plan_ui_suites(load_json(ios_root / PLANS_DIR / UI_PLAN))
    return selection


def _in_plan_order(suites: set[str], ios_root: Path) -> list[str]:
    order = plan_ui_suites(load_json(ios_root / PLANS_DIR / UI_PLAN))
    return [s for s in order if s in suites] + sorted(suites - set(order))


def _local_ui_selection(
    changed: set[str], edited_ui_suites: set[str], suites: dict[str, list[str]], smoke: str, ios_root: Path
) -> tuple[list[str], str]:
    """The one suite a local task check may run without asking (ADR 0063)."""
    candidates = set(edited_ui_suites)
    if not candidates:
        candidates = {suite for suite, packages in suites.items() if changed.intersection(packages)}
        candidates.discard(smoke)
    ordered = _in_plan_order(candidates, ios_root)
    if len(ordered) == 1:
        return [ordered[0]], f"edited feature: {ordered[0]}"
    if len(ordered) > 1:
        return [], f"several edited-feature UI suites ({', '.join(ordered)}); ask the user before running them"
    return [], "no single edited-feature UI suite; ask the user before running UI tests"


def changed_files_between(base: str, head: str, repo_root: Path) -> list[str]:
    """Files changed on `head` since it forked from `base`. Raises RuntimeError when git can't tell."""
    result = subprocess.run(
        ["git", "-C", str(repo_root), "diff", "--name-only", "--no-renames", f"{base}...{head}"],
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        raise RuntimeError(result.stderr.strip() or f"git diff {base}...{head} failed")
    return [line for line in result.stdout.splitlines() if line.strip()]


def select_between(base: str, head: str, ios_root: Path = IOS_ROOT) -> Selection:
    try:
        files = changed_files_between(base, head, ios_root.parent)
    except (RuntimeError, OSError) as error:
        reason = f"can't diff {base}...{head} ({error}): running everything"
        selection = _full(Selection(), ios_root, reason)
        selection.local_ui_reason = f"{reason}; ask the user before running UI tests"
        return selection
    return select(files, ios_root)


def write_plan(selection: Selection, ios_root: Path = IOS_ROOT) -> None:
    """Prunes CI.xctestplan to `selection`. An empty selection keeps a smoke run: a test action can't
    run an empty plan."""
    path = ios_root / PLANS_DIR / CI_PLAN
    if selection.full:
        return
    unit = set(selection.unit_targets)
    suites = list(selection.ui_suites)
    if selection.empty:
        unit = {APP_UNIT_TEST_TARGET}
        suites = [load_ui_map(ios_root)["smoke"]]
    plan = load_json(path)
    kept = []
    for entry in plan["testTargets"]:
        name = entry["target"]["name"]
        if name == UI_TEST_TARGET:
            if suites:
                kept.append({**entry, "selectedTests": suites})
        elif name in unit:
            kept.append(entry)
    plan["testTargets"] = kept
    path.write_text(json.dumps(plan, indent=2) + "\n", encoding="utf-8")


def describe(selection: Selection) -> str:
    lines = []
    if selection.full:
        lines.append("Full run: every unit target and every UI suite")
    elif selection.empty:
        lines.append("No tests affected")
    lines += [f"  - {reason}" for reason in selection.reasons]
    if not selection.full:
        lines.append(f"Unit targets ({len(selection.unit_targets)}): {', '.join(selection.unit_targets) or 'none'}")
        lines.append(f"UI suites ({len(selection.ui_suites)}): {', '.join(selection.ui_suites) or 'none'}")
    return "\n".join(lines)


# --- Plan check -----------------------------------------------------------------------------------


def check(ios_root: Path = IOS_ROOT) -> list[str]:
    packages = discover_packages(ios_root)
    plans = ios_root / PLANS_DIR
    unit_plan, ui_plan, ci_plan = (load_json(plans / name) for name in (UNIT_PLAN, UI_PLAN, CI_PLAN))
    workspace = (ios_root / WORKSPACE_DATA).read_text(encoding="utf-8")
    problems = []

    unit_entries = {(t["containerPath"], t["name"]) for t in plan_targets(unit_plan)}
    for package in sorted(packages.values(), key=lambda p: p.path):
        if not package.has_tests:
            continue
        entry = (f"container:{package.path}", f"{package.name}Tests")
        if entry not in unit_entries:
            problems.append(f"{package.name}Tests (container:{package.path}) is not in {UNIT_PLAN}")
        if f'location = "group:{package.path}"' not in workspace:
            problems.append(f"{package.path} is not in Keep.xcworkspace")

    expected = {t["name"] for t in plan_targets(unit_plan)} | {t["name"] for t in plan_targets(ui_plan)}
    actual = {t["name"] for t in plan_targets(ci_plan)}
    problems += [f"{name} is missing from {CI_PLAN}" for name in sorted(expected - actual)]
    problems += [f"{name} is in {CI_PLAN} but not in {UNIT_PLAN} or {UI_PLAN}" for name in sorted(actual - expected)]

    ui_suites = plan_ui_suites(ui_plan)
    ci_suites = plan_ui_suites(ci_plan)
    problems += [f"UI suite {s} is missing from {CI_PLAN}" for s in ui_suites if s not in ci_suites]
    problems += [f"UI suite {s} is in {CI_PLAN} but not in {UI_PLAN}" for s in ci_suites if s not in ui_suites]

    ui_map = load_ui_map(ios_root)
    mapped = ui_map["suites"]
    problems += [f"UI suite {s} has no entry in {MAP_FILE}" for s in ui_suites if s not in mapped]
    problems += [f"{MAP_FILE} maps {s}, which isn't in {UI_PLAN}" for s in mapped if s not in ui_suites]
    if ui_map.get("smoke") not in ui_suites:
        problems.append(f"{MAP_FILE}: smoke suite {ui_map.get('smoke')} isn't in {UI_PLAN}")
    for suite, suite_packages in mapped.items():
        problems += [f"{MAP_FILE}: {suite} names unknown package {p}" for p in suite_packages if p not in packages]
    return problems


# --- CLI ------------------------------------------------------------------------------------------


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("check", help="check that the test plans and the UI suite map are complete")
    affected = commands.add_parser("affected", help="tests affected by <base>...<head>")
    affected.add_argument("--base", default="origin/main")
    affected.add_argument("--head", default="HEAD")
    affected.add_argument("--json", action="store_true", help="print the selection as JSON")
    affected.add_argument("--write-plan", action="store_true", help=f"prune {CI_PLAN} to the selection")
    args = parser.parse_args(argv)

    if args.command == "check":
        problems = check()
        if problems:
            print("Test plans out of date (see .claude/rules/ios/unit-tests.md, ADR 0054):", file=sys.stderr)
            for problem in problems:
                print(f"  {problem}", file=sys.stderr)
            return 1
        print("Test plans and UI suite map are complete")
        return 0

    selection = select_between(args.base, args.head)
    if args.write_plan:
        write_plan(selection)
    print(json.dumps(selection.as_dict(), indent=2) if args.json else describe(selection))
    return 0


if __name__ == "__main__":
    sys.exit(main())
