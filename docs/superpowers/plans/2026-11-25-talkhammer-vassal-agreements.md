# TalkHammer Vassal Agreements Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox syntax for tracking.

**Goal:** One persistent, revisioned group agreement for one settlement and immediate gold payments, explicitly executed by the player.

**Architecture:** A separate agreement service owns validation, revision consent and a persistent execution journal. Group chat submits one structured discussion request, the panel presents terms and explicit confirmation controls, and the existing campaign adapters execute and verify changes.

**Tech Stack:** Lua 5.1, existing TalkHammer bridge, Node pack builder, offline Lupa tests.

**Spec:** docs/superpowers/specs/2026-11-25-talkhammer-vassal-agreements-design.md

## Global Constraints

- One settlement and any number of immediate payments; no deadlines or contingent services.
- Every affected independent ally must accept the entire current revision. Only current player vassals may be compelled.
- Player confirmation is mandatory. Save journal with campaign; never replay uncertain operations after loading.
- Preserve existing user edits. Build locally; do not install or launch the game.

## Review Focus

- Duplicate/stale bridge replies must not accept a changed revision or another campaign.
- Outgoing payments are summed before executing, including repeated payers.
- A former vassal now allied needs consent; a neutral participant stops execution.
- Loading after issuing an action reconciles actual balances/ownership without replaying it.
- Failed compensation becomes a terminal manual-resolution result with actual balances.

### Task 1: Agreement service

**Files:** Create agreement.lua and agreement.test.lua in talkhammer-diplomacy-expansion.
**Interfaces:** new(deps), propose(room,terms), respond(room,revision,replies), prepare(room,force), execute(room,revision,force), recover(room). Dependencies provide player, relation, balance, owner, adjust, transfer, defer, save and completion.

- [x] Write and run failing tests for revisions, mixed consent, lost vassalage, aggregate funds, settlement rejection, partial payment, failed refund and recovery.
- [x] Implement validated terms and consent, write-ahead treasury snapshots and guarded ownership verification. Persist terminal results and prevent retries.
- [x] Run agreement tests and existing Lua suite.

### Task 2: Discussion and UI

**Files:** Modify group-chat.lua, group-panel.lua, gift-layout.mjs; extend their tests.
**Interfaces:** chat.agreements; bridge returns optional proposal and structured decisions tied to request revision. Proposed amendments are candidates, adopted explicitly by player; adopting clears every consent.

- [x] Add failing integration tests for bridge proposal, candidate adoption, ordinary replies, stale response and explicit confirmation.
- [x] Include active agreement, available regions, exact faction keys and current terms in the single group request. Validate bridge values in Lua.
- [x] Show one terms card with affected participants and decisions. Add discuss, adopt amendment, cancel, voluntary confirmation and two-step suzerain decision controls.
- [x] Run integration and existing panel tests.

### Task 3: Campaign adapter and build

**Files:** Modify build.mjs, gift-chronicle.lua, README.md; add offline verification runner.
**Interfaces:** Install agreement service with cm/state/chronicle; record settlement_agreement distinct from voluntary gifts, add notes to all involved factions.

- [x] Test campaign adapter and recovery, then package module and controls, update version test.18.
- [x] Run all offline tests, compile every packed Lua chunk and verify XML/layout and pack entries.
- [x] Review diff, commit only feature files, annotate unique test tag with package SHA-256 and push commit/tag to origin per AGENTS.md.

## Execution record

User explicitly requested plan followed by implementation; execute inline without another design approval. Work in the requested checkout on a feature branch, preserving unrelated edits. Uncertain recovery stops for manual resolution instead of replaying an operation.

Implementation verification: 11 offline suites passed; 9 packed Lua chunks compiled with Lua 5.1; XML parsed and agreement actions checked against Send geometry. A fresh reviewer found overlapping actions, invisible empty-response consent, lazy recovery and missing automatic discussion; fixes are covered by regressions. Additional regression covers cancelled-card late replies and rejected-transfer chronicle cleanup.

Ruling: unresolved or externally changed execution snapshots terminate as manual resolution, preventing replay or speculative refunds; this prioritizes avoiding duplicate campaign actions. No deferred review findings. No game launch or package installation performed. Version commit and tag are the release record.
