# 0071. The project is source-available under PolyForm Noncommercial 1.0.0 (2026-12-17)

Status: Accepted (KEEP-160). The same `LICENSE.md` text was already published in the public
repository (github.com/vpogorelskiy/Keep); this ADR records the choice and the rejected
alternatives in this repo.

**Decision:**
- The repo root carries `LICENSE.md`: the PolyForm Noncommercial License 1.0.0
  (https://polyformproject.org/licenses/noncommercial/1.0.0). Anyone may read, study, change
  and share the code for noncommercial purposes; publishing a free clone is allowed.
  Commercial use — selling the app, putting it behind a paywall or ads, using it in paid
  work — needs a separate written license from the copyright holder.
- Wording: **source-available**, not open source. Noncommercial terms are not OSI open
  source, and the README says so.
- The license does not cover, and the README/license section reserves:
  - the name "Keep: Family Budget", the logo and the app icon (a published version must use
    its own name and icon);
  - the privacy policy texts in `docs/legal/` (all rights reserved; they become publicly
    published website texts in KEEP-161, not project-licensed content);
  - third-party libraries and assets, which keep their own licenses (in-app About >
    Open-source libraries; Phosphor MIT in `design/icons/phosphor/`);
  - the Icons8 catalogue icons, which are not in this repo (KEEP-160, task notes AC #3/#5):
    they are merged in at build time from `~/.config/keep/icons/` under each user's own
    licence, with the Icons8 credit on the app's About screen.
- `docs/contracts/` (the synced-document and analytics-events contracts) is published under
  CC BY 4.0 (`docs/contracts/LICENSE`), so anyone may build tools that read and write the
  data file.

**Why:** The requirement (KEEP-160, 2026-12-07): nobody may use the project commercially —
repackage it, add a paywall, sell it — while the code stays available for study. PolyForm
Noncommercial matches exactly: study/change/share noncommercially, commercial use by
separate written license. The data-format docs get a permissive license on purpose: the
promise "your data outlives the app" must hold even for readers who never touch this code.

**Compatibility checked (KEEP-160):**
- *App Store:* the licensor is not bound by their own license, so the license puts no limit on
  Keep's own App Store builds (free app, optional tip). A fork's App Store distribution is
  a commercial-use question for the fork's author, covered by the separate-license clause.
- *Bundled libraries:* the app ships Automerge, Factory (MIT), the Firebase and Google packages
  (Apache-2.0), GoogleUtilities (Apache-2.0 + MIT), nanopb (zlib) and Promises (Apache-2.0).
  All are permissive: they may sit inside a noncommercial-licensed project, and their only duty
  is the notice, which About › Open-source libraries carries. None of their code is
  relicensed by this project's license.
- The copyright holder is named by a `Required Notice:` line at the top of `LICENSE.md`
  (PolyForm's notice mechanism, so copies keep it) and by a notice line at the end of each
  `docs/contracts/` file for CC BY attribution. No per-file source headers: the notice
  travels with the repository, and PolyForm does not ask for more.

**Rejected alternatives:**
- *MIT / Apache-2.0:* both allow selling and paid republication, against the requirement.
- *GPL-3.0:* copyleft would allow commercial use (including paid distribution) and does not
  stop a paywalled fork; also a poor fit with App Store distribution terms for this codebase.
- *CC BY-NC:* Creative Commons advises against its licenses for software (no patent grant,
  no source-code specifics); a software license should be a software license.
- *Per-file copyright headers on all Swift files:* ~1300 files changed for little gain; the
  license and notice at the repository level are what PolyForm and `git blame` already
  establish. An SPDX one-liner remains an option later.
- *PolyForm Strict 1.0.0:* no changes and no distribution at all — stricter than the
  requirement and against "available for study".

**Consequence:**
- Contributions are not accepted yet (issues only, KEEP-160 decision D3). If PRs open later,
  a CLA/inbound terms decision is needed so contributed code can be used commercially under
  a separate license and relicensed; recorded in the README Contributing section then.
- Phosphor (ADR 0051), adopted by KEEP-126, keeps its MIT notice; its About entry is part
  of that task, not this one.
