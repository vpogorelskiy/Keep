---
id: KEEP-063
title: 'Let AI apps work with Keep data (MCP, App Intents, in-app chat): options'
status: To Do
assignee: []
created_date: '2026-11-09T13:16:00Z'
updated_date: '2026-12-17T05:57:00Z'
labels:
  - ai
  - voice
  - data
milestone: m-4
dependencies: []
references:
  - ios/ExpenseTracker/Siri/VoiceTransactionAppIntents.swift
  - >-
    ios/Packages/Features/VoiceInput/Sources/VoiceInput/VoiceTransactionDraftCreator.swift
  - >-
    ios/Packages/App/AppUI/Sources/AppUI/Presentation/IncomingFileCoordinator.swift
  - ios/Packages/Services/Storage/Sources/Storage/CSV/CSVParser.swift
  - >-
    https://support.anthropic.com/en/articles/11503834-building-custom-connectors-via-remote-mcp-servers
  - >-
    https://support.google.com/gemini/answer/17209137?hl=en&co=GENIE.Platform%3DDesktop
  - https://developers.openai.com/apps-sdk/concepts/mcp-server
  - https://developers.openai.com/apps-sdk/app-submission-guidelines
  - https://zuplo.com/learn/mcp/compatibility/clients/chatgpt-connectors
  - https://developer.apple.com/app-store/review/guidelines/
  - >-
    https://www.macrumors.com/2026/09/14/siri-can-be-swapped-out-for-chatgpt-claude/
  - >-
    https://chatforest.com/builders-log/ios-27-apple-intelligence-framework-decision-guide-wwdc-2026/
  - >-
    https://developers.googleblog.com/en/upcoming-security-changes-to-googles-oauth-20-authorization-endpoint-in-embedded-webviews/
  - https://www.mcpbundles.com/guides/webmcp-browser-support
  - >-
    https://winbuzzer.com/2026/02/19/anthropic-bans-claude-subscription-oauth-in-third-party-apps-xcxwbn/
  - https://github.com/OpenHands/software-agent-sdk/issues/1514
  - https://community.openai.com/t/bring-your-own-key-policy/446168/17
  - https://developer.apple.com/forums/thread/763884
documentation:
  - docs/product/prd-mvp-v1.md
  - docs/contracts/sync-document.md
  - ios/doc/decisions/0013-single-file-automerge-sync.md
priority: low
type: spike
project: ios
ordinal: 55000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Research summary (2026-11-09) on how ChatGPT, Claude, Gemini and similar AI apps could work with Keep. No option is chosen yet. Not for the first App Store release, except KEEP-028.

## Scenarios

1. Add transactions from free-form speech.
2. Extract transactions from CSV tables or PDF documents.
3. Give an AI the user's transactions as context for decisions.

## Key finding

No AI app on iOS can discover or call an MCP server inside another iOS app. ChatGPT, Claude and Gemini connect to remote MCP servers over public HTTPS. Claude and Gemini connectors are added on the web, then appear on mobile.

Keep has no backend, PRD §4.4 promises "no third-party servers", and a cloud server has no practical way to read a `.wg` file in the user's iCloud Drive.

## Options

### A. App Intents and Shortcuts (recommended first)
Add "Add from text", "Get spending summary" and "List accounts and categories" intents next to the existing Siri intents.
- Pros: on-device, no backend. Partly built (`LogExpenseVoiceIntent`, `VoiceTransactionDraftCreator`). Writes stay drafts. Likely the entry point if Apple opens Siri to third-party AI.
- Cons: not a direct connection from AI apps. Reaching them depends on Shortcuts chaining, which is untested. Poor fit for large documents. The current intents need KEEP-028 and have no date or currency.

### B. File and share-sheet handoff (recommended second)
"Copy prompt for AI" holds the CSV schema plus the user's account and category names. The AI returns a CSV that the user shares into Keep. "Share summary with AI" sends a period summary out.
- Pros: works with any AI app and with the subscriptions people already have. No backend. Sharing is an explicit user action. Import goes through the KEEP-059 Review screen.
- Cons: manual steps. Depends on KEEP-059. Keep registers only `.wg` today, and `IncomingFileCoordinator.handle` treats every incoming file as a `.wg` that replaces the user's data, so it must route by type first.

### C. Hosted remote MCP connector (later, optional)
Tools: `get_spending_summary`, `list_accounts_and_categories`, `propose_transactions`. The phone uploads an opt-in snapshot and collects queued drafts.
- Pros: the only true connector for ChatGPT, Claude and Gemini, including on mobile.
- Cons: breaks PRD §4.4, because the server must be able to read the data. Needs a backend, OAuth and user identity (Keep has no accounts), data deletion, privacy label updates and ongoing operations. Snapshots go stale. Silent push is too unreliable to answer live calls. Reach is limited: Gemini custom apps are US-only for personal accounts, and ChatGPT write access reportedly depends on plan.

### D. MCP server inside the iOS app (rejected)
- Pros: data stays on the device.
- Cons: no known AI app on iOS can connect to it, and iOS suspends background apps, so a listener wouldn't stay available.

### E. In-app web view of provider sites (rejected)
- Pros: uses the user's existing login and subscription, and is cheap to show.
- Cons: a hosting page can't add tools to the provider's chat, so data access would need script injection into the page. That is fragile, and App Store guideline 5.2.2 requires permission under the provider's terms. Google blocks its sign-in in `WKWebView`. WebMCP doesn't help: it serves agents on the open page, is experimental, and nothing shows chatgpt.com or claude.ai use it.

### F. Native chat with the user's API key (recommended third, with G)
Keep sends messages and tool definitions directly to the provider and runs the tools locally.
- Pros: real tool access with no Keep backend. Covers all three scenarios. Tools can wrap `GetTransactionsUseCase`, `CreateTransactionUseCase` and `ImportTransactionsUseCase`, and the same layer can serve A and C. Each answer only sends the data it needs.
- Cons: most people have a subscription rather than an API key, and subscriptions can't power it (Anthropic bans this explicitly; no sanctioned OpenAI route found). Reported 3.1.1 rejections when a key "unlocks" functionality in a paid app. Guideline 5.1.2(i) requires explicit consent per provider. Statement files can carry prompt injection, so tools must only propose drafts. Needs Keychain storage (none in the app yet), a provider abstraction and Penpot mockups. Roughly 3–4 weeks.

### G. Native chat with on-device Foundation Models (pair with F)
- Pros: no key, no cost, data stays on the device. Supports tool calling. KEEP-015 already plans this framework for parsing.
- Cons: iOS 26+ on Apple Intelligence devices only, while the app targets iOS 17. Context is reportedly about 4,096 tokens (unverified), so it suits short entries and summaries, not statements.

## Recommended order

1. Spike, then a shared tool layer and A (with KEEP-028).
2. B, after KEEP-059.
3. G as the default chat engine with F as an advanced option. Ship one API provider first, behind a protocol.
4. C only if demand from the steps above justifies a backend.

## Open decisions

- Can the user's chosen AI provider be an allowed data destination under PRD §4.4? Suggested: yes, opt-in per provider.
- Is chat on-device by default, with API keys as an advanced option? Suggested: yes.

## Not verified

- Apple's documentation didn't load. No Apple source confirms or rules out system-wide MCP in iOS 27, and blogs disagree.
- Siri extensions for third-party AI come from reporting and beta code. Apple hasn't opened the entitlement.
- ChatGPT plan limits come from third-party guides that disagree. Claude details come from search excerpts of Anthropic's help pages.
- A GitHub research issue quotes OpenAI staff saying users may not share API keys through bring-your-own-key apps. It wasn't confirmed in OpenAI's own terms and could rule out an OpenAI provider for F.
- Whether the ChatGPT or Claude apps work as steps in Shortcuts is untested.

Related: KEEP-015 (voice input), KEEP-028 (App Intents fix), KEEP-059 (CSV import and export).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A real-device spike records, for ChatGPT, Claude and Gemini, whether each can chain with Keep intents in Shortcuts and whether each can hand a generated CSV to Keep
- [ ] #2 Current API terms of each candidate provider are checked for bring-your-own-key use in a third-party app, and the result is recorded in the task notes
- [ ] #3 Apple's current documentation is checked for system-wide MCP and third-party AI in Siri, and the result is recorded in the task notes
- [ ] #4 The decisions on PRD §4.4 and the default chat engine are made by the user and recorded in the task
- [ ] #5 An ADR in ios/doc/decisions/ records the chosen options and the rejected alternatives with reasons
- [ ] #6 Each chosen option has its own follow-up backlog task with testable acceptance criteria
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
