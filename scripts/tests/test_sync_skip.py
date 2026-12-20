"""Tests of scripts/sync_skip.py on temporary repositories; the fastlane lanes are stubbed.

Run from the repo root: python3 -I -m unittest discover -s scripts/tests -t scripts/tests
"""

import contextlib
import importlib.util
import io
import sys
import unittest
from pathlib import Path

TESTS = Path(__file__).resolve().parent


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


fixture = load("repo_fixture", TESTS / "repo_fixture.py")
sync_skip = load("sync_skip", TESTS.parent / "sync_skip.py")


class Lanes:
    """Records the lanes run; `during_build` stands for what happens while the app builds."""

    def __init__(self, build=True, cleanup=True, during_build=None):
        self.results = {"build": build, "cleanup_worktree": cleanup}
        self.during_build = during_build
        self.ran = []

    def __call__(self, worktree, lane):
        self.ran.append(lane)
        if lane == "build" and self.during_build:
            self.during_build(worktree)
        return self.results[lane]


class SyncTestCase(unittest.TestCase):
    def setUp(self):
        self.repos = fixture.RepoFixture()
        self.addCleanup(self.repos.cleanup)
        self.worktree = self.repos.root / "cache" / "skip-sync"

    def sync(self, lanes, **options):
        with contextlib.redirect_stdout(io.StringIO()):
            sync_skip.sync(self.repos.repo, self.worktree, lanes, **options)

    def stop(self, lanes, error=sync_skip.SyncError):
        with self.assertRaises(error) as raised:
            self.sync(lanes)
        return str(raised.exception)

    def diverge(self, conflicting=False):
        self.repos.commit_on("main", "shared.txt" if conflicting else "main.txt", "from main\n")
        self.repos.commit_on("skip", "shared.txt" if conflicting else "skip.txt", "from skip\n")

    def resolve(self):
        (self.worktree / "shared.txt").write_text("resolved\n", encoding="utf-8")
        fixture.git(self.worktree, "add", "shared.txt")
        fixture.git(self.worktree, "commit", "-qm", "Merge main into skip")


class CleanSyncTests(SyncTestCase):
    def test_merges_builds_pushes_and_cleans_up(self):
        self.diverge()
        main, skip = self.repos.origin_sha("main"), self.repos.origin_sha("skip")
        lanes = Lanes()
        self.sync(lanes)
        parents = fixture.git(self.repos.origin, "rev-list", "--parents", "-n1", "skip").split()[1:]
        self.assertEqual(parents, [skip, main])
        self.assertEqual(lanes.ran, ["build", "cleanup_worktree"])
        self.assertFalse(self.worktree.exists())
        self.assertEqual(self.repos.origin_sha("main"), main)

    def test_leaves_the_callers_checkout_alone(self):
        self.diverge()
        head = fixture.git(self.repos.repo, "rev-parse", "HEAD")
        self.sync(Lanes())
        self.assertEqual(fixture.git(self.repos.repo, "rev-parse", "HEAD"), head)
        self.assertEqual(fixture.git(self.repos.repo, "status", "--porcelain"), "")

    def test_up_to_date_does_nothing(self):
        lanes = Lanes()
        self.sync(lanes)
        self.assertEqual(lanes.ran, [])
        self.assertFalse(self.worktree.exists())

    def test_build_anyway_builds_an_up_to_date_skip_and_pushes_nothing(self):
        skip = self.repos.origin_sha("skip")
        lanes = Lanes()
        self.sync(lanes, build_anyway=True)
        self.assertEqual(lanes.ran, ["build", "cleanup_worktree"])
        self.assertEqual(self.repos.origin_sha("skip"), skip)
        self.assertFalse(self.worktree.exists())

    def test_failed_cleanup_keeps_the_worktree_until_the_next_run(self):
        self.diverge()
        self.sync(Lanes(cleanup=False))
        self.assertTrue(self.worktree.exists())
        lanes = Lanes()
        self.sync(lanes)
        self.assertEqual(lanes.ran, ["cleanup_worktree"])
        self.assertFalse(self.worktree.exists())

    def test_failed_build_of_an_up_to_date_skip_asks_for_a_task_and_is_cleaned_up_next_time(self):
        with self.assertRaises(sync_skip.SyncError) as raised:
            self.sync(Lanes(build=False), build_anyway=True)
        self.assertIn("skip task", str(raised.exception))
        lanes = Lanes()
        self.sync(lanes, build_anyway=True)
        self.assertEqual(lanes.ran, ["cleanup_worktree", "build", "cleanup_worktree"])
        self.assertFalse(self.worktree.exists())


class ConflictTests(SyncTestCase):
    def test_lists_the_files_and_pushes_nothing(self):
        self.diverge(conflicting=True)
        skip = self.repos.origin_sha("skip")
        lanes = Lanes()
        message = self.stop(lanes, sync_skip.Conflicts)
        self.assertIn("shared.txt", message)
        self.assertEqual(lanes.ran, [])
        self.assertEqual(self.repos.origin_sha("skip"), skip)
        self.assertTrue(self.worktree.exists())

    def test_rerun_with_open_conflicts_stops_again(self):
        self.diverge(conflicting=True)
        self.stop(Lanes(), sync_skip.Conflicts)
        lanes = Lanes()
        self.assertIn("shared.txt", self.stop(lanes, sync_skip.Conflicts))
        self.assertEqual(lanes.ran, [])

    def test_committed_resolution_is_built_and_pushed(self):
        self.diverge(conflicting=True)
        self.stop(Lanes(), sync_skip.Conflicts)
        self.resolve()
        lanes = Lanes()
        self.sync(lanes)
        self.assertEqual(lanes.ran, ["build", "cleanup_worktree"])
        self.assertEqual(self.repos.origin_file("skip", "shared.txt"), "resolved")
        self.assertFalse(self.worktree.exists())

    def test_refuses_a_resolution_when_skip_moved(self):
        self.diverge(conflicting=True)
        self.stop(Lanes(), sync_skip.Conflicts)
        self.resolve()
        moved = self.repos.commit_on("skip", "later.txt", "later\n")
        self.assertIn("--abort", self.stop(Lanes()))
        self.assertEqual(self.repos.origin_sha("skip"), moved)


class BuildFailureTests(SyncTestCase):
    def test_pushes_nothing_and_keeps_the_worktree(self):
        self.diverge()
        skip = self.repos.origin_sha("skip")
        self.assertIn("build failed", self.stop(Lanes(build=False)))
        self.assertEqual(self.repos.origin_sha("skip"), skip)
        self.assertTrue(self.worktree.exists())

    def test_committed_fix_is_built_and_pushed(self):
        self.diverge()
        self.stop(Lanes(build=False))
        fixture.commit(self.worktree, "fix.txt", "fix\n")
        self.sync(Lanes())
        self.assertEqual(self.repos.origin_file("skip", "fix.txt"), "fix")

    def test_uncommitted_fix_is_refused(self):
        self.diverge()
        self.stop(Lanes(build=False))
        (self.worktree / "fix.txt").write_text("fix\n", encoding="utf-8")
        lanes = Lanes()
        self.assertIn("Uncommitted", self.stop(lanes))
        self.assertEqual(lanes.ran, [])

    def test_commits_without_a_merge_are_not_pushed(self):
        self.diverge(conflicting=True)
        self.stop(Lanes(), sync_skip.Conflicts)
        fixture.git(self.worktree, "merge", "--abort")
        fixture.commit(self.worktree, "unrelated.txt", "x\n")
        skip = self.repos.origin_sha("skip")
        self.assertIn("only a sync", self.stop(Lanes()))
        self.assertEqual(self.repos.origin_sha("skip"), skip)

    def test_build_that_changes_files_is_not_pushed(self):
        self.diverge()
        skip = self.repos.origin_sha("skip")
        lanes = Lanes(during_build=lambda tree: (tree / "shared.txt").write_text("rewritten\n", encoding="utf-8"))
        self.assertIn("shared.txt", self.stop(lanes))
        self.assertEqual(self.repos.origin_sha("skip"), skip)

    def test_skip_moving_during_the_build_is_not_overwritten(self):
        self.diverge()
        moved = []
        lanes = Lanes(during_build=lambda _: moved.append(self.repos.commit_on("skip", "later.txt", "later\n")))
        self.assertIn("Push rejected", self.stop(lanes))
        self.assertEqual(self.repos.origin_sha("skip"), moved[0])


class AbortAndSetupTests(SyncTestCase):
    def abort(self, lanes):
        with contextlib.redirect_stdout(io.StringIO()):
            sync_skip.abort(self.repos.repo, self.worktree, lanes)

    def test_abort_removes_a_conflicted_sync(self):
        self.diverge(conflicting=True)
        self.stop(Lanes(), sync_skip.Conflicts)
        self.abort(Lanes())
        self.assertFalse(self.worktree.exists())
        self.stop(Lanes(), sync_skip.Conflicts)  # and the next sync starts over

    def test_abort_removes_the_worktree_even_when_cleanup_fails(self):
        self.diverge()
        self.stop(Lanes(build=False))
        self.abort(Lanes(cleanup=False))
        self.assertFalse(self.worktree.exists())

    def test_abort_without_a_sync_does_nothing(self):
        lanes = Lanes()
        self.abort(lanes)
        self.assertEqual(lanes.ran, [])

    def test_second_sync_at_the_same_time_is_refused(self):
        with sync_skip.single_run(self.worktree):
            self.assertIn("Another sync", self.stop(Lanes()))

    def test_missing_skip_branch_stops_with_the_reason(self):
        repos = fixture.RepoFixture(skip=False)
        self.addCleanup(repos.cleanup)
        with self.assertRaises(sync_skip.SyncError) as raised:
            sync_skip.sync(repos.repo, self.worktree, Lanes())
        self.assertIn("skip", str(raised.exception))


if __name__ == "__main__":
    unittest.main()
