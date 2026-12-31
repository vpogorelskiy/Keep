#!/usr/bin/env python3
"""Check the Swift layout rules of `.claude/rules/ios/swift-style.md` on changed lines.

Checked (only on lines that changed, so legacy code doesn't flood the report):
  1. No `private func` / `fileprivate func` in a type's main body (they go in a `private extension`).
  2. `// MARK: - …` sections of a type body appear in the documented order, and a type body that has them
     declares no property above the first one.
  3. An `init` with two or more parameters puts each parameter on its own line, aligned.
  4. A `deps` init parameter comes first and is typed `Deps`.
  5. Unit tests (`Tests/` folders): no `Task.sleep` without a comment on that line or the one above
     saying why (`.claude/rules/ios/unit-tests.md`: wait with `waitUntil` instead).
  6. `UITestIdentifiers.swift`: every identifier constant is used by some other Swift file (a view that
     attaches it or a test that queries it); an unused one usually means a view never attached it
     (`.claude/rules/ios/ui-tests.md`).
  7. Presentation code and AppUI: a `catch` that logs `Logger.shared.error` also calls `trackError`, or
     says why not in a comment containing "not tracked" (`.claude/rules/ios/analytics.md`).
  8. `.navigationDestination(for: X.self)`: `X` conforms to `ViewAction` (`.claude/rules/ios/navigation.md`,
     Layer 1).
  9. Comment convention (`.claude/rules/ios/swift-style.md` → Comments, ADR 0072), only on lines that
     changed: `// MARK: -` with a dash, no commented-out code, no task id outside `TODO(KEEP-<n>)`; in
     non-test sources also `///` summary shape (period, length, empty line before details), no
     name-restating docs, no step narration, group labels or "shouldn't happen" comments.
Plus SwiftLint (ios/.swiftlint.yml) warnings on the same lines, including the custom correctness rules of
`.claude/rules/ios/swift-correctness.md`. A missing swiftlint or a SwiftLint failure (e.g. an invalid custom
rule) is reported as an error, never as "no issues".

Usage:
  check_swift_style.py --hook                 Claude Code PostToolUse hook: reads the hook JSON on
                                              stdin, checks the edited file against HEAD, exits 2
                                              with the findings on stderr.
  check_swift_style.py [--base REF] [FILE …]  Checks FILEs (default: every Swift file changed since
                                              the merge-base with REF, default origin/main) and
                                              exits 1 on findings.
  check_swift_style.py --all FILE …           Checks every line of FILEs.
"""

import functools
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
IOS_ROOT = REPO_ROOT / "ios"
RULE = ".claude/rules/ios/swift-style.md"

SECTION_NAMES = [
    "Public Variables",
    "Constructors",
    "UI Structure",
    "Public Methods",
    "Private Variables",
    "Constants",
]
SECTION_ORDER = [name.lower() for name in SECTION_NAMES]

TYPE_DECL = re.compile(
    r"\b(?P<kind>class|struct|actor|enum|extension|protocol)\s+(?!func\b|var\b|let\b|subscript\b)"
    r"(?P<name>[A-Za-z_][\w.]*)"
)
FUNC_DECL = re.compile(
    r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?P<mods>(?:(?:private|fileprivate|public|internal|open|final|static|"
    r"class|override|mutating|nonmutating|nonisolated|dynamic|required|convenience|@\w+)\s+)*)func\s"
)
PROPERTY_DECL = re.compile(
    r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|internal|private|fileprivate|open|static|class|lazy|weak|"
    r"unowned|final|nonisolated|override|(?:private|fileprivate|internal|public)\(set\))\s+)*(?:let|var)\s"
)
INIT_DECL = re.compile(
    r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|internal|private|fileprivate|open|convenience|required|"
    r"override|nonisolated)\s+)*init[?!]?\s*(?:<[^>]*>)?\s*\("
)
MARK = re.compile(r"^\s*//\s*MARK:\s*-\s*(?P<name>.+?)\s*$")


# MARK: - Source scanning

def strip_comments_and_strings(source: str) -> str:
    """Returns `source` with comments and string contents blanked out (newlines kept)."""
    out = list(source)
    i, n = 0, len(source)

    def blank(start: int, end: int) -> None:
        for k in range(start, min(end, n)):
            if out[k] != "\n":
                out[k] = " "

    while i < n:
        c = source[i]
        if source.startswith("//", i):
            end = source.find("\n", i)
            end = n if end == -1 else end
            blank(i, end)
            i = end
        elif source.startswith("/*", i):
            depth, j = 1, i + 2
            while j < n and depth:
                if source.startswith("/*", j):
                    depth, j = depth + 1, j + 2
                elif source.startswith("*/", j):
                    depth, j = depth - 1, j + 2
                else:
                    j += 1
            blank(i, j)
            i = j
        elif source.startswith('"""', i) or source.startswith('#"""', i):
            hashes = '#' if source[i] == '#' else ''
            start = i + len(hashes) + 3
            end = source.find('"""' + hashes, start)
            end = n if end == -1 else end + 3 + len(hashes)
            blank(i + 1, end - 1)
            i = end
        elif c == '"' or source.startswith('#"', i):
            hashes = '#' if c == '#' else ''
            j = i + len(hashes) + 1
            while j < n and source[j] != "\n":
                if source[j] == "\\" and not hashes:
                    j += 2
                    continue
                if source.startswith('"' + hashes, j):
                    j += 1 + len(hashes)
                    break
                j += 1
            blank(i + 1, j - 1)
            i = j
        else:
            i += 1
    return "".join(out)


class Scope:
    def __init__(self, kind: str, name: str, private_ext: bool):
        self.kind = kind            # "type", "extension", "protocol", "other"
        self.name = name
        self.private_ext = private_ext
        self.marks = []             # (line, section index) of ordered MARKs seen in this body
        self.has_mark = False           # any `// MARK: -` seen in this body
        self.unmarked_property = None   # line of a property declared before any MARK


def classify(header: str) -> Scope:
    matches = list(TYPE_DECL.finditer(header))
    if not matches:
        return Scope("other", "", False)
    m = matches[-1]
    if "=" in header[m.end():] or "(" in header[m.end():].split(":")[0]:
        return Scope("other", "", False)
    kind = m.group("kind")
    if kind == "extension":
        prefix = header[: m.start()].split("\n")[-1]
        return Scope("extension", m.group("name"), bool(re.search(r"\b(private|fileprivate)\b", prefix)))
    if kind == "protocol":
        return Scope("protocol", m.group("name"), False)
    return Scope("type", m.group("name"), False)


def split_params(text: str, start: int):
    """Parses the parameter list whose `(` is at `start`. Returns [(offset, param_text)], end offset."""
    params, depth, i, cur_start = [], 0, start, start + 1
    while i < len(text):
        c = text[i]
        if c in "([{":
            depth += 1
        elif c == "<" :
            depth += 1
        elif c == ">" and text[i - 1] != "-":
            depth -= 1
        elif c in ")]}":
            depth -= 1
            if depth == 0:
                if text[cur_start:i].strip():
                    params.append((cur_start, text[cur_start:i]))
                return params, i
        elif c == "," and depth == 1:
            params.append((cur_start, text[cur_start:i]))
            cur_start = i + 1
        i += 1
    return params, len(text)


def check_source(source: str):
    """Returns [(line, message, end_line)] for every rule violation in `source` (1-based lines)."""
    clean = strip_comments_and_strings(source)
    raw_lines = source.split("\n")
    line_starts = [0]
    for idx, ch in enumerate(clean):
        if ch == "\n":
            line_starts.append(idx + 1)

    def line_of(offset: int) -> int:
        lo, hi = 0, len(line_starts) - 1
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if line_starts[mid] <= offset:
                lo = mid
            else:
                hi = mid - 1
        return lo + 1

    findings = []
    stack: list[Scope] = []
    boundary = 0
    for lineno, raw in enumerate(raw_lines, 1):
        line_start = line_starts[lineno - 1]
        line_end = line_start + len(raw)
        clean_line = clean[line_start:line_end]
        scope = stack[-1] if stack else None

        if scope and scope.kind == "type":
            if not scope.has_mark and scope.unmarked_property is None and PROPERTY_DECL.match(clean_line):
                scope.unmarked_property = lineno
            fm = FUNC_DECL.match(clean_line)
            if fm and re.search(r"\b(private|fileprivate)\b(?!\()", fm.group("mods")) and "override" not in fm.group("mods"):
                findings.append((lineno, f"private method in the main body of `{scope.name}`: move it to "
                                 f"`private extension {scope.name}` under `// MARK: - Private Methods`", lineno))
            mm = MARK.match(raw)
            if mm:
                scope.has_mark = True
                name = mm.group("name").lower()
                if name == "private methods":
                    findings.append((lineno, f"`// MARK: - Private Methods` inside the main body of `{scope.name}`: "
                                     f"private methods go in `private extension {scope.name}` after the body", lineno))
                elif name in SECTION_ORDER:
                    if scope.unmarked_property is not None:
                        line = scope.unmarked_property
                        findings.append((line, f"property above the first `// MARK: -` of `{scope.name}`: put it "
                                         "under `// MARK: - Public Variables` (before `Constructors`) or, when "
                                         "private, under `// MARK: - Private Variables` (after the methods)", line))
                        scope.unmarked_property = None
                    idx = SECTION_ORDER.index(name)
                    later = [SECTION_NAMES[i] for _, i in scope.marks if i > idx]
                    if later:
                        findings.append((lineno, f"`// MARK: - {mm.group('name')}` comes after `{later[0]}` in "
                                         f"`{scope.name}`; order is " + " → ".join(SECTION_NAMES), lineno))
                    scope.marks.append((lineno, idx))

        if scope and scope.kind in ("type", "extension") and INIT_DECL.match(clean_line):
            open_paren = line_start + clean_line.index("(", clean_line.index("init"))
            params, close = split_params(clean, open_paren)
            end_line = line_of(close)
            if len(params) >= 2:
                starts = []
                for off, text in params:
                    lead = len(text) - len(text.lstrip())
                    p_off = off + lead
                    starts.append((line_of(p_off), p_off - line_starts[line_of(p_off) - 1]))
                lines = [l for l, _ in starts]
                cols = {c for _, c in starts}
                if len(set(lines)) != len(lines) or len(cols) != 1:
                    findings.append((lineno, "init with 2+ parameters: put each parameter on its own line, aligned "
                                     "(`init(` then one parameter per line, then `)`)", end_line))
            labels = [re.match(r"\s*(\w+)", t).group(1) if re.match(r"\s*(\w+)", t) else "" for _, t in params]
            if "deps" in labels:
                k = labels.index("deps")
                if k != 0:
                    findings.append((lineno, "`deps` must be the first init parameter: `init(deps: Deps, …)`", end_line))
                ptype = params[k][1].split(":", 1)[1].strip() if ":" in params[k][1] else ""
                if ptype and ptype != "Deps":
                    findings.append((lineno, f"type the deps parameter as `Deps`: add `typealias Deps = {ptype}` "
                                     f"as the first line of the type and use `init(deps: Deps, …)`", end_line))

        # Track braces on this line (after checks, so the line is judged in its enclosing scope).
        for k in range(line_start, line_end):
            ch = clean[k]
            if ch == "{":
                stack.append(classify(clean[boundary:k]))
                boundary = k + 1
            elif ch == "}":
                if stack:
                    stack.pop()
                boundary = k + 1
            elif ch == ";":
                boundary = k + 1
    return findings


# MARK: - Changed lines

def git(*args: str) -> str:
    return subprocess.run(["git", "-C", str(REPO_ROOT), *args], capture_output=True, text=True).stdout


def changed_lines(path: Path, base: str):
    """Line numbers of `path` that differ from `base`; None means every line (untracked file)."""
    rel = os.path.relpath(path, REPO_ROOT)
    if not git("ls-files", "--", rel).strip():
        return None
    lines = set()
    # A moved file is compared with the file it came from, so its legacy lines aren't reported.
    diff = git("diff", "-U0", "-M", base, "--", *moved_from(base).get(rel, []), rel)
    for m in re.finditer(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@", diff, re.M):
        start, count = int(m.group(1)), int(m.group(2) or 1)
        lines.update(range(start, start + count))
    return lines


@functools.lru_cache(maxsize=None)
def moved_from(base: str) -> dict:
    """New path -> [old path] of every file moved since `base`."""
    entries = (line.split("\t") for line in git("diff", "--name-status", "-M", "--diff-filter=R", base).splitlines())
    return {new: [old] for _, old, new in entries}


def merge_base(ref: str) -> str:
    for candidate in (ref, "main"):
        mb = git("merge-base", "HEAD", candidate).strip()
        if mb:
            return mb
    return "HEAD"


# What the checks cover, from the repo root: the iOS app, the shared packages and Android's storage modules with the
# tests in android/. The Android app (android/Sources/Keep) isn't linted yet.
CHECKED = ("ios/", "shared/", "android/Sources/DocumentFileStorage/", "android/Sources/LocalFileStorage/",
           "android/Sources/ReminderAlarms/", "android/Sources/SpeechInput/", "android/Sources/UsageReporting/",
           "android/Tests/")


def is_checked(relative: str) -> bool:
    """Whether a file (its path from the repo root) is Swift that these checks cover."""
    return (relative.endswith(".swift") and relative.startswith(CHECKED)
            and "/.build/" not in relative and "/build/" not in relative)


def changed_swift_files(base: str):
    names = set(git("diff", "--name-only", "--diff-filter=AMR", base).split())
    names |= set(git("ls-files", "--others", "--exclude-standard").split())
    return [REPO_ROOT / n for n in sorted(names) if is_checked(n)]


# MARK: - Unit tests

TASK_SLEEP = re.compile(r"\bTask\.sleep\b")


def is_unit_test(path: Path) -> bool:
    return "/Tests/" in str(path)


def check_test_sleeps(source: str):
    """`Task.sleep` in a test needs a comment on its line or the line above saying why."""
    findings = []
    raw_lines = source.split("\n")
    clean_lines = strip_comments_and_strings(source).split("\n")
    for k, clean_line in enumerate(clean_lines):
        if not TASK_SLEEP.search(clean_line):
            continue
        has_comment = "//" in raw_lines[k] or (k > 0 and raw_lines[k - 1].strip().startswith("//"))
        if not has_comment:
            findings.append((k + 1, "fixed `Task.sleep` in a test: wait with `waitUntil { … }` from TestSupport; "
                             "if nothing can be waited for, say why in a comment (unit-tests.md)", k + 1))
    return findings


# MARK: - UI test identifiers

UI_TEST_IDENTIFIERS = "UITestIdentifiers.swift"
ENUM_DECL = re.compile(r"^\s*(?:public\s+)?enum\s+(?P<name>\w+)\b")
IDENTIFIER_DECL = re.compile(r"^\s*public\s+static\s+(?:let|func)\s+(?P<name>\w+)\b")
# `A.B.c` yields (A, B) and (B, c): the second name is only looked at, not consumed.
QUALIFIED_NAME = re.compile(r"(\w+)(?=\.(\w+)\b)")


# Where views and tests live; build output and checked-out dependencies are left out.
SOURCE_DIRS = ["shared", "ios/Packages", "ios/Keep", "ios/KeepUITests", "ios/KeepTests"]


def swift_sources_except(path: Path):
    for folder in SOURCE_DIRS:
        for candidate in (REPO_ROOT / folder).rglob("*.swift"):
            if candidate == path or any(part.startswith(".") or part == "build" for part in candidate.parts):
                continue
            yield candidate


def check_ui_test_identifiers(path: Path, source: str):
    """Each identifier in `UITestIdentifiers.swift` is referenced as `<Enum>.<name>` outside the file."""
    declared = []
    enum_name = None
    for k, line in enumerate(source.split("\n")):
        enum_match = ENUM_DECL.match(line)
        if enum_match:
            enum_name = enum_match.group("name")
            continue
        decl = IDENTIFIER_DECL.match(line)
        if decl and enum_name:
            declared.append((k + 1, enum_name, decl.group("name")))
    if not declared:
        return []
    references = set()
    for other in swift_sources_except(path):
        references.update(QUALIFIED_NAME.findall(other.read_text(encoding="utf-8", errors="ignore")))
    findings = []
    for line, enum, name in declared:
        if (enum, name) in references:
            continue
        # Uses inside the file (`\(rowPrefix).…` in a row function); a value like "tags.addRow" isn't one.
        if len(re.findall(rf"(?<![\w.\"]){re.escape(name)}\b", source)) > 1:
            continue  # used inside the file (e.g. a prefix that a row(…) function builds on)
        findings.append((line, f"`{enum}.{name}` isn't used by any view or test: attach it where the element "
                         "is drawn, or remove it (ui-tests.md)", line))
    return findings


# MARK: - SwiftLint

# Problems with the tools themselves (not with the code). Reported in every mode and never filtered by
# changed lines, so a missing or misconfigured SwiftLint can't pass as "no issues".
TOOL_PROBLEMS = []


def swiftlint(path: Path):
    exe = shutil.which("swiftlint")
    if not exe:
        problem = ("swiftlint is not installed (brew install swiftlint): SwiftLint and the correctness rules "
                   "of .claude/rules/ios/swift-correctness.md were not checked")
        if problem not in TOOL_PROBLEMS:
            TOOL_PROBLEMS.append(problem)
        return []
    result = subprocess.run(
        [exe, "lint", "--quiet", "--force-exclude", "--config", str(IOS_ROOT / ".swiftlint.yml"), str(path)],
        cwd=IOS_ROOT, capture_output=True, text=True,
    )
    if "No lintable files" in result.stderr:
        return []  # the file is excluded in .swiftlint.yml (e.g. Tests/)
    # Exit 0: no error-level violations, 2: some. Anything else, or a config complaint on stderr (an invalid
    # custom rule still exits 0), means the lint didn't really run.
    complaints = [l.strip() for l in result.stderr.splitlines()
                  if re.search(r"invalid|error|could not|couldn't|failed", l, re.I)]
    if result.returncode not in (0, 2) or complaints:
        detail = complaints[0] if complaints else (result.stderr.strip().splitlines() or ["no output"])[0]
        problem = f"SwiftLint failed (exit {result.returncode}): {detail}"
        if problem not in TOOL_PROBLEMS:
            TOOL_PROBLEMS.append(problem)
    findings = []
    for line in result.stdout.splitlines():
        m = re.match(r".+?:(\d+):(?:\d+:)? (?:warning|error): (.+)$", line)
        if m:
            findings.append((int(m.group(1)), "SwiftLint: " + m.group(2), int(m.group(1))))
    return findings


# MARK: - Error tracking

CATCH_OPEN = re.compile(r"\bcatch\b[^{}\n]*\{")
LOGGER_ERROR = re.compile(r"\bLogger\.shared\.error\(")


def is_presentation_or_app_ui(path: Path) -> bool:
    text = str(path)
    return ("/Presentation/" in text or "/App/AppUI/" in text) and "/Tests/" not in text


def check_catch_tracking(source: str):
    """A `catch` that logs an error also tracks it (analytics.md), unless a comment says "not tracked"."""
    clean = strip_comments_and_strings(source)
    findings = []
    for match in CATCH_OPEN.finditer(clean):
        start, depth, i = match.end(), 1, match.end()
        while i < len(clean) and depth:
            if clean[i] == "{":
                depth += 1
            elif clean[i] == "}":
                depth -= 1
            i += 1
        body, raw_body = clean[start:i - 1], source[start:i - 1]
        logged = LOGGER_ERROR.search(body)
        if logged and "trackError" not in body and "not tracked" not in raw_body.lower():
            line = clean.count("\n", 0, start + logged.start()) + 1
            findings.append((line, "`Logger.shared.error` in a `catch` without `analytics.trackError(layer:error:"
                             "entityType:operation:)`: track it, or say why not in a comment containing "
                             "\"not tracked\" (analytics.md)", line))
    return findings


# MARK: - Navigation destinations

NAVIGATION_DESTINATION = re.compile(r"\.navigationDestination\(\s*for:\s*(?P<name>\w+)\.self")
VIEW_ACTION_DECL = re.compile(r"\b(?:enum|struct|class|extension)\s+(?P<name>\w+)\s*:[^{]*\bViewAction\b")
_VIEW_ACTION_TYPES = None


def view_action_types():
    global _VIEW_ACTION_TYPES
    if _VIEW_ACTION_TYPES is None:
        names = set()
        for candidate in swift_sources_except(None):
            try:
                text = strip_comments_and_strings(candidate.read_text(encoding="utf-8"))
            except OSError:
                continue
            names.update(m.group("name") for m in VIEW_ACTION_DECL.finditer(text))
        _VIEW_ACTION_TYPES = names
    return _VIEW_ACTION_TYPES


def check_navigation_destinations(source: str):
    """Pushed destination types conform to `ViewAction` (navigation.md, Layer 1)."""
    clean = strip_comments_and_strings(source)
    findings = []
    for match in NAVIGATION_DESTINATION.finditer(clean):
        name = match.group("name")
        if name not in view_action_types():
            line = clean.count("\n", 0, match.start()) + 1
            findings.append((line, f"`.navigationDestination(for: {name}.self)`: `{name}` must conform to "
                             "`ViewAction` (navigation.md, Layer 1)", line))
    return findings


# MARK: - Comment convention (swift-style.md → Comments, ADR 0072)

# Undashed `// MARK:`: the grouping marker always carries a dash.
UNDASHED_MARK = re.compile(r"^\s*//\s*MARK:\s(?!-)")

# A `//` line that is a dead statement: `print(…)`, a `Logger` call, or a bare assignment without
# a trailing clause (the `;` and second `=` keep prose like `// value = "x"; …` out).
COMMENTED_OUT_CODE = re.compile(
    r"^//\s*(?:print\(|Logger\.(?:shared\.)?\w+\(|\w[\w.]*\s*(?:=|\+=|-=)\s*[^=;]*$)"
)

# A `///` summary that restates the declaration instead of its contract.
TRIVIAL_DOC = re.compile(
    r"^///\s*(?:ViewModel for|Implementation of|Protocol for|(?:Class|Struct|Enum|Helpers?|Wrapper|Model) "
    r"(?:for|that|of)\b|The (?:ID|identifier) of|This \w+|These \w+|.*\bview for when\b)"
)

# A `KEEP-<n>` in a comment is history; only `TODO(KEEP-<n>)` / `FIXME(KEEP-<n>)` (open work) keeps one.
OPEN_WORK_ID = re.compile(r"\b(?:TODO|FIXME)\(KEEP-\d+\)")
TASK_ID_IN_COMMENT = re.compile(r"//.*\bKEEP-\d+")
BARE_TODO = re.compile(r"//.*\b(?:TODO|FIXME)\b(?!\(KEEP-\d+\))")

# A branch the code treats as impossible is an `assertionFailure`, not a comment.
IMPOSSIBLE_BRANCH = re.compile(
    r"^//.*\b(?:shouldn't|should not|should never|can't|cannot|can never|never) (?:happen|be reached|get here)",
    re.IGNORECASE,
)

# A standalone one-to-four-word `//` line that labels a group of lines: a `// MARK: - Name` or nothing.
GROUP_LABEL = re.compile(r"^//\s+[A-Z][\w'&,/-]*(?:\s+[\w'&,/-]+){0,3}$")
LABEL_DIRECTIVE = re.compile(r"^//\s*(?:MARK|TODO|FIXME|swiftlint|sourcery|periphery|swift-format|raw-color|Copyright)\b")

# A standalone `//` line narrating the next statement. Verb-first (or `For`/`If`/`When`/`Always`) openers
# that carry no strong justification token are the recurring shape. Colons, semicolons, parentheses and
# words like "when" or "first" don't make a why: only a stated reason does.
NARRATION_START = re.compile(
    r"^//\s*(?:Create|Get|Set|Setup|Set up|Initialize|Configure|Prepare|Build|Make|Format|Calculate|"
    r"Compute|Parse|Convert|Return|Find|Filter|Sort|Group|Map|Apply|Generate|Process|Handle|Check|"
    r"Validate|Extract|Combine|Transform|Iterate|Loop|Append|Merge|Split|Assign|Register|Subscribe|"
    r"Observe|Clear|Reset|Refresh|Reload|Toggle|Save|Load|Fetch|Update|Delete|Remove|Insert|Add|Show|"
    r"Hide|Open|Close|Read|Write|Send|Receive|Start|Stop|Draw|Render|Display|Navigate|For|If|When|"
    r"Always|Subsequent|First load|Resolve|Skip|Only update)\b"
)
NARRATION_WHY = re.compile(
    r"\(ADR|\bso\b|\bbecause\b|\binstead\b|\brather\b|\bunless\b|\buntil\b|\botherwise\b|"
    r"\bwould\b|\bmust\b|\bnever\b|n't\b|\bcan't\b|\bwithout\b|\bto avoid\b|\bwhich is why\b"
)

# `Label: reason` keeps its reason; `Label: do the thing` is narration with a prefix.
REASON_AFTER_COLON = re.compile(r"[:—–]\s+(?!(?:%s)\b)\S+(?:\s+\S+){3,}" % NARRATION_START.pattern.split("(?:", 1)[1].rsplit(")\\b", 1)[0], re.IGNORECASE)

SUMMARY_MAX_WORDS = 25


def is_test_source(path: Path) -> bool:
    return "/Tests/" in str(path) or "KeepUITests" in str(path) or "KeepTests" in str(path)


def is_localization_source(path: Path) -> bool:
    return "/Localization/" in str(path)


def doc_blocks(lines):
    """Yields (first_line_index, [stripped text after `///`]) for each run of `///` lines."""
    k = 0
    while k < len(lines):
        if lines[k].strip().startswith("///") and not lines[k].strip().startswith("////"):
            start = k
            while k < len(lines) and lines[k].strip().startswith("///"):
                k += 1
            yield start, [l.strip()[3:].strip() for l in lines[start:k]]
        else:
            k += 1


def check_doc_structure(lines):
    """Summary shape of every `///` block (1-based lines): a period-terminated first paragraph of at
    most SUMMARY_MAX_WORDS in its first sentence, then an empty `///` before the details."""
    findings = []
    for start, texts in doc_blocks(lines):
        line = start + 1
        if texts[0].startswith(("```", "-", "*", "|")) or texts[0] == "":
            continue
        paragraph = []
        for t in texts:
            if t == "" or t.startswith(("- ", "```")):
                break
            paragraph.append(t)
        first = " ".join(paragraph)
        if not re.search(r"[.:?!]$|[.:?!][)\"'`]$", first) and len(paragraph) == len(texts):
            findings.append((line, "`///` summary ends with a period (swift-style.md, Comments → Format)", line))
        sentence = re.split(r"(?<=[.!?])\s+", first)[0]
        if len(sentence.split()) > SUMMARY_MAX_WORDS:
            findings.append((line, f"`///` summary sentence is over {SUMMARY_MAX_WORDS} words: shorten it, put "
                             "the rest after an empty `///` line (swift-style.md, Comments → Format)", line))
        elif len(paragraph) > 1 and re.search(r"[.!?]$", paragraph[0]):
            findings.append((line, "`///` details follow the summary directly: put an empty `///` line between "
                             "them (swift-style.md, Comments → Format)", line))
    return findings


def check_comment_convention(source: str, test_source: bool, localization: bool = False):
    """Comment violations per `.claude/rules/ios/swift-style.md` → Comments (1-based lines).

    Undashed MARK, commented-out code and task ids are checked everywhere; doc structure, trivial docs,
    narration, group labels and impossible-branch comments only in non-test sources (tests narrate setup,
    and their `Task.sleep` comments are covered by their own rule).
    """
    findings = []
    lines = source.split("\n")
    if not test_source:
        findings += check_doc_structure(lines)
    for k, line in enumerate(lines, 1):
        stripped = line.strip()
        comment_text = OPEN_WORK_ID.sub("", line)
        if "//" in line and TASK_ID_IN_COMMENT.search(comment_text):
            findings.append((k, "task id in a comment: write the reason in words, keep an ADR link, or use "
                             "`TODO(KEEP-<n>)` for open work (swift-style.md, Comments → Task ids)", k))
        if BARE_TODO.search(line):
            findings.append((k, "TODO/FIXME needs a task: `TODO(KEEP-<n>): …` (swift-style.md, Comments → Task ids)", k))
        if not stripped.startswith("//"):
            continue
        if UNDASHED_MARK.match(line):
            findings.append((k, "`// MARK: - Name` with a dash (swift-style.md, Comments)", k))
            continue
        if stripped.startswith("///"):
            if not test_source and TRIVIAL_DOC.match(stripped):
                findings.append((k, "trivial `///` doc: state the contract, or leave the comment out "
                                 "(swift-style.md, Comments)", k))
            continue
        if COMMENTED_OUT_CODE.match(stripped):
            findings.append((k, "commented-out code: delete it (swift-style.md, Comments)", k))
        elif test_source:
            continue
        elif IMPOSSIBLE_BRANCH.match(stripped):
            findings.append((k, "an impossible branch is an `assertionFailure`, not a comment "
                             "(swift-style.md, Comments)", k))
        elif (
            not localization
            and GROUP_LABEL.match(stripped)
            and not LABEL_DIRECTIVE.match(stripped)
            and not stripped.rstrip().endswith((".", ":", ";", ","))
            and not (k < len(lines) and lines[k].strip().startswith("//"))
            and not (k >= 2 and lines[k - 2].strip().startswith("//"))
        ):
            findings.append((k, "group label: make it a `// MARK: - Name` or delete it (swift-style.md, Comments)", k))
        elif (
            not localization  # the Localization files keep plain group labels
            and len(stripped[2:].split()) >= 2  # a lone word is a label, caught above
            and NARRATION_START.match(stripped)
            and not NARRATION_WHY.search(stripped)
            and not REASON_AFTER_COLON.search(stripped)
        ):
            findings.append((k, "step narration: write the why, or leave the code uncommented "
                             "(swift-style.md, Comments)", k))
    # One finding per line and kind of problem: a doc flagged as trivial doesn't also report its period.
    by_line = {}
    for f in findings:
        by_line[(f[0], f[1][:12])] = f
    trivial_lines = {f[0] for f in findings if f[1].startswith("trivial")}
    return sorted(f for f in by_line.values() if f[0] not in trivial_lines or f[1].startswith("trivial"))


def report(path: Path, base, all_lines: bool):
    try:
        source = path.read_text(encoding="utf-8")
    except OSError:
        return []
    findings = check_source(source) + check_comment_convention(source, is_test_source(path), is_localization_source(path)) + swiftlint(path)
    if is_unit_test(path):
        findings += check_test_sleeps(source)
    if path.name == UI_TEST_IDENTIFIERS:
        findings += check_ui_test_identifiers(path, source)
    if is_presentation_or_app_ui(path):
        findings += check_catch_tracking(source)
    if ".navigationDestination(" in source:
        findings += check_navigation_destinations(source)
    if all_lines:
        return sorted(findings)
    lines = changed_lines(path, base)
    if lines is None:
        return sorted(findings)
    return sorted(f for f in findings if any(l in lines for l in range(f[0], f[2] + 1)))


def format_findings(path: Path, findings) -> str:
    rel = os.path.relpath(path, REPO_ROOT)
    return "\n".join(f"{rel}:{line}: {msg}" for line, msg, _ in findings)


def main() -> int:
    args = sys.argv[1:]
    if args[:1] == ["--hook"]:
        try:
            payload = json.load(sys.stdin)
        except ValueError:
            return 0
        file_path = (payload.get("tool_input") or {}).get("file_path") or ""
        path = Path(file_path).resolve() if file_path else None
        if not path or not path.is_relative_to(REPO_ROOT) or not is_checked(path.relative_to(REPO_ROOT).as_posix()):
            return 0
        findings = report(path, "HEAD", all_lines=False)
        if TOOL_PROBLEMS:
            print("Swift checks couldn't run completely:\n" + "\n".join(TOOL_PROBLEMS), file=sys.stderr)
            if not findings:
                return 2
        if not findings:
            return 0
        print(f"Swift checks found issues on lines you changed ({RULE}, .claude/rules/ios/swift-correctness.md). "
              "Fix them now:\n"
              + format_findings(path, findings), file=sys.stderr)
        return 2

    all_lines = "--all" in args
    args = [a for a in args if a != "--all"]
    base_ref = "origin/main"
    if "--base" in args:
        k = args.index("--base")
        base_ref = args[k + 1]
        del args[k:k + 2]
    base = merge_base(base_ref)
    files = [Path(a).resolve() for a in args] or changed_swift_files(base)
    total = 0
    for path in files:
        findings = report(path, base, all_lines)
        if findings:
            total += len(findings)
            print(format_findings(path, findings))
    for problem in TOOL_PROBLEMS:
        print(f"error: {problem}")
    if TOOL_PROBLEMS and not total:
        return 1
    if total:
        print(f"\n{total} issue(s). Rules: {RULE}, .claude/rules/ios/swift-correctness.md")
        return 1
    print(f"Swift style: no issues in {len(files)} changed file(s).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
