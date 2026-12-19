---
name: ios-beta
description: Upload the current branch to TestFlight (Beta configuration) without running the UI tests, with "What to Test" release notes written from the branch's changes. Run only when the user asks.
argument-hint: "[extra note for testers]"
disable-model-invocation: true
---

# /ios-beta

Builds the branch you're on and uploads it to TestFlight with release notes, **skipping the UI tests**
and **without waiting for processing** (`fastlane beta skip_ui_tests:true skip_distribution:true`). Run every
command from this worktree's root (`git rev-parse --show-toplevel`). The lane reserves the build number
machine-wide (ADR 0043) and leaves the working tree unchanged. `$ARGUMENTS` is an optional extra line to add to
the notes.

## 1. Checks (nothing changes yet)

```bash
git status --porcelain       # must be empty: the build must match a commit
git rev-parse --abbrev-ref HEAD
git fetch origin main --quiet && git log --oneline origin/main..HEAD   # what this branch adds
```

Stop and say so if the tree is dirty or the branch adds no commits. Unpushed commits are fine, but name
the commit the build is made from in the final report.

## 2. Write the release notes

"What to Test" is read by testers, not developers. Base it on the branch's task and diff, not on commit
subjects alone:

- Task: the branch name starts with the task ID (`KEEP-<n>-…`): `backlog task view KEEP-<n> --plain`
  (description, acceptance criteria, final summary).
- Changes: `git diff origin/main...HEAD --stat`, then the diff of the files that matter.

Write plain English, 3–6 short lines, in this shape (TestFlight shows plain text, no Markdown):

```
<One line: what this build is for.>
Try: <what to do, what should now work or look different>
Try: <second thing, if there is one>
Check: <what could regress: the neighbouring flows to look at>
Known: <anything unfinished or knowingly different, if any>
```

Rules: describe what a user sees, not code, files or task IDs. Leave out internal-only changes (docs, tests,
refactors) unless they can change behaviour: then say what to look at. Add `$ARGUMENTS` as an extra line when
given. Keep the whole text under 4000 characters (TestFlight's limit).

Save it to `ios/fastlane/beta-notes.txt` (the lane reads `changelog_file` relative to `ios/fastlane`; never
commit it) and **show the notes to the user before uploading**. Upload only
after they confirm or edit them. This step is a deliberate check: a TestFlight upload can't be taken back.

## 3. Upload

From `ios/`, in the background with the maximum timeout (the build takes several minutes, and
`beta`/`release` are never run without the user asking, which this command is):

```bash
cd ios && bundle exec fastlane beta skip_ui_tests:true skip_distribution:true changelog_file:beta-notes.txt
```

`skip_distribution:true` returns once "What to Test" is set instead of waiting 5–20 min for processing; the
build reaches the internal group through the group's automatic distribution either way (the lane never assigns
a group). Leave it out only when the user wants the lane to wait until processing has finished.

If the lane fails, report the step and the error from `fastlane/test_output/` or the console. Don't retry,
don't change signing settings, don't re-run with different options on your own. A failure after
"Reserved build <n>" leaves a gap in the build numbers, which is fine.

## 4. After the upload

- `git status` shows no project change: the build number isn't written to the Xcode project.
- Delete `ios/fastlane/beta-notes.txt` once the upload succeeded, and check `git status` doesn't list it.
- Report: branch, commit, the build number (the lane's "Reserved build <n>" / "Uploaded … build <n>" line),
  and the notes that were sent. TestFlight processing takes a few minutes more before testers can install it.
