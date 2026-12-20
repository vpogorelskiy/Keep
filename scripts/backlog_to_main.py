#!/usr/bin/env python3
"""
After a PR was merged into `skip`, copy its `backlog/` changes to `main` and push them (ADR 0075).

The planning checkout is on `main`, and `backlog` there doesn't see a status set only on `skip`: without this,
a finished `skip` task and its follow-ups stay invisible until `skip` is merged. `/merge-pr` runs it.

Usage (from any checkout of the repo):
  python3 -I scripts/backlog_to_main.py <merge-commit> --task KEEP-129

It applies what the merge commit changed under `backlog/` in the planning checkout (the repo's first
worktree), commits "KEEP-129: done (merged into skip)" and pushes `main`. A file that `main` changed too is
merged three-way; on a conflict nothing is written. It stops unless the planning checkout is on `main`, is
clean and has no unpushed commit outside `backlog/`. Both sides then hold the same change, so the next sync
of `main` into `skip` merges cleanly.

Exit status: 0 done or nothing to copy, 1 stopped.
"""

from __future__ import annotations

import argparse
import subprocess
import sys
import tempfile
from pathlib import Path

REMOTE = "origin"
SOURCE = "skip"
TARGET = "main"
FOLDER = "backlog/"


class CopyError(Exception):
    pass


def git_bytes(cwd: Path, *args: str, check: bool = True) -> subprocess.CompletedProcess[bytes]:
    result = subprocess.run(["git", *args], cwd=cwd, capture_output=True, check=False)
    if check and result.returncode != 0:
        detail = (result.stderr or result.stdout).decode(errors="replace").strip()
        raise CopyError(f"git {' '.join(args)} failed: {detail}")
    return result


def git(cwd: Path, *args: str) -> str:
    return git_bytes(cwd, *args).stdout.decode().strip()


def blob(cwd: Path, revision: str, path: str) -> bytes | None:
    result = git_bytes(cwd, "cat-file", "blob", f"{revision}:{path}", check=False)
    return result.stdout if result.returncode == 0 else None


def planning_checkout(repo: Path) -> Path:
    first = git(repo, "worktree", "list", "--porcelain").splitlines()[0]
    return Path(first.removeprefix("worktree "))


def paths_of(cwd: Path, *args: str) -> list[str]:
    return [name.decode() for name in git_bytes(cwd, *args).stdout.split(b"\0") if name]


def prepare(checkout: Path) -> None:
    branch = git(checkout, "rev-parse", "--abbrev-ref", "HEAD")
    if branch != TARGET:
        raise CopyError(f"{checkout} is on {branch}, not {TARGET}.")
    if git(checkout, "status", "--porcelain"):
        raise CopyError(f"{checkout} has uncommitted changes.")
    git(checkout, "pull", "--quiet", "--ff-only", REMOTE, TARGET)
    git(checkout, "fetch", "--quiet", REMOTE, SOURCE)
    # The push at the end sends every local commit: only planning commits may go with it.
    unpushed = paths_of(checkout, "log", "--format=", "--name-only", "-z", f"{REMOTE}/{TARGET}..{TARGET}")
    others = sorted({name.strip() for name in unpushed if not name.strip().startswith(FOLDER)} - {""})
    if others:
        raise CopyError(f"{checkout} has unpushed commits outside {FOLDER} ({', '.join(others)}); push them first.")


def merged(ours: bytes, base: bytes, theirs: bytes) -> bytes | None:
    """The three-way merge of one file, or None on a conflict."""
    with tempfile.TemporaryDirectory() as folder:
        files = []
        for name, content in (("ours", ours), ("base", base), ("theirs", theirs)):
            file = Path(folder) / name
            file.write_bytes(content)
            files.append(str(file))
        result = git_bytes(Path(folder), "merge-file", "-p", *files, check=False)
    return result.stdout if result.returncode == 0 else None


def plan(checkout: Path, merge: str) -> dict[str, bytes | None]:
    """path -> new content (None: delete) for what the merge changed and `main` doesn't have yet."""
    changes: dict[str, bytes | None] = {}
    conflicts = []
    for path in paths_of(checkout, "diff", "--name-only", "--no-renames", "-z", f"{merge}^1", merge, "--", FOLDER):
        base, theirs = blob(checkout, f"{merge}^1", path), blob(checkout, merge, path)
        ours = blob(checkout, "HEAD", path)
        if ours == theirs:
            continue
        if ours == base:
            changes[path] = theirs
            continue
        result = None if None in (ours, base, theirs) else merged(ours, base, theirs)
        if result is None:
            conflicts.append(path)
        elif result != ours:
            changes[path] = result
    if conflicts:
        listing = "\n".join(f"  {path}" for path in conflicts)
        raise CopyError(f"{TARGET} and the PR both changed:\n{listing}\nNothing was written; merge them by hand.")
    return changes


def copy(repo: Path, merge: str, task: str) -> list[str]:
    checkout = planning_checkout(repo)
    prepare(checkout)
    changes = plan(checkout, merge)
    if not changes:
        return []
    for path, content in changes.items():
        file = checkout / path
        if content is None:
            file.unlink()
        else:
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_bytes(content)
    git(checkout, "add", "-A", "--", *changes)
    git(checkout, "commit", "--quiet", "-m", f"{task}: done (merged into {SOURCE})", "--", *changes)
    push = git_bytes(checkout, "push", "--quiet", REMOTE, TARGET, check=False)
    if push.returncode != 0:
        raise CopyError(f"Committed in {checkout}, but the push was rejected: {push.stderr.decode().strip()}\n"
                        f"Run: git -C '{checkout}' pull --rebase && git -C '{checkout}' push {REMOTE} {TARGET}")
    return sorted(changes)


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("merge", help="the PR's merge commit (gh pr view --json mergeCommit)")
    parser.add_argument("--task", required=True, help="task id for the commit message")
    args = parser.parse_args(argv)
    try:
        repo = Path(git(Path.cwd(), "rev-parse", "--show-toplevel"))
        copied = copy(repo, args.merge, args.task)
    except CopyError as error:
        print(error, file=sys.stderr)
        return 1
    print("\n".join([f"Pushed to {TARGET}:", *copied]) if copied else f"{TARGET} already has these changes.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
