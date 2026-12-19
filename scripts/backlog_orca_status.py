#!/usr/bin/env python3
"""
Mirror a Backlog.md status change onto the Orca workspace board.

Called by Backlog.md's `onStatusChange` hook (backlog/config.yml) from the backlog root:
  python3 -I scripts/backlog_orca_status.py "$TASK_ID" "$NEW_STATUS"

It only acts when the current branch belongs to the task (`KEEP-012-Short-Topic` for KEEP-012), so status
changes made from the planning checkout on `main`, or for subtasks, leave the board alone. Without the
`orca` CLI (Codex, CI) it does nothing. It never fails: a hook error must not block a task edit.
"""

from __future__ import annotations

import shutil
import subprocess
import sys

ORCA_STATUS = {
    "to do": "todo",
    "in progress": "in-progress",
    "in review": "in-review",
    "done": "completed",
}


def current_branch() -> str:
    result = subprocess.run(
        ["git", "rev-parse", "--abbrev-ref", "HEAD"],
        capture_output=True,
        text=True,
        check=False,
    )
    return result.stdout.strip()


def main(argv: list[str]) -> int:
    if len(argv) != 3:
        print("usage: backlog_orca_status.py <TASK_ID> <NEW_STATUS>", file=sys.stderr)
        return 0
    task_id, status = argv[1], argv[2]

    orca_status = ORCA_STATUS.get(status.strip().lower())
    orca = shutil.which("orca")
    if orca_status is None or orca is None:
        return 0
    number = task_id.upper().removeprefix("KEEP-")
    # A branch made before the rename to Keep (ADR 0059) starts with `WAGE-<n>`.
    if not current_branch().upper().startswith((f"KEEP-{number}-", f"WAGE-{number}-")):
        return 0

    result = subprocess.run(
        [orca, "worktree", "set", "--worktree", "current", "--workspace-status", orca_status],
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode != 0:
        print(f"backlog_orca_status: orca worktree set failed: {result.stderr.strip()}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
