# Ruler correspondence and agreements implementation plan

> Use superpowers:executing-plans for integration; independent correspondence and agreement engine tasks may be delegated under dispatching-parallel-agents. Use TDD and final code review.

**Goal:** Deliver substantive ruler correspondence and executable, campaign-persisted dispute/conditional/diplomatic agreements.

**Architecture:** Extend conversational-envoys and negotiation for letters; extend agreement service for validated terms and lifecycle; group-chat schema and group-panel expose the same terms with explicit confirmations.

**Tech Stack:** Lua 5.1, strict JSON bridge, Node pack builder.

**Spec:** docs/superpowers/specs/2026-12-02-ruler-correspondence-agreements-design.md.

## Global constraints
- No game launch, installation or remote publication. Preserve unrelated edits.
- Current player authorization and sender consent precede correspondence. Words alone never execute a treaty.
- Allies require voluntary agreement, force replaces only current vassal consent.
- Campaign/save/load and duplicate callback safeguards; native outcome verification.

## Review focus
- Short clarification must preserve exact recipient and message; cancellation clears pending work.
- Conditional agreement cannot pay or transfer early, or replay on reload.
- Changed ownership, treasury and relations must stop execution.
- Coalition threshold counts only eligible consenting members; no involuntary independent allies.
- Partial diplomacy failures remain visible and cannot replay payments/actions.

### Task 1: Correspondence
- [x] Failing tests for questions/proposals, clarification, continuation, stale response and sender refusal.
- [x] Extend conversational-envoys.lua and negotiation.lua while preserving confederation compatibility.
- [x] Focused test pass and report integration APIs.

### Task 2: Agreement engine
- [x] Failing tests for dispute deadline, condition wait/ready/expiry, peace/reparations, protection, coalition threshold and reload.
- [x] Extend agreement.lua with normalized optional terms, native adapter and persistent lifecycle.
- [x] Focused test pass and report schema/UI interfaces.

### Task 3: Integration and release
- [x] Extend group-chat proposal schema/prompts and panel descriptions/actions; test actual adapter/schema and UI flows.
- [x] Integrate ordinary dialogue, campaign lifecycle listeners and pack sources.
- [x] Full offline suite, package compilation, XML/geometry; code review and fix findings.
- [x] Update README/context, local uniquely tagged test build with SHA-256; record remaining in-game checks.

## Execution record

User explicitly authorized starting implementation; no additional design/plan approval requested. Existing checkout feature/group-agreements contains unrelated local edits, kept untouched. Work is divided by owned files; integration remains in the parent agent.

Baseline: original profile package reproduced SHA-256 0ca59ff13728bbb0ad877105ca32e7872be1a1498d2b38f3759c91cc25027cff; 14 Lua suites and 3 bridge Node tests passed. Existing Python runtime is 3.13 while old Lupa was cp312; installed compatible Lupa 2.8 locally under tools/python313-libs, leaving old tools intact.

Task 1: complete. Added three correspondence suites including actual expansion adapter, with sender consent, exact clarification, substantive response, history/news, followup and mutation isolation. Sender scope remains current AI vassals, recipients may be any living AI faction.

Task 2: complete. Added advanced engine suite and native adapter cases. Persistent conditional wait/reconfirm, arbitration deadline/current relation, coalition subset/threshold, peace/payment partial failure, saved protection and no replay are covered.

Task 3: schema/UI tests first failed on absent peace-only proposals, absent condition descriptions, unavailable enemy region/target facts and absent protection declaration listener; passed after integration. Shipped game script data_script.pack confirms FactionLeaderDeclaresWar attacker at context:character():faction(). Declaration check is delayed 0.2 with campaign/player guard. First complete integrated run: 19 suites, 11 packaged Lua chunks, XML and 739 palette rows passed.

Final review found condition-event deadline incorrectly removed earned rewards and two protection edges: protected aggression mistaken for defence after an unrelated declaration, and old enemies suppressed after peace. Reproduced with Lua tests and fixed. Condition fulfilled on time remains confirmable; current owner still rechecked. Protection tracks protected aggression and clears ended-war suppression. All focused regression suites pass. No unresolved important review findings.

Implementation decisions: ownership is the observable service condition, not proof which army helped; peace duration is a promise with breach detection; protections open confirmed war responses rather than control armies. These limits are visible in README/UI. No additional dependencies in the game package.

Final verification: rebuilt the current Slaanesh/True Changeling profile, then node verify.mjs + verify.py (Lua 5.1) passed all 19 suites, 11 packaged Lua chunks, XML/button geometry and 739 palette rows. node --test talkhammer-codex.test.mjs passed 3/3. Final package SHA-256: 08ede7cdf15ecbae814d363a6744500a82b61547055b4d5fc37fa3335f7c188c. Local release tag: talkhammer-diplomacy-expansion-v0.1.0-test.21. No installation or remote publication; manual campaign testing remains outstanding.

Subsequent authorized installation, 2 December: user explicitly requested copying to game. Elevated process checks confirmed game/mod manager closed. Backed up and hash-verified test.20 under backups/talkhammer-diplomacy-expansion-before-test21-install-20261202-184829-UTC, installed test.21 and verified SHA-256 against its tag. JSON receipt saved beside backup. Game not launched; campaign verification still pending. No remote publication.
