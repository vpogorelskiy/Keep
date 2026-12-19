#!/usr/bin/env python3
"""Print the path-scoped rules (`.claude/rules/**/*.md`) whose `paths:` globs match the given files.

Claude Code loads these rules on its own when it touches a matching file; reviewers and other agents
(Codex) use this script to find the same set for a diff, e.g. the `ios-review-pr` skill.

Usage:
  rules_for_files.py FILE …            Files relative to the repo root (as `git diff --name-only` prints them).
  rules_for_files.py --base REF        Every file changed since the merge-base with REF (e.g. origin/main).
  git diff --name-only main... | rules_for_files.py -

Prints one rule path per line, then `# <rule> ← <first matching file>` comments with --why.
Rules without `paths:` apply everywhere and are always listed.
Exits 1 if a rule's front matter can't be read, so a broken rule doesn't silently drop out.
"""

import re
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
RULES_DIR = REPO_ROOT / ".claude" / "rules"


def glob_to_regex(pattern: str) -> re.Pattern:
    """Glob with `**` (any number of directories), `*` (within a segment), `?` and `{a,b}`."""
    out, i = [], 0
    while i < len(pattern):
        c = pattern[i]
        if pattern.startswith("**/", i):
            out.append("(?:.*/)?")
            i += 3
        elif pattern.startswith("**", i):
            out.append(".*")
            i += 2
        elif c == "*":
            out.append("[^/]*")
            i += 1
        elif c == "?":
            out.append("[^/]")
            i += 1
        elif c == "{":
            end = pattern.find("}", i)
            if end == -1:
                out.append(re.escape(c))
                i += 1
            else:
                out.append("(?:" + "|".join(re.escape(p) for p in pattern[i + 1:end].split(",")) + ")")
                i = end + 1
        else:
            out.append(re.escape(c))
            i += 1
    return re.compile("^" + "".join(out) + "$")


def rule_paths(rule: Path):
    """The `paths:` globs of a rule's front matter; [] when it has none (applies everywhere)."""
    text = rule.read_text(encoding="utf-8")
    if not text.startswith("---"):
        return []
    end = text.find("\n---", 3)
    if end == -1:
        raise ValueError("front matter has no closing ---")
    globs, in_paths = [], False
    for line in text[3:end].splitlines():
        if re.match(r"^paths:\s*$", line):
            in_paths = True
        elif in_paths and re.match(r"^\s+-\s+", line):
            globs.append(line.split("-", 1)[1].strip().strip("'\""))
        elif line.strip():
            in_paths = False
    return globs


def changed_files(base: str):
    mb = subprocess.run(["git", "-C", str(REPO_ROOT), "merge-base", "HEAD", base],
                        capture_output=True, text=True).stdout.strip() or base
    out = subprocess.run(["git", "-C", str(REPO_ROOT), "diff", "--name-only", mb],
                         capture_output=True, text=True).stdout
    return [line for line in out.splitlines() if line]


def main() -> int:
    args = sys.argv[1:]
    why = "--why" in args
    args = [a for a in args if a != "--why"]
    if args[:1] == ["--base"] and len(args) == 2:
        files = changed_files(args[1])
    elif args == ["-"]:
        files = [line.strip() for line in sys.stdin if line.strip()]
    else:
        files = args
    if not files:
        print(__doc__.strip(), file=sys.stderr)
        return 2

    status = 0
    for rule in sorted(RULES_DIR.rglob("*.md")):
        rel = rule.relative_to(REPO_ROOT).as_posix()
        try:
            globs = rule_paths(rule)
        except (OSError, ValueError) as error:
            print(f"error: can't read {rel}: {error}", file=sys.stderr)
            status = 1
            continue
        if not globs:
            print(rel + ("  # no paths: applies everywhere" if why else ""))
            continue
        patterns = [glob_to_regex(g) for g in globs]
        match = next((f for f in files if any(p.match(f) for p in patterns)), None)
        if match:
            print(rel + (f"  # ← {match}" if why else ""))
    return status


if __name__ == "__main__":
    sys.exit(main())
