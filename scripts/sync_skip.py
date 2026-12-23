#!/usr/bin/env python3
"""
Merge `main` into the `skip` integration branch, build the iOS app and push the result (root AGENTS.md,
ADR 0075). There is no regular sync: run it when the user asks, and in KEEP-141.

Usage (from any checkout of the repo; the build takes a while and waits for the xcodebuild lock):
  python3 -I scripts/sync_skip.py            # merge, build, push; or finish a sync that stopped
  python3 -I scripts/sync_skip.py --build    # build even when `skip` already has `main` (nothing to push then)
  python3 -I scripts/sync_skip.py --abort    # drop a stopped sync and its worktree

The merge happens in its own worktree (~/Library/Caches/Keep-skip-sync/skip-sync), so the caller's checkout
isn't touched. It merges `origin/main` into `origin/skip`: what isn't pushed yet isn't synced. `skip` is pushed
only when the build passes, never with --force. On a conflict or a failed build the worktree stays: fix and
commit there (that commit is the record of the resolution), then run the script again.

Exit status: 0 done, 1 error or failed build, 2 merge conflicts.
"""

from __future__ import annotations

import argparse
import contextlib
import fcntl
import shutil
import subprocess
import sys
from collections.abc import Callable
from pathlib import Path

REMOTE = "origin"
SOURCE = "main"
TARGET = "skip"
SOURCE_REF = f"refs/remotes/{REMOTE}/{SOURCE}"
TARGET_REF = f"refs/remotes/{REMOTE}/{TARGET}"
MERGE_MESSAGE = f"Merge {SOURCE} into {TARGET}"
# The folder name becomes the simulator's (`ET-skip-sync`), so it stays fixed.
DEFAULT_WORKTREE = Path.home() / "Library" / "Caches" / "Keep-skip-sync" / "skip-sync"

# (worktree, lane) -> whether the fastlane lane succeeded
LaneRunner = Callable[[Path, str], bool]


class SyncError(Exception):
    exit_code = 1


class Conflicts(SyncError):
    exit_code = 2


def say(message: str) -> None:
    print(message, flush=True)  # fastlane writes to the same output


def git(cwd: Path, *args: str, check: bool = True) -> subprocess.CompletedProcess[str]:
    result = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, check=False)
    if check and result.returncode != 0:
        raise SyncError(f"git {' '.join(args)} failed: {(result.stderr or result.stdout).strip()}")
    return result


def is_ancestor(cwd: Path, older: str, newer: str) -> bool:
    result = git(cwd, "merge-base", "--is-ancestor", older, newer, check=False)
    if result.returncode not in (0, 1):
        raise SyncError(f"Can't compare {older} with {newer}: {result.stderr.strip()}")
    return result.returncode == 0


def run_fastlane(worktree: Path, lane: str) -> bool:
    command = ["bundle", "exec", "fastlane", lane]
    if shutil.which("rbenv"):
        command = ["rbenv", "exec", *command]
    return subprocess.run(command, cwd=worktree / "ios", check=False).returncode == 0


@contextlib.contextmanager
def single_run(worktree: Path):
    """One sync at a time: two would work in the same folder."""
    worktree.parent.mkdir(parents=True, exist_ok=True)
    with open(worktree.parent / f"{worktree.name}.lock", "w", encoding="utf-8") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise SyncError("Another sync is running; wait for it.") from None
        yield


def fetch(repo: Path) -> None:
    refspecs = [f"+refs/heads/{name}:refs/remotes/{REMOTE}/{name}" for name in (SOURCE, TARGET)]
    git(repo, "fetch", "--quiet", REMOTE, *refspecs)


def merge_in_progress(worktree: Path) -> bool:
    return git(worktree, "rev-parse", "--quiet", "--verify", "MERGE_HEAD", check=False).returncode == 0


def conflicted_files(worktree: Path) -> list[str]:
    return git(worktree, "diff", "--name-only", "--diff-filter=U").stdout.splitlines()


def changed_files(worktree: Path) -> list[str]:
    return git(worktree, "status", "--porcelain").stdout.splitlines()


def stopped_text(worktree: Path) -> str:
    return (
        f"Nothing was pushed. Fix it in {worktree}, commit there and run the script again, "
        "or drop this sync with --abort."
    )


def conflict_error(worktree: Path) -> Conflicts:
    files = "\n".join(f"  {name}" for name in conflicted_files(worktree)) or "  (all resolved, not committed)"
    return Conflicts(f"Merge conflicts:\n{files}\n{stopped_text(worktree)}")


def remove_worktree(repo: Path, worktree: Path) -> None:
    git(repo, "worktree", "remove", "--force", str(worktree))


def finish(repo: Path, worktree: Path, run_lane: LaneRunner) -> None:
    """Remove what the build left (simulator, DerivedData), then the worktree."""
    if run_lane(worktree, "cleanup_worktree"):
        remove_worktree(repo, worktree)
    else:
        say(f"Warning: cleanup_worktree failed; {worktree} is kept. Run the lane there, or --abort.")


def discard(repo: Path, worktree: Path, run_lane: LaneRunner) -> None:
    """Remove a worktree with nothing to keep, even when the cleanup fails."""
    if not run_lane(worktree, "cleanup_worktree"):
        say(f"Warning: cleanup_worktree failed; check for the simulator ET-{worktree.name} and its DerivedData.")
    remove_worktree(repo, worktree)


def has_stopped_sync(repo: Path, worktree: Path, run_lane: LaneRunner) -> bool:
    """Whether `worktree` holds a sync to finish; removes one that has nothing left to push."""
    if not worktree.exists():
        git(repo, "worktree", "prune")
        return False
    if not (worktree / ".git").exists():
        raise SyncError(f"{worktree} exists and isn't a git worktree; move it away.")
    if merge_in_progress(worktree):
        raise conflict_error(worktree)
    if is_ancestor(worktree, "HEAD", TARGET_REF):
        discard(repo, worktree, run_lane)
        return False
    if not is_ancestor(worktree, TARGET_REF, "HEAD"):
        raise SyncError(f"{TARGET} moved on {REMOTE} since the sync in {worktree} started. Run --abort, then again.")
    merged_now = git(worktree, "merge-base", SOURCE_REF, "HEAD").stdout
    merged_before = git(worktree, "merge-base", SOURCE_REF, TARGET_REF).stdout
    if merged_now == merged_before:
        raise SyncError(f"{worktree} has commits but no merge of {SOURCE}; only a sync is pushed to {TARGET}.")
    if changed_files(worktree):
        raise SyncError(f"Uncommitted changes in {worktree}; commit them first, so that what is built is pushed.")
    return True


def merge(worktree: Path) -> None:
    result = git(worktree, "merge", "--no-ff", "-m", MERGE_MESSAGE, SOURCE_REF, check=False)
    if result.returncode == 0:
        return
    if conflicted_files(worktree):
        raise conflict_error(worktree)
    raise SyncError(f"Merge failed: {(result.stderr or result.stdout).strip()}\n{stopped_text(worktree)}")


def sync(repo: Path, worktree: Path = DEFAULT_WORKTREE, run_lane: LaneRunner = run_fastlane,
         build_anyway: bool = False) -> None:
    with single_run(worktree):
        fetch(repo)
        if not has_stopped_sync(repo, worktree, run_lane):
            up_to_date = is_ancestor(repo, SOURCE_REF, TARGET_REF)
            if up_to_date and not build_anyway:
                say(f"{TARGET} already has {SOURCE}; nothing to sync.")
                return
            git(repo, "worktree", "add", "--quiet", "--detach", str(worktree), TARGET_REF)
            if not up_to_date:
                merge(worktree)

        pushes = not is_ancestor(worktree, "HEAD", TARGET_REF)
        say(f"Building the iOS app in {worktree}")
        if not run_lane(worktree, "build"):
            log = worktree / "ios" / "fastlane" / "test_output" / "logs" / "build.log"
            advice = stopped_text(worktree) if pushes else (
                f"{TARGET} already has {SOURCE} and doesn't build: fix it with a skip task. "
                "--abort removes the worktree.")
            raise SyncError(f"The iOS build failed (log: {log}).\n{advice}")
        if not pushes:
            say(f"{TARGET} already has {SOURCE} and builds.")
        else:
            changed = changed_files(worktree)
            if changed:
                listing = "\n".join(changed)
                raise SyncError(f"The build changed files, so the commit isn't what was built:\n{listing}\n"
                                f"{stopped_text(worktree)}")
            push = git(worktree, "push", REMOTE, f"HEAD:refs/heads/{TARGET}", check=False)
            if push.returncode != 0:
                raise SyncError(f"Push rejected: {push.stderr.strip()}\nNothing was forced. If {TARGET} moved, "
                                "run --abort, then again.")
            say(f"Pushed {SOURCE} merged into {TARGET}.")
        finish(repo, worktree, run_lane)


def abort(repo: Path, worktree: Path = DEFAULT_WORKTREE, run_lane: LaneRunner = run_fastlane) -> None:
    with single_run(worktree):
        if not worktree.exists():
            git(repo, "worktree", "prune")
            say("No stopped sync.")
            return
        if merge_in_progress(worktree):
            git(worktree, "merge", "--abort")  # also brings back a Fastfile with conflict markers
        discard(repo, worktree, run_lane)
        say("Sync dropped; nothing was pushed.")


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    action = parser.add_mutually_exclusive_group()
    action.add_argument("--build", action="store_true", help=f"build even when {TARGET} already has {SOURCE}")
    action.add_argument("--abort", action="store_true", help="drop a stopped sync and its worktree")
    args = parser.parse_args(argv)
    try:
        repo = Path(git(Path.cwd(), "rev-parse", "--show-toplevel").stdout.strip())
        if args.abort:
            abort(repo)
        else:
            sync(repo, build_anyway=args.build)
    except SyncError as error:
        print(error, file=sys.stderr, flush=True)
        return error.exit_code
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
