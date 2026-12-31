#!/usr/bin/env python3
"""Check the module graph (ADR 0057, 0087): which package may depend on which, and what Domain/ folders import.

Runs on the whole codebase, as part of `fastlane lint`:
  0. The folder says which app ships a package (ADR 0087): shared/ depends on neither ios/ nor android/, and those two
     never depend on each other. Checked on `.package(path:)` edges and on imports.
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
       - every package in shared/ is in it, except the Support ones (tests and previews don't ship), and each of its
         targets has Skip/skip.yml;
       - its Android targets depend only on packages in the set and on ANDROID_EXTERNAL;
       - Skip dependencies stay inside the block, so the iOS app never resolves them;
       - the umbrella target SharedPackages of android/Package.swift lists exactly the set;
       - a file of an Android target with `@Observable` imports SwiftUI or SkipFuse: with `Observation` alone the
         macro takes Swift's own registrar, and Compose never redraws the views that read the object.
     The modules of android/Package.swift follow the rules of their kind too; one without a rule is an error. It has one
     test target, and every test file is in a folder of it.
  8. No tracked Package.resolved of the iOS build pins Skip: an Android build wrote it (android/AGENTS.md).

| Package kind                              | May depend on                                       |
|-------------------------------------------|-----------------------------------------------------|
| `App/Integration`                         | everything                                          |
| `App/AppUI`, feature implementations      | `*Api`, Core, the platform services                 |
| Storage (`SQLiteStore`, `AutomergeStore`, `AppleFileStorage`, `LocalFileStorage`, `DocumentFileStorage`) | `StorageApi`, `AutomergeStoreApi`, Core |
| Platform services (PLATFORM_SERVICES)     | `*Api`, Core                                        |
| Platform UI (`AppleSystemUI`): `App/Integration` only imports it | Core                     |
| Android services (`SpeechInput`, `ReminderAlarms`, `UsageReporting`): only the Android app imports them | `*Api`, Core |
| `*Api`                                    | other `*Api`, Core                                  |
| Core                                      | Core                                                |

Support packages have a rule each (SUPPORT_KINDS); one without a rule is an error.

| Support package | May depend on | Imported by                                        |
|-----------------|---------------|----------------------------------------------------|
| `TestSupport`   | nothing       | every package, but only in `Tests/`                |
| `PreviewMocks`  | `*Api`, Core  | features, `App/AppUI`                              |
| `DevTools`      | `*Api`, Core  | `App/Integration` only                             |

Prints the findings and exits 1, or exits 0 silently.

Usage: check_module_graph.py [--root REPO_DIR]
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
# Folder → the folders its packages may depend on (ADR 0087).
AREAS = {"shared": {"shared"}, "ios": {"ios", "shared"}, "android": {"android", "shared"}}
# Area → the folder with its packages, as <group>/<package>.
PACKAGE_FOLDERS = {"shared": Path("shared"), "ios": Path("ios/Packages")}
IGNORED_DIR_PARTS = {"build", ".build", "DerivedData", "checkouts", "SourcePackages"}

# Services the features and the shell use directly: their sheets, views and prompts, and the events of view actions.
PLATFORM_SERVICES = {"ActionAnalytics", "AppLock", "AppReview", "Monetization"}
# Modules of android/Package.swift that implement an `*Api` protocol over an Android service; only the app imports them.
ANDROID_SERVICES = {"ReminderAlarms", "SpeechInput", "UsageReporting"}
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
# Core packages whose sources may import Apple-only frameworks behind `#if`.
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
    "android-service": {"api", "core"},
    "api": {"api", "core"},
    "core": {"core"},
    "previews": {"api", "core"},
    "dev-tools": {"api", "core"},
    "unknown-support": set(),
    "unknown-android": set(),
    "test-support": set(),
}
# Kinds that see every implementation: the composition roots of the two apps.
# The Android tests that belong to no single module may use everything their modules may.
COMPOSITION_ROOTS = {"integration", "android-app", "android-tests"}

# External packages that build for Android, by the name a `.product(…, package:)` uses.
ANDROID_EXTERNAL = {"Factory", "GRDB.swift", "automerge-swift"}
SKIP_PACKAGES = {"skip", "skip-fuse", "skip-fuse-ui"}
ANDROID_MANIFEST = Path("android/Package.swift")
ANDROID_TESTS = Path("Tests/AndroidTests")  # under android/: the one test target, with a folder per module
ANDROID_APP = "Keep"
UMBRELLA = "SharedPackages"  # the target of ANDROID_MANIFEST that builds every shared package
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
    group: str  # App, Features, Services, Core, Support; Sources for a module of android/Package.swift
    directory: Path  # with Package.swift; android/ for its modules
    area: str  # shared, ios, android

    @property
    def folders(self) -> tuple[Path, ...]:
        """Where its Swift files are."""
        if self.area == "android":
            return self.directory / "Sources" / self.name, self.directory / ANDROID_TESTS / self.name
        return self.directory / "Sources", self.directory / "Tests"

    @property
    def kind(self) -> str:
        if self.area == "android":
            if self.name == ANDROID_APP:
                return "android-app"
            if self.name in STORAGE:
                return "storage"
            if self.name in ANDROID_SERVICES:
                return "android-service"
            return "unknown-android" if self.folders[0].is_dir() else "android-tests"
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


def is_allowed(source: Package, target: Package) -> bool:
    if source == target or source.kind in COMPOSITION_ROOTS or target.kind == "test-support":
        return True
    if source.kind == "storage" and target.name in STORAGE_APIS:
        return True
    return target.kind in ALLOWED[source.kind]


def is_shared_source(package: Package, parts: tuple[str, ...]) -> bool:
    """Whether a file (its path parts relative to the package) is built for Android too.

    Shared: Sources/ of the storage packages outside ios/, of every `*Api` package and of Core except CoreUI, and
    every `Domain/` folder of a feature, ported or not. A `Presentation/` folder is UI and may use Apple's behind `#if`.
    Not shared: tests, the app shells, platform services, AppleFileStorage, support packages.
    """
    if parts[0] != "Sources":
        return False
    if "Domain" in parts[1:-1] and package.kind == "feature":
        return True
    if package.kind == "api" or (package.kind == "storage" and package.area != "ios"):
        return True
    return package.kind == "core" and package.name not in NOT_SHARED_CORE and "Presentation" not in parts[1:-1]


def discover(root: Path) -> dict[Path, Package]:
    packages = {}
    for area, folder in PACKAGE_FOLDERS.items():
        for manifest in sorted((root / folder).glob("*/*/Package.swift")):
            directory = manifest.parent
            packages[directory.resolve()] = Package(directory.name, directory.parent.name, directory, area)
    return packages


def android_modules(root: Path) -> list[Package]:
    """The modules of android/Package.swift, and each folder of tests that belongs to none of them as one of its own."""
    android = root / "android"
    names = {path.name for path in (android / "Sources").glob("*") if path.is_dir() and path.name != UMBRELLA}
    names |= {path.name for path in (android / ANDROID_TESTS).glob("*") if path.is_dir()}
    return [Package(name, "Sources", android, "android") for name in sorted(names)]


def swift_files(directory: Path):
    for path in sorted(directory.rglob("*.swift")):
        if not IGNORED_DIR_PARTS.intersection(path.relative_to(directory).parts):
            yield path


def line_of(text: str, offset: int) -> int:
    return text.count("\n", 0, offset) + 1


def check_areas(area: str, manifest: Path, root: Path) -> list[str]:
    """`.package(path:)` edges that leave the folders `area` may depend on."""
    text = COMMENT_LINE.sub("", manifest.read_text(encoding="utf-8"))
    findings = []
    for match in PACKAGE_PATH.finditer(text):
        target = (manifest.parent / match.group(1)).resolve()
        folder = target.relative_to(root).parts[0] if target.is_relative_to(root) else None
        if folder in AREAS and folder not in AREAS[area]:
            findings.append(
                f"{manifest.relative_to(root)}:{line_of(text, match.start())}: {area}/ may not depend on {folder}/ "
                f"({target.name}) (ADR 0087)"
            )
    return findings


def check_manifest(package: Package, packages: dict[Path, Package], root: Path) -> list[str]:
    manifest = package.directory / "Package.swift"
    text = manifest.read_text(encoding="utf-8")
    findings = check_areas(package.area, manifest, root)
    for match in PACKAGE_PATH.finditer(text):
        target = packages.get((package.directory / match.group(1)).resolve())
        if target is not None and target.area in AREAS[package.area] and not is_allowed(package, target):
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
    found = set()
    # Another target may list this one as `.target(name:)` too; only the declaration has `dependencies:`.
    for match in re.finditer(r'\.target(\()\s*name:\s*"%s"' % re.escape(target), manifest):
        body = bracketed(manifest, match.start(1))
        dependencies = re.search(r"\bdependencies:\s*(\[)", body)
        if dependencies is None:
            continue
        entries = bracketed(body, dependencies.start(1))
        found |= {package for _, package in PRODUCT.findall(entries)}
        found |= set(re.findall(r'"([^"]+)"', PRODUCT.sub("", entries)))
    return found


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
        if not part.targets and package.area == "shared" and package.group != "Support":
            findings.append(
                f"{manifest}: {package.name} is in shared/, but has no KEEP_ANDROID block with the skipstone plugin; "
                "copy it from another package, or keep the package in ios/ (android/AGENTS.md, ADR 0087)"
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


def check_android_manifest(packages: dict[Path, Package], root: Path) -> list[str]:
    """The rules of android/Package.swift's own modules: each follows its kind's, like a package does."""
    manifest = root / ANDROID_MANIFEST
    if not manifest.is_file():
        return []  # check_umbrella reports it
    text = COMMENT_LINE.sub("", manifest.read_text(encoding="utf-8"))
    findings = check_areas("android", manifest, root)
    test_targets = text.count(".testTarget(")
    if test_targets > 1:
        findings.append(
            f"{ANDROID_MANIFEST}: {test_targets} test targets; `skip android test` runs only one of them and still passes. "
            f"Add the tests as a folder of android/{ANDROID_TESTS} (ADR 0087)"
        )
    tests = manifest.parent / "Tests"
    for path in swift_files(tests):
        if len(path.relative_to(tests).parts) < 3 or not path.is_relative_to(manifest.parent / ANDROID_TESTS):
            findings.append(
                f"{path.relative_to(root)}: outside the folders of android/{ANDROID_TESTS}, so it doesn't run or isn't "
                "checked; move it into its module's folder there (ADR 0087)"
            )
    modules = android_modules(root)
    by_name = {package.name: package for package in [*packages.values(), *modules]}
    for module in modules:
        sources = module.folders[0]
        if not sources.is_dir():
            continue  # tests only
        if module.kind == "unknown-android":
            findings.append(
                f"{sources.relative_to(root)}: no rule for this module; add it to STORAGE or ANDROID_SERVICES in check_module_graph.py (or "
                "give it a kind), and to the folders that check_swift_style.py, check_raw_colors.py and .swiftlint.yml read"
            )
        for name in sorted(declared_dependencies(text, module.name)):
            target = by_name.get(name)
            if target is not None and not is_allowed(module, target):
                findings.append(
                    f"{ANDROID_MANIFEST}: {module.name} ({module.kind}) may not depend on {name} ({target.kind})"
                )
        skip_yml = sources / "Skip" / "skip.yml"
        if not skip_yml.is_file():
            findings.append(f"{skip_yml.relative_to(root)}: missing; {module.name} builds for Android (android/AGENTS.md)")
        findings += check_observation(sources, root)
    return findings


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
    manifest = root / ANDROID_MANIFEST
    text = COMMENT_LINE.sub("", manifest.read_text(encoding="utf-8")) if manifest.is_file() else ""
    declaration = re.search(r'\.target(\()\s*name:\s*"%s"' % UMBRELLA, text)
    if declaration is None:
        return [f"{ANDROID_MANIFEST}: target {UMBRELLA} missing; it builds every shared package for Android (ADR 0083)"]
    listed = set(PRODUCT.findall(bracketed(text, declaration.start(1))))
    expected = {(target, name) for name, part in parts.items() for target in part.targets}
    return [
        f"{ANDROID_MANIFEST}: add {target} (package {name}) to {UMBRELLA}: it builds for Android, and only the umbrella "
        "proves it in CI"
        for target, name in sorted(expected - listed)
    ] + [
        f"{ANDROID_MANIFEST}: remove {target} (package {name}) from {UMBRELLA}: it has no Android part"
        for target, name in sorted(listed - expected)
    ]


def check_sources(
    package: Package,
    modules: dict[str, Package],
    root: Path,
) -> list[str]:
    findings = []
    for path in (file for folder in package.folders for file in swift_files(folder)):
        parts = path.relative_to(package.directory).parts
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
            if target is not None and target.area not in AREAS[package.area]:
                findings.append(f"{place}: {package.area}/ may not import {module} from {target.area}/ (ADR 0087)")
            elif target is not None and not is_allowed(package, target):
                findings.append(f"{place}: {package.name} ({package.kind}) may not import {module} ({target.kind})")
    return findings


def check_lock_files(root: Path) -> list[str]:
    """Reads the git index: while an Android build runs, the files on disk do pin Skip."""
    if not (root / ".git").exists():
        return []
    result = subprocess.run(
        ["git", "-C", str(root), "grep", "--cached", "-l", '"identity" : "skip"', "--",
         "shared/*Package.resolved", "ios/*Package.resolved"],
        capture_output=True, text=True,
    )
    if result.returncode > 1:
        return [f"can't read the tracked Package.resolved files: {result.stderr.strip()}"]
    return [
        f"{path}: pins Skip, so an Android build wrote it; restore it, or delete it when it's new (android/AGENTS.md)"
        for path in result.stdout.splitlines()
    ]


def check(root: Path) -> list[str]:
    packages = discover(root)
    android = android_modules(root)
    modules = {
        source.name: package
        for package in packages.values()
        for source in sorted((package.directory / "Sources").glob("*"))
        if source.is_dir()
    }
    modules.update({module.name: module for module in android})
    findings = []
    for package in packages.values():
        if package.kind == "unknown-support":
            findings.append(
                f"{package.directory.relative_to(root)}: no rule for this package; "
                "add it to SUPPORT_KINDS in check_module_graph.py"
            )
        findings += check_manifest(package, packages, root)
        findings += check_sources(package, modules, root)
    for module in android:
        findings += check_sources(module, modules, root)
    return findings + check_android(packages, root) + check_android_manifest(packages, root) + check_lock_files(root)


def main() -> int:
    parser = argparse.ArgumentParser(description="Check the module graph (ADR 0057)")
    parser.add_argument("--root", type=Path, default=REPO_ROOT)
    findings = check(parser.parse_args().root.resolve())
    for finding in findings:
        print(finding)
    if findings:
        print(f"{len(findings)} module graph problem(s); the rules are in ios/scripts/check_module_graph.py")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
