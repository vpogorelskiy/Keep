"""A bare `origin` and a clone of it with `main` and `skip`, for the tests of the branch scripts."""

import subprocess
import tempfile
from pathlib import Path


def git(cwd, *args):
    return subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, check=True).stdout.strip()


def configure(repo):
    for key, value in (("user.name", "Test"), ("user.email", "test@example.invalid"), ("commit.gpgsign", "false")):
        git(repo, "config", key, value)


def commit(repo, path, text, message=None):
    file = Path(repo) / path
    file.parent.mkdir(parents=True, exist_ok=True)
    file.write_text(text, encoding="utf-8")
    git(repo, "add", "-A")
    git(repo, "commit", "-qm", message or f"change {path}")
    return git(repo, "rev-parse", "HEAD")


class RepoFixture:
    def __init__(self, skip=True):
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name).resolve()
        self.origin = self.root / "origin.git"
        git(self.root, "init", "-q", "--bare", "-b", "main", str(self.origin))
        self.repo = self.clone("repo")
        git(self.repo, "switch", "-qc", "main")
        commit(self.repo, "shared.txt", "one\n")
        git(self.repo, "push", "-q", "origin", "main")
        if skip:
            git(self.repo, "push", "-q", "origin", "main:skip")

    def clone(self, name):
        path = self.root / name
        git(self.root, "clone", "-q", str(self.origin), str(path))
        configure(path)
        return path

    def commit_on(self, branch, path, text):
        """Commit on `branch` of origin through a second clone, leaving `repo` as it is."""
        other = self.root / "other"
        if not other.exists():
            self.clone("other")
        git(other, "fetch", "-q", "origin")
        git(other, "switch", "-q", "--detach", f"origin/{branch}")
        sha = commit(other, path, text)
        git(other, "push", "-q", "origin", f"HEAD:{branch}")
        return sha

    def origin_sha(self, branch):
        return git(self.origin, "rev-parse", f"refs/heads/{branch}")

    def origin_file(self, branch, path):
        return git(self.origin, "show", f"{branch}:{path}")

    def cleanup(self):
        self._tmp.cleanup()
