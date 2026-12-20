"""Tests of scripts/task_base_branch.py and the base-branch check of scripts/check_backlog_task.py.

Run from the repo root: python3 -I -m unittest discover -s scripts/tests -t scripts/tests
"""

import contextlib
import importlib.util
import io
import json
import sys
import unittest
from pathlib import Path
from unittest import mock

SCRIPTS = Path(__file__).resolve().parent.parent


def load(name):
    spec = importlib.util.spec_from_file_location(name, SCRIPTS / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


hook = load("check_backlog_task")
bases = load("task_base_branch")

PLAIN = {"id": "KEEP-7", "title": "t", "status": "In Progress", "labels": ["tech"], "implementationPlan": "p"}
SKIP = {**PLAIN, "labels": ["android", "skip-branch"]}
CREATE = "gh pr create --draft"


class BaseForTaskTests(unittest.TestCase):
    def test_labelled_task_starts_from_skip(self):
        self.assertEqual(bases.base_for_task(SKIP), "skip")

    def test_unlabelled_task_starts_from_main(self):
        self.assertEqual(bases.base_for_task(PLAIN), "main")

    def test_the_skip_label_alone_is_not_enough(self):
        self.assertEqual(bases.base_for_task({"labels": ["skip"]}), "main")

    def test_task_without_labels_starts_from_main(self):
        self.assertEqual(bases.base_for_task({}), "main")


class BaseProblemTests(unittest.TestCase):
    def test_skip_task_with_skip_base_in_every_spelling(self):
        for flag in ("--base skip", "--base=skip", "-B skip", "-Bskip", '--base "skip"', "--base 'skip'"):
            with self.subTest(flag=flag):
                self.assertIsNone(hook.base_problem(SKIP, f"{CREATE} {flag} --title x"))

    def test_skip_task_without_base_is_refused(self):
        self.assertIn("--base skip", hook.base_problem(SKIP, CREATE))

    def test_skip_task_with_another_base_is_refused(self):
        self.assertIn("--base skip", hook.base_problem(SKIP, f"{CREATE} --base main"))
        self.assertIn("--base skip", hook.base_problem(SKIP, f"{CREATE} --base skip-old"))

    def test_plain_task_may_target_main_or_a_release_branch(self):
        for command in (CREATE, f"{CREATE} --base main", f"{CREATE} --base release/ios-1.1.0"):
            with self.subTest(command=command):
                self.assertIsNone(hook.base_problem(PLAIN, command))

    def test_plain_task_may_not_target_skip(self):
        self.assertIn("skip-branch", hook.base_problem(PLAIN, f"{CREATE} --base skip"))

    def test_a_body_that_mentions_another_base_does_not_count(self):
        body = '--body "$(cat <<\'EOF\'\nA skip task\'s PR takes `--base skip`, others --base main.\nEOF\n)"'
        self.assertIsNone(hook.base_problem(PLAIN, f"{CREATE} {body}"))
        self.assertIsNone(hook.base_problem(SKIP, f"{CREATE} --base skip {body}"))

    def test_flags_of_the_next_command_do_not_count(self):
        self.assertIsNone(hook.base_problem(SKIP, f"{CREATE} --base skip && grep -B 2 x log"))
        self.assertIsNotNone(hook.base_problem(SKIP, f"{CREATE} ; git log --base skip"))

    def test_line_continuations_are_one_command(self):
        self.assertIsNone(hook.base_problem(SKIP, f"{CREATE} \\\n  --base skip \\\n  --title x"))

    def test_the_words_in_a_quoted_message_are_not_a_pr(self):
        self.assertIsNone(hook.base_problem(SKIP, 'git commit -m "block gh pr create without a base"'))


class HookTests(unittest.TestCase):
    """The PreToolUse hook end to end, with the branch and the task stubbed."""

    def run_hook(self, command, task, branch="KEEP-7-Topic"):
        payload = io.StringIO(json.dumps({"tool_input": {"command": command}}))
        out, err = io.StringIO(), io.StringIO()
        with mock.patch.object(hook, "current_branch", return_value=branch), \
                mock.patch.object(hook, "load_task", return_value=task), \
                mock.patch.object(hook.shutil, "which", return_value="/usr/bin/backlog"), \
                mock.patch.object(sys, "stdin", payload), \
                contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = hook.run_hook()
        return code, err.getvalue()

    def test_blocks_a_skip_task_pr_into_main(self):
        code, message = self.run_hook(CREATE, SKIP)
        self.assertEqual(code, 2)
        self.assertIn("--base skip", message)

    def test_allows_a_skip_task_pr_into_skip(self):
        self.assertEqual(self.run_hook(f"{CREATE} --base skip", SKIP)[0], 0)

    def test_allows_a_plain_task_pr_into_main(self):
        self.assertEqual(self.run_hook(CREATE, PLAIN)[0], 0)

    def test_blocks_a_plain_task_pr_into_skip(self):
        self.assertEqual(self.run_hook(f"{CREATE} --base skip", PLAIN)[0], 2)

    def test_ignores_a_branch_without_a_task_id(self):
        self.assertEqual(self.run_hook(f"{CREATE} --base skip", PLAIN, branch="ci-check")[0], 0)


if __name__ == "__main__":
    unittest.main()
