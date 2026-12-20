#!/usr/bin/env python3
"""
Print the base branch of a Backlog.md task: `skip` for a task labelled `skip-branch`, otherwise `main`.

Usage (from the repo root):
  python3 -I scripts/task_base_branch.py KEEP-129    # a given task
  python3 -I scripts/task_base_branch.py             # the task of the current branch (`main` without an ID)

The `skip` branch holds the Skip-specific work of the Android plan (root AGENTS.md, ADR 0074). A task that
starts from `release/ios-<x.y.z>` (ADR 0068) gets that base from whoever starts it, not from this script.
Fails, rather than answering `main`, when the `backlog` CLI is missing or the task isn't found.
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

SKIP_LABEL = "skip-branch"
SKIP_BRANCH = "skip"
DEFAULT_BRANCH = "main"

# The same prefixes `check_backlog_task.py` accepts (`WAGE-<n>` is from before the rename, ADR 0059).
TASK_ID = re.compile(r"^(?:KEEP|WAGE)-(\d+)(?=-|$)", re.IGNORECASE)


def base_for_task(task: dict) -> str:
    """The base branch of a task as `backlog task view --json` returns it."""
    return SKIP_BRANCH if SKIP_LABEL in (task.get("labels") or []) else DEFAULT_BRANCH


def sh(args: list[str], cwd: Path | None = None) -> subprocess.CompletedProcess[str]:
    return subprocess.run(args, capture_output=True, text=True, check=False, cwd=cwd)


def load_task(root: Path, task_id: str) -> dict:
    if shutil.which("backlog") is None:
        raise LookupError("The backlog CLI is not installed: brew install backlog-md")
    result = sh(["backlog", "task", "view", task_id, "--json"], cwd=root)
    if result.returncode != 0:
        raise LookupError(f"Task {task_id} not found: {(result.stderr or result.stdout).strip()}")
    return json.loads(result.stdout)["task"]


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("task_id", nargs="?", help="task id, e.g. KEEP-129 (default: from the branch)")
    task_id = parser.parse_args(argv).task_id

    top = sh(["git", "rev-parse", "--show-toplevel"])
    if top.returncode != 0:
        print(f"Not a git checkout: {top.stderr.strip()}", file=sys.stderr)
        return 1
    root = Path(top.stdout.strip())
    if task_id is None:
        match = TASK_ID.match(sh(["git", "rev-parse", "--abbrev-ref", "HEAD"]).stdout.strip())
        if match is None:
            print(DEFAULT_BRANCH)
            return 0
        task_id = f"KEEP-{match.group(1)}"
    try:
        print(base_for_task(load_task(root, task_id)))
    except LookupError as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
