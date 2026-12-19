#!/usr/bin/env python3
"""
Check that the current branch's Backlog.md task is ready for review or merge.

Usage (from the repo root):
  python3 -I scripts/check_backlog_task.py                      # report the branch's task, fail if it has none
  python3 -I scripts/check_backlog_task.py --require draft      # before `gh pr create --draft`
  python3 -I scripts/check_backlog_task.py --require review     # before `gh pr ready` (or a non-draft PR)
  python3 -I scripts/check_backlog_task.py --require done       # after /merge-pr set the task to Done
  python3 -I scripts/check_backlog_task.py --id KEEP-012 ...    # check a given task
  python3 -I scripts/check_backlog_task.py --hook               # Claude Code PreToolUse hook (JSON on stdin)

Finding the task: `KEEP-<n>` at the start of the branch name (`KEEP-012-Short-Topic`); a branch still named
`WAGE-<n>-…` (from before the rename to Keep) finds `KEEP-<n>`. Branches created before
the backlog have no ID; for those the task whose references contain the branch's PR URL is used.

--require draft fails when the task is still To Do or has no implementation plan: the draft PR is opened once
every phase is implemented, so Xcode Cloud can test it (ADR 0054).

--require review|done fails when:
  - the task is still To Do,
  - an acceptance criterion or Definition of Done item is unchecked,
  - the final summary is empty,
  - (done) the status isn't Done.
A missing implementation plan is only a warning there (tasks migrated with an open PR have none).

Hook mode: on a `KEEP-<n>-…` branch, `gh pr create --draft` is blocked (exit 2) when --require draft fails, and
`gh pr ready` or a non-draft `gh pr create` when --require review fails. A `git commit`, or a PR from a branch
without a task ID, only gets a warning. On `main`, or without the `backlog` CLI, the hook does nothing.
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

# Branches made before the rename to Keep (ADR 0059) still start with `WAGE-<n>`: same number, new prefix.
TASK_ID = re.compile(r"^(?:KEEP|WAGE)-(\d+)(?=-|$)", re.IGNORECASE)


def sh(args: list[str], cwd: Path | None = None) -> subprocess.CompletedProcess[str]:
    return subprocess.run(args, capture_output=True, text=True, check=False, cwd=cwd)


def repo_root() -> Path:
    return Path(sh(["git", "rev-parse", "--show-toplevel"]).stdout.strip() or ".")


def current_branch() -> str:
    return sh(["git", "rev-parse", "--abbrev-ref", "HEAD"]).stdout.strip()


def task_id_for_branch(root: Path, branch: str) -> str | None:
    match = TASK_ID.match(branch)
    if match:
        return f"KEEP-{match.group(1)}"
    if shutil.which("gh") is None:
        return None
    pr = sh(["gh", "pr", "view", branch, "--json", "url", "--jq", ".url"]).stdout.strip()
    if not pr:
        return None
    for path in sorted((root / "backlog" / "tasks").glob("*.md")):
        text = path.read_text(encoding="utf-8")
        if pr in text:
            found = re.search(r"^id:\s*(\S+)", text, re.MULTILINE)
            if found:
                return found.group(1)
    return None


def load_task(root: Path, task_id: str) -> dict | None:
    result = sh(["backlog", "task", "view", task_id, "--json"], cwd=root)
    if result.returncode != 0:
        return None
    return json.loads(result.stdout)["task"]


def problems_for(task: dict, require: str | None) -> tuple[list[str], list[str]]:
    errors: list[str] = []
    warnings: list[str] = []
    status = task.get("status") or ""
    if status == "To Do":
        errors.append("status is still To Do (set In Progress when work starts)")
    if require is None:
        return errors, warnings
    if require == "draft":
        if not (task.get("implementationPlan") or "").strip():
            errors.append("no implementation plan recorded")
        return errors, warnings
    for item in task.get("acceptanceCriteria") or []:
        if not item.get("checked"):
            errors.append(f"acceptance criterion #{item['index']} unchecked: {item['text']}")
    for item in task.get("definitionOfDone") or []:
        if not item.get("checked"):
            errors.append(f"Definition of Done #{item['index']} unchecked: {item['text']}")
    if not (task.get("finalSummary") or "").strip():
        errors.append("final summary is empty")
    if not (task.get("implementationPlan") or "").strip():
        warnings.append("no implementation plan recorded")
    if require == "done" and status != "Done":
        errors.append(f"status is {status}, expected Done")
    return errors, warnings


def check(task_id: str | None, require: str | None) -> tuple[int, str]:
    root = repo_root()
    branch = current_branch()
    task_id = task_id or task_id_for_branch(root, branch)
    if task_id is None:
        return 1, (
            f"No backlog task for branch '{branch}'. Name the branch KEEP-<id>-<Short-Topic>, "
            "or add the PR URL to the task's references."
        )
    task = load_task(root, task_id)
    if task is None:
        return 1, f"Task {task_id} not found in backlog/ (branch '{branch}')."
    errors, warnings = problems_for(task, require)
    lines = [f"{task['id']} \"{task['title']}\" [{task['status']}]"]
    lines += [f"  ✗ {e}" for e in errors]
    lines += [f"  ! {w}" for w in warnings]
    return (1 if errors else 0), "\n".join(lines)


def run_hook() -> int:
    try:
        payload = json.load(sys.stdin)
    except json.JSONDecodeError:
        return 0
    command = (payload.get("tool_input") or {}).get("command") or ""
    is_create = re.search(r"\bgh\s+pr\s+create\b", command) is not None
    is_ready = re.search(r"\bgh\s+pr\s+ready\b", command) is not None and "--undo" not in command
    is_draft = is_create and re.search(r"(^|\s)(--draft|-d)(\s|$)", command) is not None
    is_pr = is_create or is_ready
    is_commit = re.search(r"\bgit\s+commit\b", command) is not None
    if not (is_pr or is_commit) or shutil.which("backlog") is None:
        return 0
    branch = current_branch()
    if branch in ("main", "HEAD"):
        return 0

    require = ("draft" if is_draft else "review") if is_pr else None
    code, report = check(None, require)
    if code == 0:
        return 0
    # A branch from before the backlog (no KEEP-/WAGE- prefix) is only warned about, never blocked.
    if is_pr and TASK_ID.match(branch):
        what, step = ("for a draft PR", "Work") if is_draft else ("for review", "Finish")
        print(
            f"Backlog task isn't ready {what} (see the backlog-task skill, step {step}):\n" + report,
            file=sys.stderr,
        )
        return 2
    print(json.dumps({"systemMessage": "Backlog check: " + report.replace("\n", " ")}))
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--id", help="task id, e.g. KEEP-012 (default: from the branch)")
    parser.add_argument("--require", choices=["draft", "review", "done"])
    parser.add_argument("--hook", action="store_true")
    args = parser.parse_args()

    if args.hook:
        return run_hook()
    if shutil.which("backlog") is None:
        print("The backlog CLI is not installed: brew install backlog-md", file=sys.stderr)
        return 1
    code, report = check(args.id, args.require)
    print(report, file=sys.stderr if code else sys.stdout)
    return code


if __name__ == "__main__":
    sys.exit(main())
