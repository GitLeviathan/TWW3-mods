# Conversational Envoys Implementation Plan

> Use superpowers:executing-plans, inline, with test-driven-development and final independent review.

**Goal:** Clarify natural confederation commissions, hear the ruler's honest stance, and immediately ask the recipient after consent.
**Architecture:** Extend the existing normal dialogue response with a structured commission field. A small service owns campaign-persisted clarification state and request tokens; existing negotiation executes validated unions without asking the sender twice. Ordinary replies retain their original delivery.
**Tech Stack:** Lua 5.1, existing bridge JSON schema and Node pack builder.
**Spec:** docs/superpowers/specs/2026-11-30-talkhammer-conversational-envoys-design.md (approved).

## Global Constraints

- No additional confirmation button; clarification answer suffices.
- No new powers under the Mask, forced confederation, or automatic peace chain.
- Never execute ordinary discussion, missing answers, stale callbacks, or unvalidated faction keys.
- Preserve user edits. Offline checks only; do not launch game. Build first; installation only when authorized and game closed.

## Review Focus

- Ordinary advice about confederation must remain conversation.
- Changed target/direction invalidates old callback and clarification.
- Save/load, new campaign and changed turn cannot replay an accepted commission.
- Sender consent must precede recipient request exactly once; rejection makes no request.
- All visible diplomatic descriptions use prose, including old commands' feedback; internal syntax remains compatible.

### Task 1: Validated submission and persistent clarification

**Files:** negotiation.lua, conversational-envoys.lua, conversational-envoys.test.lua, negotiation.test.lua.
**Interfaces:** negotiation.preview_union(key,from,to), negotiation.submit_union(key,from,to); conversation.prepare(key,text,player,turn), conversation.finish(token,decision), conversation.context(key), conversation.schema(format).
- [x] Write failing tests for sender approval without a duplicate sender request, refusal, clarification with short confirmation, invalid parties, ordinary advice, stale turn/campaign/duplicate response, reloaded clarification and unavailable recipient.
- [x] Implement service and reuse negotiation eligibility and recipient processing.
- [x] Run focused tests and full offline suite, record results.

### Task 2: Normal dialogue integration

**Files:** build.mjs, settlement-gifts.lua, integration tests.
**Interfaces:** prepare_conversation/finish_conversation exported from expansion; prompt context and schema composed with existing gift handling.
- [x] Connect token creation and consume commission response before normal delivery; clear awaiting state and publish actual progress.
- [x] Supply valid known faction roster, explicit current message, saved clarification and genuine eligibility restrictions to bridge.
- [x] Verify packed ruler compiles and ordinary/gift/legacy negotiation regressions pass.

### Task 3: Prose feedback and test.20 release

**Files:** group-panel.lua, agreement.lua, negotiation.lua, settlement-gifts.lua, gift-chronicle.lua, README.md, build.mjs.
- [x] Replace visible arrows with localized prose while retaining internal parsing and legacy history compatibility.
- [x] Run all offline suites, packed Lua compilation, XML and palette checks. Obtain independent code review and fix important findings.
- [x] Commit feature sources, tag unique test.20 with package SHA-256. Remote publication remains blocked by prior automatic review until user authorizes the destination. Leave installed game package untouched pending explicit instruction.

## Execution ledger

Working in existing feature/group-agreements checkout; unrelated bridge README and old plans preserved. User approved design and implementation; continue without another plan approval. Letter clarification (Sisters thanking Morathi) is a confirmed adjacent issue, outside this confederation implementation; do not claim it fixed.

Task 1: complete. New service tests first failed on the missing module, then passed with validated single-recipient submission. Clarification pending/retry and changed-party confirmation regressions pass.
Task 2: complete. Actual expansion installation tested for schema/context composition, clarification and single recipient request. The packed callback prefix is executed against stale/current requests to verify that stock callback side effects are guarded.
Task 3: complete. 14 offline suites pass; 11 packaged Lua chunks compile; XML, action geometry and 739 palette rows verified. Independent review found stale awaiting reset, lost pending drafts and false idle status; all addressed with regression coverage. No game launch or installation.
Ruling: retain legacy arrow strings in saved evidence and command parsers, sanitize only display; this preserves old gift chronicle migration and command compatibility.
Ruling: a pending clarification survives a failed response, but explicit unrelated legacy orders or gifts cancel it; prevents a later short confirmation from reviving obsolete terms.
Remote publication remains blocked by the prior automatic review; no bypass or retry without user authorization.
