# 0072. Code comments: documentation at the API boundary, `//` for the why (2026-12-17)

Status: Accepted (KEEP-189). The convention itself lives in
`.claude/rules/ios/swift-style.md` → "Comments and documentation", the rule every Swift edit loads.

**Decision:**
- `///` docs live at the API boundary: every public type, protocol and function in the `*Api`
  packages, the Core packages (`CoreDomain`, `CoreUI`, `CoreUtilities`, `Analytics`, `Icons`,
  `Assets`) and `StorageApi` carries a summary sentence (a sentence fragment ending with a period,
  in the Swift API Design Guidelines voice), plus contract paragraphs, examples or links only where
  they add. Feature-internal declarations get a doc only when the name doesn't carry the meaning.
- Self-evident declarations are exempt, covered by the documented type or group above them: enum
  cases, constants in a documented namespace (`Icons.*`, `Strings.*`, `UITestIdentifiers.*`,
  tokens), stored properties whose name and type carry the meaning, protocol conformance
  implementations and overrides (documented on the protocol requirement), the `Deps` typealias.
- The leanness rules, set by review of the first two packages: no docs on `Deps` properties,
  constructors (unless one is special-cased for a specific consumer), enum cases and properties whose
  names speak for themselves (unless they handle an edge case), or constants (the name carries the
  meaning, and a vague name is renamed, not commented); no comments on why something is a protocol or
  what a test double is for; a `catch` is commented only for an edge case its log message doesn't say;
  a body comment describes a caveat or non-obvious logic only.
- `//` comments explain only what code cannot say — why, invariants, traps, units — one to three
  lines above the code they explain. Never: name-restating docs, step narration, commented-out code,
  conversational filler, TODO/FIXME without a task reference.
- `// MARK: - Name` keeps its dash.
- A `///` doc follows the GRDB.swift shape: a one-sentence summary on the first line, an empty `///`
  line, details in plain sentences, `- Parameter` / `- Returns` / `- Throws` where they add,
  ``` ``Symbol`` ``` links. The contract sits on the member it describes, not on the type above it.
  The rule section carries a template and a below-the-bar example.
- Code does not carry the history of how it was built: a `KEEP-<n>` in a comment or MARK is removed
  and its reason written in words. ADR and `docs/contracts/` references stay (each must resolve);
  open work is `TODO(KEEP-<n>): …`, and a TODO or FIXME without a task id is not allowed.
- The mechanical parts are checked by `ios/scripts/check_swift_style.py`, on changed lines (undashed
  MARK, commented-out code, task ids outside `TODO(KEEP-<n>)`, bare TODO/FIXME; in non-test sources
  also the `///` summary shape, trivial-doc starters, step narration, group labels and "shouldn't
  happen" comments): the script's patterns are the enforcement floor, the rule section is the bar for
  everything it can't see.

**Why:** The repository goes public (KEEP-158, KEEP-160). A visitor meets the comments first, and
today they are bimodal: GRDB-grade contract docs in some files, name-restating docs and step
narration in others, with nothing stating the bar. The reference projects (Factory, GRDB.swift)
document their public API and keep implementation bodies quiet; the Swift API Design Guidelines and
Google's Swift style guide say the same, including the exception for declarations the source already
documents. Heuristic lint catches the recurring failure shapes without a human re-reading every
comment; the judgement calls (is this doc a contract or a restatement?) stay with the author and
review.

**Rejected alternatives:**
- *Document everything:* thousands of `///` lines restating names (`Icons.*`, identifier constants,
  entity fields) — the exact noise this convention removes, and a maintenance burden that goes stale.
- *Non-obvious declarations only, everywhere:* leaves the public API of the Api and Core packages
  undocumented when a name happens to look self-evident; the boundary is where a reader outside the
  module needs the contract.
- *Convention only, no lint:* the bar drifts again within a few working sessions, as it did before;
  the checks cost little and fire on the lines being changed.
- *A standalone style document:* nobody loads it when editing Swift; the rule file applies to every
  Swift file, and this ADR records why the rule reads as it does.

**First pilot, and why the checks are strict:** the first sweep of Transactions and AutomergeStore
mostly deleted one-line comments and rephrased others, because the rule asked for "information-dense"
text and the narration check exempted any comment with a colon, a parenthesis or a word like "when".
The rule now names the plain-sentence format with a template, and the narration check accepts only a
stated reason.

**Second pass, and what it taught:** the first redo still documented every `Deps` property, every
init, every enum case and the reason for each error path. On review these were noise for the same
reason as the name-restating docs: the declaration already says it. The rule now lists them as
undocumented by default, so the next package starts lean instead of being trimmed afterwards. The lint
cannot see most of this (whether a name speaks for itself is a judgement), so it stays a review item.

**Consequence:**
- Public-boundary docs are audited package by package when a package's API changes; the 2026-12-17
  sweep (KEEP-189) recorded its coverage and exemptions in the task notes.
- A new `///` on a self-evident constant is removed in review, not defended as completeness.
