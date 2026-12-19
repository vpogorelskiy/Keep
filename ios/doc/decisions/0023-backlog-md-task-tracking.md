# 0023. Tasks, plans and the backlog live in Backlog.md (2026-11-06)

Status: Accepted

**Decision:**
- All work is tracked with [Backlog.md](https://github.com/MrLesk/Backlog.md) (1.55, `brew install backlog-md`)
  in `backlog/` at the repo root, one backlog for every platform (`project: ios | android | web | shared`).
  Task IDs are `KEEP-<n>`. Statuses: To Do, In Progress, In Review (PR open), Done (PR merged).
- A task holds its spec (description), acceptance criteria, Definition of Done (project defaults mirror the
  platform DoD), implementation plan, notes and final summary. Plan files (`ios/doc/plans/`, `.claude/plans/`,
  `.claude/PRPs/`) and `ios/doc/Release todos.md` are gone; their content was migrated (Calm Native → milestone
  "Calm Native redesign" with one task per PR and specs (private history); todo sections → milestones;
  ideas → drafts).
- One task = one Orca workspace = one branch `KEEP-<n>-<Short-Topic>` = one PR. The repo root checkout stays
  on `main` as the planning desk. `backlog-start` creates the workspace and its agent; the agent follows the
  `backlog-task` skill; the user finishes with `/merge-pr` (task Done in the PR's last commit, merge, cleanup).
- Agents use the Backlog.md MCP server (`.mcp.json`); the CLI is the fallback (Codex without the server,
  scripts, hooks). Agents may commit `backlog/` changes without being asked.
- `onStatusChange` mirrors a task's status onto its Orca workspace (`scripts/backlog_orca_status.py`).
  `scripts/check_backlog_task.py` checks a branch's task; a Claude Code hook runs it before `gh pr create`.
- ADRs stay in `ios/doc/decisions/`; Backlog.md's own decisions folder isn't used.

**Why:** The checklist and the plan files had no status, owner or acceptance criteria, went stale after merges
(ticks were forgotten, "Status" sections drifted), and one shared checklist file conflicts between parallel
worktrees. Backlog.md keeps one Markdown file per task in git, so the task travels with its PR, works offline
for every agent, and has a fixed lifecycle agents can follow and a script can check.

**Rejected alternatives:**
- *GitHub Issues / Projects:* outside the repo, needs network and auth for every agent, and the state doesn't
  travel with the branch.
- *Linear (or Jira):* same, plus another account; Orca integrates with it, but nothing else in the setup does.
- *Keep the Markdown checklist and plan files:* no status or lifecycle, nothing to check before a PR.
- *ECC PRP/`/plan` artifacts as the plan of record:* Claude-only, not tied to a backlog item, and they piled up
  in `.claude/PRPs/` after the work merged.
- *Backlog.md's CLI instructions in AGENTS.md instead of MCP:* its generated block is long (AGENTS.md stays under
  ~150 lines); MCP gives structured edits and serves the workflow guides as resources.
- *A GitHub Action that sets Done after a merge:* needs CI and a bot commit on `main`; `/merge-pr` sets Done
  inside the PR instead.

**Consequence:** Start work from a task (`backlog-start`), keep the plan in the task, and finish with
`/merge-pr`. A task's status on `main` is the merged state; live progress is the Orca board. The Backlog.md web
UI (`backlog browser`) also shows tasks created on other local branches, but a status change on a branch
shows on `main` only after the merge. Old branches without a `KEEP-` prefix are found through the PR URL in the
task's references.
