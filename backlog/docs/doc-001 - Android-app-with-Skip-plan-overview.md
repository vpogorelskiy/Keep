---
id: doc-001
title: Android app with Skip - plan overview
type: specification
created_date: '2026-12-19T16:42:00Z'
updated_date: '2026-12-22T21:37:00Z'
tags:
  - android
  - skip
---
# Android app with Skip: plan overview

How the Android app gets built on the existing Swift code with [Skip Fuse](https://skip.dev/docs/modes/), in which
order, and where the plan can stop. This doc holds the order and the reasons for it. Scope and acceptance criteria
live in the tasks (milestone m-8), and so does their status, which is left out here on purpose. The research
behind the plan (blockers, what ports as is, UI gaps, costs, comparison with Flutter) is in KEEP-113.

If this doc and a task disagree, the task is right; fix the doc.

## Approach

- **Share the Swift code.** Skip Fuse compiles Swift natively for Android, and SkipFuseUI renders the SwiftUI
  views as Jetpack Compose with Material 3. The main gain is one implementation of the sync document
  (`docs/contracts/sync-document.md`) on both platforms.
- **Prove it before paying for it.** A spike answers the risky questions, then KEEP-113 decides go or no-go against
  Flutter (KEEP-046). The large refactors start only after a go.
- **Keep iOS unaffected.** Work done for Android stays on the `skip` branch until the Android shell runs, including
  the refactors of the shared code (since KEEP-194). Only work the iOS app needs on its own goes to `main`.
- **The result is a Material app,** not a copy of the iOS design, so it gets its own Penpot pass (KEEP-143).

## Phases

| Phase | Goal | Tasks | Base branch |
|---|---|---|---|
| 0. Groundwork | Changes worth having with or without Skip | KEEP-125, 127 | `main` |
| | | KEEP-126 | `skip` |
| 1. Spike | Answer the risky questions | KEEP-124, 128 | `main` |
| | | KEEP-129, 130, 131, 132 | `skip` |
| **Gate** | **Go or no-go, written up as an ADR** | **KEEP-113** (milestone m-6) | – |
| 2. Refactors | Shared code without Combine, UIKit or other Apple-only APIs | KEEP-133 to 138 | `skip` |
| 3a. Shell | An Android app that starts and opens a local space | KEEP-139, 140 | `skip` |
| **Gate** | **`skip` merged into `main` and retired** | **KEEP-141** | `skip` → `main` |
| 3b. App | Files, design, screens, platform features, release | KEEP-142 to 154 | `main` |

Phase 2 and phase 3a overlap: the shell needs KEEP-133 and KEEP-137, but not the view-model batches
(KEEP-134 to 136) or KEEP-138. Those are needed by the screens in phase 3b.

## Dependencies

Arrows point from a task to the ones it unblocks. Dependencies outside the plan that were already done when it was
written (KEEP-114, 115, 118, 119, 120) are left out.

```mermaid
flowchart TD
  subgraph P0["Phase 0: groundwork"]
    K125["125 Swift tools 6.0, Factory 3"]
    K126["126 Phosphor across iOS"]
    K127["127 Storage-provider seam"]
  end
  subgraph P1["Phase 1: spike"]
    K124["124 skip branch rules"]
    K128["128 AsyncSequence + @Observable pilot"]
    K129["129 Skip shell"]
    K130["130 Automerge on Android"]
    K131["131 GRDB on Android"]
    K132["132 Transactions list in SkipFuseUI"]
  end
  K113{"113 Go / no-go"}
  subgraph P2["Phase 2: refactors on main"]
    K133["133 Streams off Combine"]
    K134["134 View models, batch 1"]
    K135["135 View models, batch 2"]
    K136["136 View models, batch 3"]
    K137["137 Apple-only API seams"]
    K138["138 UIKit representables"]
  end
  subgraph P3A["Phase 3a: shell on skip"]
    K139["139 Foundation packages + CI"]
    K140["140 Android shell"]
  end
  K141{"141 Merge skip into main"}
  subgraph P3B["Phase 3b: app on main"]
    K142["142 Space file through SAF"]
    K143["143 Penpot Android design"]
    K144["144 Transactions, Add"]
    K145["145 Home, Budgets, Overview"]
    K146["146 Settings and the rest"]
    K147["147 Voice"]
    K148["148 Analytics"]
    K149["149 App lock"]
    K150["150 Reminders"]
    K151["151 End-to-end tests"]
    K152["152 Play release pipeline"]
    K153["153 Tips, review prompt"]
    K154["154 Google Drive"]
  end
  K124 --> K129
  K125 --> K129
  K127 --> K130
  K129 --> K130
  K129 --> K131
  K129 --> K132
  K128 --> K132
  K130 --> K113
  K131 --> K113
  K132 --> K113
  K113 --> K133
  K128 --> K133
  K133 --> K134
  K133 --> K135
  K133 --> K136
  K113 --> K137
  K113 --> K138
  K113 --> K139
  K130 --> K139
  K131 --> K139
  K133 --> K139
  K137 --> K139
  K139 --> K140
  K126 --> K140
  K140 --> K141
  K127 --> K142
  K130 --> K142
  K141 --> K142
  K113 --> K143
  K132 --> K143
  K141 --> K144
  K134 --> K144
  K143 --> K144
  K141 --> K145
  K135 --> K145
  K143 --> K145
  K141 --> K146
  K136 --> K146
  K138 --> K146
  K142 --> K146
  K143 --> K146
  K144 --> K147
  K141 --> K148
  K141 --> K149
  K136 --> K149
  K141 --> K150
  K137 --> K150
  K146 --> K150
  K144 --> K151
  K141 --> K152
  K146 --> K153
  K152 --> K153
  K127 --> K154
  K142 --> K154
```

## Critical path

The longest chain, counted in tasks (nothing is estimated yet, so it isn't a duration):

124 or 125 → 129 → 130, 131 or 132 → **113** → 133 or 137 → 139 → 140 → **141** → 142 → 146 → 150 or 153

What this means for planning:

- **Start with KEEP-124 and KEEP-125.** They unblock the Skip shell, and the rest of the spike follows from it.
- **KEEP-127 and KEEP-128 come next.** KEEP-130 (Automerge) waits for the first, KEEP-132 (the UI test) for the second.
- **KEEP-126 (Phosphor) has slack.** Nothing needs it before the shell (KEEP-140).
- **KEEP-143 (design) can start right after a go,** alongside the refactors, so the boards are ready for the screens.
- **KEEP-134 to 136 and KEEP-138 can run while the shell is built.** All the screen tasks wait for KEEP-141.

## What the spike must answer

| Question | Task | If the answer is no |
|---|---|---|
| Does the Automerge Rust core build and run on Android? | KEEP-130 | automerge-java through a Kotlin bridge: the document code is rewritten, and the main reason for Skip is gone |
| Does GRDB run with a bundled SQLite that has FTS5 and the trigram tokenizer? | KEEP-131 | A SkipSQL rewrite of SQLiteStore |
| How much of the SwiftUI layer survives SkipFuseUI? | KEEP-132 | More `#if os(Android)` code and Compose views, up to a separate Android UI |
| What does leaving Combine cost? | KEEP-128 | OpenCombine as a stopgap |
| Are app size and build times acceptable? | KEEP-129, 132 | Weighed in KEEP-113; Fuse alone adds about 60 MB |

**On a go,** KEEP-046 (Flutter) is archived and the remaining tasks are re-estimated from the spike's numbers.
**On a no-go,** the Skip-only tasks are archived, KEEP-125 and KEEP-127 stay because they are framework-neutral, and
the `skip` branch is deleted.

## Branches

The rules are in the root `AGENTS.md` (The `skip` branch); the reasons in ADR `ios/doc/decisions/0075`.

- Work done for Android goes to `skip`: Skip-specific changes and the refactors of the shared code (KEEP-126,
  133 to 138). Their tasks carry the label `skip-branch`.
- Only work the iOS app needs on its own goes to `main`; it reaches `skip` through a sync (`scripts/sync_skip.py`).
- KEEP-126, 133 and 137 were first merged into `main` and reverted there (KEEP-194); KEEP-195 brings them into
  `skip`.
- `skip` ends with KEEP-141. After that, Android tasks branch off `main` like any other.

## Related

- KEEP-113: research, sources and the go/no-go decision
- KEEP-046: the Flutter alternative
- DRAFT-028: extracting the sync document code (shares the split in KEEP-127)
- DRAFT-029: Android counterparts for Siri intents and Apple Pay automation, not part of this plan yet
- `docs/contracts/`: the formats both apps must match
- ADR `ios/doc/decisions/0013` (single-file sync) and `0039` (SQLite local store)
