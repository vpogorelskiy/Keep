"""Tests of scripts/backlog_to_main.py on temporary repositories.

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
copier = load("backlog_to_main", TESTS.parent / "backlog_to_main.py")
sync_skip = load("sync_skip", TESTS.parent / "sync_skip.py")
git, commit = fixture.git, fixture.commit

# A space and backticks, as in real task file names.
TASK = "backlog/tasks/keep-1 - A `skip` task.md"
BODY = "status: {status}\n\ntitle\n\nlabels\n\nmilestone\n\nordinal: {ordinal}\n"


def task_text(status="To Do", ordinal=1000):
    return BODY.format(status=status, ordinal=ordinal)


class CopyTestCase(unittest.TestCase):
    def setUp(self):
        self.repos = fixture.RepoFixture(skip=False)
        self.addCleanup(self.repos.cleanup)
        self.repo = self.repos.repo  # the planning checkout
        commit(self.repo, TASK, task_text())
        git(self.repo, "push", "-q", "origin", "main", "main:skip")

    def merge_pr(self, changes):
        """A task branch off `skip` with `changes` (path -> text, None deletes), merged as a PR would be."""
        other = self.repos.clone("task")
        git(other, "switch", "-qc", "KEEP-1-Topic", "origin/skip")
        for path, text in changes.items():
            file = other / path
            if text is None:
                file.unlink()
            else:
                file.parent.mkdir(parents=True, exist_ok=True)
                file.write_text(text, encoding="utf-8")
        git(other, "add", "-A")
        git(other, "commit", "-qm", "task work")
        git(other, "switch", "-q", "--detach", "origin/skip")
        git(other, "merge", "-q", "--no-ff", "-m", "Merge pull request", "KEEP-1-Topic")
        git(other, "push", "-q", "origin", "HEAD:skip")
        return git(other, "rev-parse", "HEAD")

    def copy(self, merge):
        return copier.copy(self.repo, merge, "KEEP-1")

    def stop(self, merge):
        with self.assertRaises(copier.CopyError) as raised:
            self.copy(merge)
        return str(raised.exception)


class CopyTests(CopyTestCase):
    def test_done_status_reaches_main_and_the_next_sync_is_clean(self):
        merge = self.merge_pr({TASK: task_text("Done"), "app.txt": "code\n"})
        self.assertEqual(self.copy(merge), [TASK])
        self.assertEqual(self.repos.origin_file("main", TASK), task_text("Done").strip())
        self.assertEqual(git(self.repos.origin, "log", "-1", "--format=%s", "main"), "KEEP-1: done (merged into skip)")
        self.assertNotIn("app.txt", git(self.repos.origin, "ls-tree", "--name-only", "main"))

        worktree = self.repos.root / "cache" / "skip-sync"
        with contextlib.redirect_stdout(io.StringIO()):
            sync_skip.sync(self.repo, worktree, lambda _tree, _lane: True)
        self.assertEqual(self.repos.origin_file("skip", TASK), task_text("Done").strip())

    def test_new_and_removed_backlog_files_are_copied(self):
        commit(self.repo, "backlog/drafts/draft-1.md", "idea\n")
        git(self.repo, "push", "-q", "origin", "main", "main:skip")
        merge = self.merge_pr({"backlog/drafts/draft-1.md": None, "backlog/tasks/keep-2 - Follow up.md": "new\n"})
        self.copy(merge)
        files = git(self.repos.origin, "ls-tree", "-r", "--name-only", "main", "backlog")
        self.assertIn("keep-2 - Follow up.md", files)
        self.assertNotIn("draft-1.md", files)

    def test_keeps_what_main_changed_elsewhere_in_the_file(self):
        merge = self.merge_pr({TASK: task_text("Done")})
        commit(self.repo, TASK, task_text("To Do", ordinal=2000))
        git(self.repo, "push", "-q", "origin", "main")
        self.copy(merge)
        self.assertEqual(self.repos.origin_file("main", TASK), task_text("Done", ordinal=2000).strip())

    def test_conflict_writes_nothing(self):
        merge = self.merge_pr({TASK: task_text("Done"), "backlog/tasks/keep-2.md": "new\n"})
        head = commit(self.repo, TASK, task_text("In Review"))
        self.assertIn(TASK, self.stop(merge))
        self.assertEqual(git(self.repo, "rev-parse", "HEAD"), head)
        self.assertEqual(git(self.repo, "status", "--porcelain"), "")

    def test_running_it_twice_copies_nothing_the_second_time(self):
        merge = self.merge_pr({TASK: task_text("Done")})
        self.copy(merge)
        self.assertEqual(self.copy(merge), [])

    def test_runs_from_a_task_worktree(self):
        merge = self.merge_pr({TASK: task_text("Done")})
        worktree = self.repos.root / "workspace"
        git(self.repo, "worktree", "add", "-q", "--detach", str(worktree))
        self.assertEqual(copier.copy(worktree, merge, "KEEP-1"), [TASK])
        self.assertEqual(git(self.repo, "status", "--porcelain"), "")


class PlanningCheckoutTests(CopyTestCase):
    def setUp(self):
        super().setUp()
        self.merge = self.merge_pr({TASK: task_text("Done")})

    def test_refuses_another_branch(self):
        git(self.repo, "switch", "-qc", "side")
        self.assertIn("not main", self.stop(self.merge))

    def test_refuses_uncommitted_changes(self):
        (self.repo / "shared.txt").write_text("edited\n", encoding="utf-8")
        self.assertIn("uncommitted", self.stop(self.merge))

    def test_refuses_to_push_unpushed_code_along(self):
        commit(self.repo, "code.txt", "local\n")
        self.assertIn("code.txt", self.stop(self.merge))

    def test_pushes_unpushed_planning_commits_along(self):
        commit(self.repo, "backlog/tasks/keep-3.md", "planned\n")
        self.copy(self.merge)
        self.assertEqual(self.repos.origin_file("main", "backlog/tasks/keep-3.md"), "planned")


if __name__ == "__main__":
    unittest.main()
