#!/usr/bin/env python3
"""Check the module graph (ADR 0057): which package may depend on which, and what Domain/ folders import.

Runs on the whole codebase, as part of `fastlane lint`:
  1. A `.package(path:)` edge of a Package.swift that the table below forbids.
  2. The same rule on `import` lines: Xcode can compile an import the manifest doesn't declare.
  3. SwiftUI, UIKit or CoreUI imported by a file under a `Sources/…/Domain/` folder.
  4. The storage-provider seam (ADR 0073): a module a package may not import (FORBIDDEN_IMPORTS), e.g.
     Automerge in AppleFileStorage, and Apple file APIs in AutomergeStore's sources (FORBIDDEN_APIS).
  5. An Apple-only framework (APPLE_ONLY_MODULES) imported by shared code, which also builds for Android
     (ADR 0081): see is_shared_source for what counts as shared. Combine joins the list after KEEP-136.

| Package kind                              | May depend on                                       |
|-------------------------------------------|-----------------------------------------------------|
| `App/Integration`                         | everything                                          |
| `App/AppUI`, feature implementations      | `*Api`, Core, the platform services                 |
| Storage (`SQLiteStore`, `AutomergeStore`, `AppleFileStorage`) | `StorageApi`, `AutomergeStoreApi`, Core |
| Platform services (PLATFORM_SERVICES)     | `*Api`, Core                                        |
| `*Api`                                    | other `*Api`, Core, a platform service's `*Api` product |
| Core                                      | Core                                                |

Support packages have a rule each (SUPPORT_KINDS); one without a rule is an error.

| Support package | May depend on | Imported by                                        |
|-----------------|---------------|----------------------------------------------------|
| `TestSupport`   | nothing       | every package, but only in `Tests/`                |
| `PreviewMocks`  | `*Api`, Core  | features, `App/AppUI`                              |
| `DevTools`      | `*Api`, Core  | `App/Integration` only                             |

Prints the findings and exits 1, or exits 0 silently.

Usage: check_module_graph.py [--root IOS_DIR]
"""

from __future__ import annotations

import argparse
import re
import sys
from dataclasses import dataclass
from pathlib import Path

IOS_ROOT = Path(__file__).resolve().parent.parent
IGNORED_DIR_PARTS = {"build", ".build", "DerivedData", "checkouts", "SourcePackages"}

# Services whose sheets, views and prompts the features and the shell use directly.
PLATFORM_SERVICES = {"AppLock", "AppReview", "Monetization"}
STORAGE = {"SQLiteStore", "AutomergeStore", "AppleFileStorage"}
STORAGE_APIS = {"StorageApi", "AutomergeStoreApi"}
SUPPORT_KINDS = {"TestSupport": "test-support", "PreviewMocks": "previews", "DevTools": "dev-tools"}
UI_MODULES = {"SwiftUI", "UIKit", "CoreUI"}
# Frameworks that exist on Apple platforms only. Shared code reaches them through a protocol whose
# implementation lives in Integration (ADR 0081).
APPLE_ONLY_MODULES = {
    "UIKit", "CryptoKit", "NaturalLanguage", "Network", "os", "UserNotifications", "StoreKit",
    "LocalAuthentication", "Speech", "AVFoundation",
}
# Apple-only too, but the view models and use cases still use it. KEEP-136 moves them to AsyncStream and
# puts Combine in APPLE_ONLY_MODULES (this set then goes away).
PENDING_APPLE_ONLY_MODULES = {"Combine"}
# Shared packages by name; every *Api package and every Core package except the UI one are shared too.
SHARED_SERVICES = {"StorageApi", "AutomergeStoreApi", "SQLiteStore", "AutomergeStore"}
NOT_SHARED_CORE = {"CoreUI"}
# Hits that KEEP-137 removes phase by phase: (path relative to ios/, module). A new hit fails at once, and so does
# an entry whose hit is gone, so each phase deletes its lines. Empty at the end of KEEP-137.
BASELINE = frozenset({
    ("Packages/Core/CoreDomain/Sources/CoreDomain/ValueObjects/MerchantKey.swift", "CryptoKit"),
    ("Packages/Core/CoreDomain/Sources/CoreDomain/ValueObjects/OccurrenceID.swift", "CryptoKit"),
    ("Packages/Services/SQLiteStore/Sources/SQLiteStore/Database/LocalStoreDiagnostics.swift", "CryptoKit"),
    ("Packages/Core/CoreUtilities/Sources/CoreUtilities/Logging/Logger.swift", "os"),
    ("Packages/Services/StorageApi/Sources/StorageApi/Bundle+BuildSetting.swift", "os"),
    ("Packages/Core/CoreUtilities/Sources/CoreUtilities/Helpers/UIApplicationBackgroundTasks.swift", "UIKit"),
    ("Packages/Core/CoreUtilities/Sources/CoreUtilities/Notifications/AppBadgeSetting.swift", "UserNotifications"),
    ("Packages/Features/Recurring/Sources/Recurring/Domain/RecurringReminderNotificationCenter.swift", "UserNotifications"),
    ("Packages/Features/WalletPayments/Sources/WalletPayments/Domain/WalletPaymentNotifier.swift", "UserNotifications"),
    ("Packages/Core/Icons/Sources/Icons/Domain/Search/IconText.swift", "NaturalLanguage"),
})
# Storage providers move bytes; the document core stays platform-neutral (ADR 0073).
# Package → (modules it may not import, folders checked).
FORBIDDEN_IMPORTS = {
    "AppleFileStorage": ({"Automerge", "AutomergeStore"}, {"Sources", "Tests"}),
    "AutomergeStore": ({"AppleFileStorage", "UIKit", "SwiftUI", "os"}, {"Sources"}),
}
# Package → Apple file APIs its Sources/ may not use, outside comments.
FORBIDDEN_APIS = {
    "AutomergeStore": re.compile(
        r"\b(UIDocument|NSFileVersion|NSFileCoordinator|NSFilePresenter|bookmarkData|"
        r"startAccessingSecurityScopedResource|\w*[Uu]biquit\w*)\b"
    ),
}

ALLOWED = {
    "shell": {"api", "core", "platform", "previews"},
    "feature": {"api", "core", "platform", "previews"},
    "storage": {"core"},  # plus STORAGE_APIS
    "platform": {"api", "core"},
    "api": {"api", "core"},  # plus a platform service's *Api product
    "core": {"core"},
    "previews": {"api", "core"},
    "dev-tools": {"api", "core"},
    "unknown-support": set(),
    "test-support": set(),
}

PACKAGE_PATH = re.compile(r'\.package\(\s*(?:name:\s*"[^"]*",\s*)?path:\s*"([^"]+)"')
IMPORT = re.compile(
    r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:public\s+|internal\s+|package\s+|private\s+|fileprivate\s+)?"
    r"import\s+(?:(?:class|struct|enum|protocol|typealias|func|var|let)\s+)?(\w+)"
)


@dataclass(frozen=True)
class Package:
    name: str
    group: str  # App, Features, Services, Core, Support
    directory: Path

    @property
    def kind(self) -> str:
        if self.name == "Integration":
            return "integration"
        if self.group == "App":
            return "shell"
        if self.group == "Support":
            return SUPPORT_KINDS.get(self.name, "unknown-support")
        if self.group == "Core":
            return "core"
        if self.name.endswith("Api"):
            return "api"
        if self.name in STORAGE:
            return "storage"
        if self.name in PLATFORM_SERVICES:
            return "platform"
        return "feature"


def is_allowed(source: Package, target: Package, module: str | None = None) -> bool:
    """`module` is the imported module; None for a manifest edge, which doesn't name the product."""
    if source == target or source.kind == "integration" or target.kind == "test-support":
        return True
    if source.kind == "storage" and target.name in STORAGE_APIS:
        return True
    if source.kind == "api" and target.kind == "platform":
        return module is None or module.endswith("Api")
    return target.kind in ALLOWED[source.kind]


def is_shared_source(package: Package, parts: tuple[str, ...]) -> bool:
    """Whether a file (its path parts relative to the package) is built for Android too.

    Shared: Sources/ of the storage and sync-document packages, of every `*Api` package and of Core except
    CoreUI, and every `Domain/` folder of a feature. A `Presentation/` folder is UI and stays Apple's.
    Not shared: tests, the app shell, platform services, AppleFileStorage, support packages.
    """
    if parts[0] != "Sources":
        return False
    if "Domain" in parts[1:-1] and package.kind == "feature":
        return True
    if package.kind == "api" or package.name in SHARED_SERVICES:
        return True
    return package.kind == "core" and package.name not in NOT_SHARED_CORE and "Presentation" not in parts[1:-1]


def discover(root: Path) -> dict[Path, Package]:
    packages = {}
    for manifest in sorted((root / "Packages").glob("*/*/Package.swift")):
        directory = manifest.parent
        packages[directory.resolve()] = Package(directory.name, directory.parent.name, directory)
    return packages


def swift_files(directory: Path):
    for path in sorted(directory.rglob("*.swift")):
        if not IGNORED_DIR_PARTS.intersection(path.relative_to(directory).parts):
            yield path


def line_of(text: str, offset: int) -> int:
    return text.count("\n", 0, offset) + 1


def check_manifest(package: Package, packages: dict[Path, Package], root: Path) -> list[str]:
    manifest = package.directory / "Package.swift"
    text = manifest.read_text(encoding="utf-8")
    findings = []
    for match in PACKAGE_PATH.finditer(text):
        target = packages.get((package.directory / match.group(1)).resolve())
        if target is not None and not is_allowed(package, target):
            findings.append(
                f"{manifest.relative_to(root)}:{line_of(text, match.start())}: {package.name} ({package.kind}) "
                f"may not depend on {target.name} ({target.kind})"
            )
    return findings


def check_sources(
    package: Package,
    modules: dict[str, Package],
    root: Path,
    apple_only: frozenset[str],
    baseline: frozenset[tuple[str, str]],
    seen: set[tuple[str, str]],
) -> list[str]:
    findings = []
    for path in swift_files(package.directory):
        parts = path.relative_to(package.directory).parts
        if parts[0] not in {"Sources", "Tests"}:
            continue
        in_domain = parts[0] == "Sources" and "Domain" in parts[1:-1]
        shared = is_shared_source(package, parts)
        api_pattern = FORBIDDEN_APIS.get(package.name) if parts[0] == "Sources" else None
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if api_pattern is not None:
                api = api_pattern.search(line.split("//", 1)[0])
                if api is not None:
                    findings.append(
                        f"{path.relative_to(root)}:{number}: {package.name} may not use {api.group(1)}; "
                        "file access belongs to a storage provider (ADR 0073)"
                    )
            match = IMPORT.match(line)
            if match is None:
                continue
            module = match.group(1)
            place = f"{path.relative_to(root)}:{number}"
            banned, folders = FORBIDDEN_IMPORTS.get(package.name, (set(), set()))
            if module in banned and parts[0] in folders:
                findings.append(f"{place}: {package.name} may not import {module} (ADR 0073)")
            elif shared and module in apple_only and not (in_domain and module in UI_MODULES):
                key = (str(path.relative_to(root)), module)
                if key in baseline:
                    seen.add(key)
                else:
                    findings.append(
                        f"{place}: shared code may not import {module} (Apple-only); use a protocol that "
                        "Integration implements, or shared code (ADR 0081)"
                    )
            if in_domain and module in UI_MODULES:
                findings.append(f"{place}: a Domain/ folder may not import {module}")
            target = modules.get(module)
            if target is not None and target != package and target.kind == "test-support" and parts[0] == "Sources":
                findings.append(f"{place}: {module} is for tests; Sources/ may not import it")
            if target is not None and not is_allowed(package, target, module):
                findings.append(f"{place}: {package.name} ({package.kind}) may not import {module} ({target.kind})")
    return findings


def check(root: Path, apple_only: frozenset[str] = frozenset(APPLE_ONLY_MODULES)) -> list[str]:
    baseline = BASELINE
    seen: set[tuple[str, str]] = set()
    packages = discover(root)
    modules = {
        source.name: package
        for package in packages.values()
        for source in sorted((package.directory / "Sources").glob("*"))
        if source.is_dir()
    }
    findings = []
    for package in packages.values():
        if package.kind == "unknown-support":
            findings.append(
                f"Packages/Support/{package.name}: no rule for this package; add it to SUPPORT_KINDS in check_module_graph.py"
            )
        findings += check_manifest(package, packages, root)
        findings += check_sources(package, modules, root, apple_only, baseline, seen)
    for path, module in sorted(baseline - seen):
        findings.append(f"{path}: no longer imports {module}; delete its line from BASELINE in check_module_graph.py")
    return findings


def main() -> int:
    parser = argparse.ArgumentParser(description="Check the module graph (ADR 0057)")
    parser.add_argument("--root", type=Path, default=IOS_ROOT)
    findings = check(parser.parse_args().root.resolve())
    for finding in findings:
        print(finding)
    if findings:
        print(f"{len(findings)} module graph problem(s); the rules are in ios/scripts/check_module_graph.py")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
