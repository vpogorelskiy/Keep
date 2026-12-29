#!/usr/bin/env python3
"""Check the module graph (ADR 0057): which package may depend on which, and what Domain/ folders import.

Runs on the whole codebase, as part of `fastlane lint`:
  1. A `.package(path:)` edge of a Package.swift that the table below forbids.
  2. The same rule on `import` lines: Xcode can compile an import the manifest doesn't declare.
  3. SwiftUI, UIKit or CoreUI imported by a file under a `Sources/…/Domain/` folder.
  4. The storage-provider seam (ADR 0073): a module a package may not import (FORBIDDEN_IMPORTS), e.g.
     Automerge in AppleFileStorage, and Apple file APIs in AutomergeStore's sources (FORBIDDEN_APIS).
  5. An Apple-only framework (APPLE_ONLY_MODULES) imported by shared code, which also builds for Android
     (ADR 0081): see is_shared_source for what counts as shared.
  6. Combine (its import, `onReceive`, `publisher(…)`, `Timer.publish`), `ObservableObject` or `@Published`
     anywhere in a package, tests included (ADR 0074): view models are `@Observable` and streams are
     `AsyncStream`s. There is no allow-list.
  7. The Android build of the shared packages (ADR 0076, 0083). A package is in the Android set when the
     KEEP_ANDROID block of its Package.swift adds the skipstone plugin to a target:
       - every Core and `*Api` package and SHARED_SERVICES is in it, and each of its targets has Skip/skip.yml;
       - its Android targets depend only on packages in the set and on ANDROID_EXTERNAL;
       - Skip dependencies stay inside the block, so the iOS app never resolves them;
       - the umbrella package android/SharedPackages lists exactly the set;
       - a file of an Android target with `@Observable` imports SwiftUI or SkipFuse: with `Observation` alone the
         macro takes Swift's own registrar, and Compose never redraws the views that read the object.

| Package kind                              | May depend on                                       |
|-------------------------------------------|-----------------------------------------------------|
| `App/Integration`                         | everything                                          |
| `App/AppUI`, feature implementations      | `*Api`, Core, the platform services                 |
| Storage (`SQLiteStore`, `AutomergeStore`, `AppleFileStorage`, `LocalFileStorage`, `DocumentFileStorage`) | `StorageApi`, `AutomergeStoreApi`, Core |
| Platform services (PLATFORM_SERVICES)     | `*Api`, Core                                        |
| Platform UI (`AppleSystemUI`): `App/Integration` only imports it | Core                     |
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
STORAGE = {"SQLiteStore", "AutomergeStore", "AppleFileStorage", "LocalFileStorage", "DocumentFileStorage"}
# One platform's implementation of CoreUI's PlatformPresenters; only Integration registers it (ADR 0082).
PLATFORM_UI = {"AppleSystemUI"}
STORAGE_APIS = {"StorageApi", "AutomergeStoreApi"}
SUPPORT_KINDS = {"TestSupport": "test-support", "PreviewMocks": "previews", "DevTools": "dev-tools"}
UI_MODULES = {"SwiftUI", "UIKit", "CoreUI"}
# Frameworks that exist on Apple platforms only. Shared code reaches them through a protocol whose
# implementation lives in Integration (ADR 0081).
APPLE_ONLY_MODULES = {
    "UIKit", "CryptoKit", "NaturalLanguage", "Network", "os", "UserNotifications", "StoreKit",
    "LocalAuthentication", "Speech", "AVFoundation", "OSLog", "TipKit", "UniformTypeIdentifiers",
}
# Combine and its stand-ins, banned in every package. SwiftLint has the same rule for the edit hook, but it
# skips Tests/ and only sees changed lines.
COMBINE_MODULE = re.compile(r"Combine|CombineCompat|OpenCombine\w*")
OBSERVABLE_OBJECT = re.compile(r"\bObservableObject\b|@Published\b")
STRING_LITERAL = re.compile(r'"(?:[^"\\]|\\.)*"')
# Combine API that SwiftUI and Foundation offer without `import Combine`.
COMBINE_API = re.compile(r"\.(onReceive|publisher)\s*\(|\bTimer\.(publish)\s*\(")
OBSERVABLE_MACRO = re.compile(r"^\s*(?:@\w+\s+)*@Observable\b", re.MULTILINE)
COMPOSE_OBSERVATION = {"SwiftUI", "SkipFuse"}
# Shared packages by name; every *Api package and every Core package except the UI one are shared too.
SHARED_SERVICES = {
    "StorageApi", "AutomergeStoreApi", "SQLiteStore", "AutomergeStore", "LocalFileStorage", "DocumentFileStorage",
}
NOT_SHARED_CORE = {"CoreUI"}
# Storage providers move bytes; the document core stays platform-neutral (ADR 0073).
# Package → (modules it may not import, folders checked).
FORBIDDEN_IMPORTS = {
    "AppleFileStorage": ({"Automerge", "AutomergeStore"}, {"Sources", "Tests"}),
    "AutomergeStore": ({"AppleFileStorage", "UIKit", "SwiftUI", "os"}, {"Sources"}),
    "LocalFileStorage": ({"Automerge", "AutomergeStore"}, {"Sources", "Tests"}),
    "DocumentFileStorage": ({"Automerge", "AutomergeStore"}, {"Sources", "Tests"}),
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
    "platform-ui": {"core"},
    "api": {"api", "core"},  # plus a platform service's *Api product
    "core": {"core"},
    "previews": {"api", "core"},
    "dev-tools": {"api", "core"},
    "unknown-support": set(),
    "test-support": set(),
}

# External packages that build for Android, by the name a `.product(…, package:)` uses.
ANDROID_EXTERNAL = {"Factory", "GRDB.swift", "automerge-swift"}
SKIP_PACKAGES = {"skip", "skip-fuse", "skip-fuse-ui"}
UMBRELLA = Path("android/SharedPackages/Package.swift")  # from the repo root, the parent of ios/
ANDROID_BLOCK = re.compile(r'^if Context\.environment\["KEEP_ANDROID"\] == "1" \{\n.*?^\}', re.DOTALL | re.MULTILINE)
SKIPSTONE = '"skipstone"'
SKIP_DEPENDENCY = re.compile(r'skiptools/|"skip(?:stone|-[\w-]+)?"')
COMMENT_LINE = re.compile(r"^[ \t]*//.*$", re.MULTILINE)
BLOCK_TARGET = re.compile(r'\btarget\.name == "(\w+)"|\.target\(\s*name:\s*"(\w+)"')
PRODUCT = re.compile(r'\.product\(\s*name:\s*"([^"]+)",\s*package:\s*"([^"]+)"\s*\)')
PACKAGE_FOLDER = re.compile(r'"(?:App|Core|Features|Services|Support)/(\w+)"')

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
        if self.name in PLATFORM_UI:
            return "platform-ui"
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


def bracketed(text: str, start: int) -> str:
    """The text inside the bracket that opens at `start`, up to the one that closes it."""
    depth = 0
    for offset in range(start, len(text)):
        if text[offset] in "([":
            depth += 1
        elif text[offset] in ")]":
            depth -= 1
            if depth == 0:
                return text[start + 1:offset]
    return text[start + 1:]


def declared_dependencies(manifest: str, target: str) -> set[str]:
    """Packages, or targets of the same package, that a `.target(name:)` of the manifest depends on."""
    declaration = re.search(r'\.target(\()\s*name:\s*"%s"' % re.escape(target), manifest)
    if declaration is None:
        return set()
    body = bracketed(manifest, declaration.start(1))
    dependencies = re.search(r"\bdependencies:\s*(\[)", body)
    if dependencies is None:
        return set()
    entries = bracketed(body, dependencies.start(1))
    return {package for _, package in PRODUCT.findall(entries)} | set(re.findall(r'"([^"]+)"', PRODUCT.sub("", entries)))


@dataclass(frozen=True)
class AndroidPart:
    """What the KEEP_ANDROID block of a Package.swift declares."""

    targets: tuple[str, ...]  # the targets it adds skipstone to; none when the package isn't built for Android
    dependencies: dict[str, set[str]]  # target → names of packages, or of targets of the same package
    skip_outside_block: tuple[int, ...]  # lines


def read_android_part(package: Package) -> AndroidPart:
    # Comment lines are blanked, not removed, so that the line numbers stay.
    text = COMMENT_LINE.sub("", (package.directory / "Package.swift").read_text(encoding="utf-8"))
    match = ANDROID_BLOCK.search(text)
    block = match.group(0) if match else ""
    outside = [
        line_of(text, found.start())
        for found in SKIP_DEPENDENCY.finditer(text)
        if match is None or not match.start() <= found.start() < match.end()
    ]
    targets = ()
    if SKIPSTONE in block:
        targets = tuple(dict.fromkeys(a or b for a, b in BLOCK_TARGET.findall(block)))
    added = {name for _, name in PRODUCT.findall(block)} | set(PACKAGE_FOLDER.findall(block))
    # A block that assigns `package.targets` replaces the iOS targets, with their dependencies.
    replaces = re.search(r"\bpackage\.targets\s*=", block) is not None
    declared = text[:match.start()] if match and not replaces else ""
    return AndroidPart(
        targets=targets,
        dependencies={target: added | declared_dependencies(declared, target) for target in targets},
        skip_outside_block=tuple(dict.fromkeys(outside)),
    )


def check_android(packages: dict[Path, Package], root: Path) -> list[str]:
    parts = {package.name: read_android_part(package) for package in packages.values()}
    findings = []
    for package in packages.values():
        part = parts[package.name]
        manifest = (package.directory / "Package.swift").relative_to(root)
        for line in part.skip_outside_block:
            findings.append(
                f"{manifest}:{line}: Skip belongs inside the KEEP_ANDROID block; here the iOS app resolves it too (ADR 0076)"
            )
        if not part.targets and (package.kind in {"core", "api"} or package.name in SHARED_SERVICES):
            findings.append(
                f"{manifest}: {package.name} is shared, but has no KEEP_ANDROID block with the skipstone plugin; "
                "copy it from another package (android/AGENTS.md, ADR 0076)"
            )
        for target in part.targets:
            skip_yml = package.directory / "Sources" / target / "Skip" / "skip.yml"
            if not skip_yml.is_file():
                findings.append(f"{skip_yml.relative_to(root)}: missing; {target} builds for Android (android/AGENTS.md)")
            findings += check_observation(package.directory / "Sources" / target, root)
            for name in sorted(part.dependencies[target] - SKIP_PACKAGES - ANDROID_EXTERNAL - set(part.targets)):
                if name not in parts:
                    findings.append(
                        f"{manifest}: {target} builds for Android and may not depend on {name}: no Android build is known; "
                        "add it to ANDROID_EXTERNAL in check_module_graph.py once it has one"
                    )
                elif not parts[name].targets or name == package.name:
                    findings.append(f"{manifest}: {target} builds for Android and may not depend on {name}, which doesn't")
    return findings + check_umbrella(parts, root)


def check_observation(sources: Path, root: Path) -> list[str]:
    findings = []
    for path in swift_files(sources):
        text = path.read_text(encoding="utf-8")
        macro = OBSERVABLE_MACRO.search(text)
        if macro is None:
            continue
        imports = {match.group(1) for match in map(IMPORT.match, text.splitlines()) if match}
        if not imports & COMPOSE_OBSERVATION:
            findings.append(
                f"{path.relative_to(root)}:{line_of(text, macro.end())}: @Observable needs "
                "`#if canImport(SkipFuse) import SkipFuse #endif`, or Android's views don't redraw (android/AGENTS.md)"
            )
    return findings


def check_umbrella(parts: dict[str, AndroidPart], root: Path) -> list[str]:
    umbrella = root.parent / UMBRELLA
    if not umbrella.is_file():
        return [f"{UMBRELLA}: missing; it builds every shared package for Android (ADR 0083)"]
    listed = set(PRODUCT.findall(COMMENT_LINE.sub("", umbrella.read_text(encoding="utf-8"))))
    expected = {(target, name) for name, part in parts.items() for target in part.targets}
    return [
        f"{UMBRELLA}: add {target} (package {name}): it builds for Android, and only the umbrella proves it in CI"
        for target, name in sorted(expected - listed)
    ] + [
        f"{UMBRELLA}: remove {target} (package {name}): it has no Android part"
        for target, name in sorted(listed - expected)
    ]


def check_sources(
    package: Package,
    modules: dict[str, Package],
    root: Path,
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
            code = STRING_LITERAL.sub('""', line).split("//", 1)[0]
            combine_api = COMBINE_API.search(code)
            if combine_api is not None:
                findings.append(
                    f"{path.relative_to(root)}:{number}: no {next(filter(None, combine_api.groups()))}(…) in packages, "
                    "it is Combine; read `NotificationCenter.events(named:)` or another AsyncStream in `.task` (ADR 0074)"
                )
            observable = OBSERVABLE_OBJECT.search(code)
            if observable is not None:
                findings.append(
                    f"{path.relative_to(root)}:{number}: no {observable.group(0)} in packages; "
                    "use @Observable and AsyncStream (ADR 0074)"
                )
            match = IMPORT.match(line)
            if match is None:
                continue
            module = match.group(1)
            place = f"{path.relative_to(root)}:{number}"
            if COMBINE_MODULE.fullmatch(module):
                findings.append(f"{place}: no {module} in packages; use @Observable and AsyncStream (ADR 0074)")
                continue
            banned, folders = FORBIDDEN_IMPORTS.get(package.name, (set(), set()))
            if module in banned and parts[0] in folders:
                findings.append(f"{place}: {package.name} may not import {module} (ADR 0073)")
            elif shared and module in APPLE_ONLY_MODULES and not (in_domain and module in UI_MODULES):
                findings.append(
                    f"{place}: shared code may not import {module} (Apple-only); put it behind a protocol "
                    "that Integration implements, or move the code out of the shared packages (ADR 0081)"
                )
            if in_domain and module in UI_MODULES:
                findings.append(f"{place}: a Domain/ folder may not import {module}")
            target = modules.get(module)
            if target is not None and target != package and target.kind == "test-support" and parts[0] == "Sources":
                findings.append(f"{place}: {module} is for tests; Sources/ may not import it")
            if target is not None and not is_allowed(package, target, module):
                findings.append(f"{place}: {package.name} ({package.kind}) may not import {module} ({target.kind})")
    return findings


def check(root: Path) -> list[str]:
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
        findings += check_sources(package, modules, root)
    return findings + check_android(packages, root)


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
