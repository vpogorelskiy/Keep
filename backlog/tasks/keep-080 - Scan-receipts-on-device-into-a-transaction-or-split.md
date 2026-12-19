---
id: KEEP-080
title: Scan receipts on device into a transaction or split
status: To Do
assignee: []
created_date: '2026-11-11T20:31:00Z'
updated_date: '2026-12-16T20:34:00Z'
labels:
  - design
  - data
milestone: m-4
dependencies: []
references:
  - KEEP-006
priority: low
type: feature
project: ios
ordinal: 68000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Other apps on the market offer receipt scanning, and "on-device, nothing uploaded" fits Keep's privacy story. Keep already has split transactions (named "Receipts" in the app), which is a natural target for line items.

### Proposed behaviour

1. A **Scan receipt** action on the Add Transaction sheet opens the document camera (VisionKit) or picks a photo.
2. Text recognition runs **on device** (Vision). The app extracts the total, date, merchant (as the payee or comment) and currency when printed.
3. The form is prefilled; the user reviews and saves. When line items are recognized, offer **Split by items**, prefilling a split transaction (KEEP-006).
4. Images are **not** stored in v1. Storing photos in the synced Automerge file would bloat it. A later version could keep them locally only.

### Open questions

- Item-to-category matching: by keywords and history, or leave items uncategorized in v1?
- Mockups in Penpot.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Add Transaction offers Scan receipt with the camera or a photo
- [ ] #2 Recognition runs on device only; no image or text leaves the device
- [ ] #3 Total, date and merchant are prefilled for review; currency when printed
- [ ] #4 When line items are recognized, the user can prefill a split transaction from them
- [ ] #5 Unit tests cover parsing of sample receipt texts in at least two languages
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
### Feasibility without a backend (2026-11-11)

Everything can run on the device.
- **Capture:** VisionKit `VNDocumentCameraViewController` (iOS 13+) handles edge detection, perspective correction and multiple pages. `PhotosPicker` covers photos already taken.
- **Text recognition:** Vision `VNRecognizeTextRequest` (accurate mode) is fully on device and supports Latin, Cyrillic, CJK and other scripts; check the app's languages with `supportedRecognitionLanguages()`. It returns lines with bounding boxes, so line items can be rebuilt by pairing a name and a price on the same row. On iOS 26, `RecognizeDocumentsRequest` returns structured paragraphs and tables and detects dates and amounts, so line items need less custom code.
- **Parsing:** this is the hard part, not OCR. Use heuristics: total keywords per language (TOTAL / UKUPNO / ИТОГО / SUMME), the largest amount near the bottom, date patterns, the merchant from the first lines, and currency symbols. Optionally, where the Foundation Models framework is available (iOS 26 on Apple Intelligence devices), use guided generation (`@Generable` Receipt struct) on the OCR text, with the heuristics as the fallback on other devices (app minimum is iOS 17).
- **Fiscal QR codes:** many countries print a QR on every receipt (for example Serbia, Croatia, Russia, Portugal). Some QR payloads contain the date and total directly, which is more reliable than OCR. Others are a URL to the tax authority. Fetching that page would contact a government server (not ours), so it would have to be opt-in and disclosed. Check each country's format before relying on it.
- **Expected quality:** the total, date and merchant work well on clear receipts. Line items are harder (abbreviations, multi-line names, faded thermal paper, long receipts), so they must stay editable. Start with the total, date and merchant, then add items.
- **Cost:** no servers, no per-scan fees, no extra privacy disclosures in the App Store label.
<!-- SECTION:NOTES:END -->
