# Explicit group terms and confederation decrees

> Execute with superpowers:subagent-driven-development for the independent engine/UI units; root owns the group request lifecycle and integration. Run a fresh review after integration.

**Goal:** Keep ordinary group conversations as dialogue, update executable conditions only on an explicit drafting action, and allow Har Ganeth to enter the Cult of Pleasure by a confirmed suzerain decree.

**Design:** Groups open in Dialogue. Conditions is a separate view of the existing card; opening it never changes the card. Draft terms explicitly requests a new complete package from the latest conversation, replaces the reviewed revision only after validation, resets consent, and never starts another request automatically. Ordinary chat appends conversation only, even when the model emits a proposal or consent. Discuss explicitly requests consent for the exact saved revision without rewriting conditions. Legacy amendments remain manually adoptable. Source control requests/results are hidden from the spoken transcript but retained as data. Existing records and histories remain intact.

**Architecture:** `group-chat.lua` binds each asynchronous request to chat/draft/consent mode and the captured campaign/room/revision; only draft may replace terms and only consent may record decisions. `group-panel.lua` routes dialogue and card into separate scroll scopes with an explicit toggle. `agreement.lua` validates and journals the irreversible confederation, then verifies actual absorption without replay after reload.

**Tech stack:** Lua 5.1, native UIComponent controls and Listview, existing strict bridge schema, Node pack builder, Lua/XML/layout regression suites.

**Spec:** The user explicitly requested executable confederation decrees and dialogue first, with conditions updated only after pressing a dedicated button.

**Constraints:** No campaign mutation before final execution click. Current vassals may be ordered; independent allies must consent. Confederation direction is `from=absorbed`, `to=recipient`; never infer success from a call not throwing. Persist intent/proof and verify real ownership/faction state; uncertain results require review and no repeated invocation. No native Unicode pattern operations in UI labels. Preserve save files and launcher profiles. Builds receive a source commit and unique annotated test tag with SHA-256; no remote publication.

**Conservative boundary:** Confederation may carry narrative promises between the same two parties, but mixed payments/settlement/conditional/other diplomacy packages are rejected explicitly until their ordering can be verified reliably. Promises do not guarantee character roles or economic bonuses in the engine.

## Units and verification

- [x] Engine: add confederation operation/adapter, validate direction/culture/consent, persist intent and verify absorption; cover refusal/forced/independent consent/partial/reload cases with RED→GREEN tests.
- [x] Core: chat/draft/consent request modes; ignore unsolicited model proposals/decisions; explicit draft replaces current card without auto-discussion; explicit consent preserves terms; add schema and prompt support for confederation, do not copy escalation due into arbitration delay.
- [x] UI: separate chat/conditions views, hide control posts and execution metadata from spoken history, show real merge direction and confirmation effect, preserve scrolling/drafts/read-only/stale-click protections, verify geometry.
- [x] Integration: update affected expectations to the explicit-action contract; run all package and layout checks, fresh review, fix findings, build test.39, commit/tag with SHA-256.
- [x] Install only when game and manager are closed; verify backup/source/installed hashes and receipt, then record status. Do not launch the game or edit saves/profiles.

## Review focus

- A normal message, even containing proposed terms and explicit approval text, must not change the saved package or consent.
- Failed/ambiguous drafting must preserve the prior valid card and decisions, without reviving completed/archived work.
- Async replies must remain bound to the initiating mode, campaign and reviewed revision.
- The deadline for hostile escalation must never become an automatic prohibition on an earlier suzerain remedy.
- Irreversible absorption must be journalled before execution and never replayed after reload or partial success.
- UI toggles and lower buttons must stay readable, mutually exclusive where reused, and preserve the original game dragging behavior.

## Verification ledger

New mode isolation and UI regressions were observed failing before the changes and passing afterward. Engine tests cover native recipient-first invocation and region-proof verification, including missing/dead source, refusal vs lawful coercion, independent consent, partial results and reload without replay. Existing automatic-draft expectations were updated to explicit button actions. Full final package passes 40 Lua suites, 16 packaged-module compilation, XML/geometry/739-color checks and Node layout. Fresh independent review found no actionable P1/P2 issues, including the final mediation_result metadata delta. SHA-256 51b1288049374da3b72cb9b4cd9e89e4b9ee5d81d50bd2aa04003740edb29158. Sources committed as b4c1fad, annotated tag talkhammer-diplomacy-expansion-v0.1.0-test.39 with the package SHA-256. Installed with source/backup/installed hash verification and a receipt in D:/ChatGPT/TWW3/backups/talkhammer-diplomacy-expansion-before-test39-install-20261206-170713-UTC/. Game/manager were closed; no game launch or save/profile edits. Actual in-game rendering and merge remain untested.
