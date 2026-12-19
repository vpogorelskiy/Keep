---
id: KEEP-086
title: 'Voice input: use favorites'
status: To Do
assignee: []
created_date: '2026-11-12T11:38:00Z'
labels:
  - voice
milestone: m-5
dependencies:
  - KEEP-065
priority: medium
type: feature
project: ios
ordinal: 72000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
When a voice entry names one of the user's favorites, start from that favorite: its type, account, category, amount and tags. Values spoken in the same sentence override it.

### Why

Found while checking Siri (KEEP-028): with a favorite "Кофе" (account, category and amount set), saying "Кофе" after "Keep расход" creates an empty draft. Favorites are exactly the repeated entries people want to say quickly.

### Scope

- In-app voice sheet and Siri both go through `VoiceTransactionInterpreting` (`FallbackVoiceInterpreter`); add favorites to `VoiceInterpretationContext` and match them there, so both get it.
- Match rule: the sentence is the favorite's name, optionally with an amount, account or date ("кофе", "кофе 350", "кофе вчера"). A favorite named like a category wins only then; otherwise category matching stays as it is.
- Reuse KEEP-065's word-form matching ("кофе" / "кофейку" style inflections) instead of exact names.
- Language model path: pass favorite names in the prompt, or resolve favorites before calling the model; decide in the plan.
- Analytics: entry method stays voice; consider a parameter saying a favorite was used.

### Links

KEEP-028 (Siri drafts, ADR 0036), KEEP-065 (word-form matching), ADR 0032 (voice parsing).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Saying only a favorite's name (in-app voice and Siri) prefills or saves the favorite's type, account, category, amount and tags
- [ ] #2 An amount, account or date spoken with the favorite's name overrides the favorite's value
- [ ] #3 A sentence that only contains a favorite's name as part of a longer description doesn't switch to the favorite; category matching behaves as before
- [ ] #4 Inflected favorite names match through KEEP-065's word-form matching
- [ ] #5 Unit tests cover the regex path and the language model path's favorite resolution
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
