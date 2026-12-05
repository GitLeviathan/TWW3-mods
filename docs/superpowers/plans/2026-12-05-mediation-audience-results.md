# Visible mediation and asynchronous war results

> **For agentic workers:** Use superpowers:executing-plans for this repair. Track each test before changing implementation.

**Goal:** Correct the two defects confirmed in the user's test. Vassal grievances must visibly reach the suzerain before escalation; a native war waiting on the allied-war panel must not be reported as failed.

**Architecture:** Keep the existing persistent dispute queue and group agreements. Present the saved group automatically when the local player's UI is free, preserve drafts, and start at least three full player turns at first presentation. Keep native execution separate from observation: verify actual diplomatic state on UI ticks and campaign events without repeating any action. Recover test.23's false unverified status by observation only.

**Tech stack:** Lua 5.1, existing TalkHammer UI/core, Node pack builder, Lupa fixtures.

**Spec / authorization:** User's existing pre-war mediation requirement, explicit permission for escalation without suzerain approval after a delay, and “Исправляй, дорабатывай” after the diagnosis. No new policy or approval flow.

## Constraints and review focus

- Preserve unrelated edits and work on the existing feature branch; scoped staging only. No save mutation, force peace, game launch, or remote publication.
- UI blocked by another campaign panel, pending model reply, accept card, group draft, or visible personal draft: wait without consuming the grace period.
- Saved pending test.23 disputes get a visible presentation and a fresh minimum grace period once, reusing their room. Shown disputes never reset the clock on load/repeated nominations.
- Native declaration may take minutes behind a modal; remain awaiting confirmation and never replay it. Observe positive results after reload as well.
- Completed group settlement cancels intent immediately before escalation; chat or closing a panel does not.
- Old false-negative records may be corrected only with positive native evidence; do not resurrect cancelled/resolved disputes.

## Tasks

1. [x] Add failing persisted-core regressions for delayed presentation, first-show clock, no timer reset, asynchronous result observation, reload and test.23 correction. Implement the gate and observation API; run core suite.
2. [x] Add failing UI/adapter regressions for automatic named group presentation, draft preservation, personal petitions, modal deferral, native event observation and settlement at deadline. Implement adapter/panel/build hooks; run targeted suites.
3. [x] Build test.24, run the full package checks, review changed code independently, document results and limitations. Commit scoped sources and annotate a unique local tag with package SHA-256. Install only within existing user authorization and with the game closed; otherwise leave a verified local package ready.

## Progress / rulings

- Root cause evidence: dispute #1 raised turn110, due113, group replies exist; no explicit presentation. On turn113 force_declare_war at2831.7s, ally_attacked closes2844.7s, chronicle then confirms war. Save113: both remain player's vassals, mutual relation=war, queue falsely failed/unverified.
- Existing full Lua suite passed before edits (23 suites); native API lookup continues from shipped game scripts. Existing feature branch contains unrelated ongoing cult work, preserved by scoped changes/staging.
- Native API contracts checked in shipped data_script.pack: campaign_manager:is_local_players_turn(true), campaign_manager:get_campaign_ui_manager(), campaign_ui_manager:get_open_panel(). UI show/init contracts checked in installed TalkHammer source.
- Added mediation-ui.lua as a small separately testable bridge. Review found that native request_audience clears the field and changes counterpart before a late guard, and successive personal presentations could flash past. Both findings reproduced by failing tests, then fixed: native request deferred until the guarded personal presentation, pending_field_clear preserved, hidden personal drafts defer, active automatic audience blocks the next until dismissal. Scoped petition subject prevents a ruler with two grievances asking about the wrong one. Current deadline is redrawn for an already open room and shown in personal subtitle.
- Read-only compatibility check against the actual save113 TalkHammer snapshot passed: failed/unverified becomes executed/verified in memory using native saved war evidence; zero native actions and no save writes.
- Final fix-pass review found no remaining critical/important issues; reviewer independently reran all five scoped suites. Final build passed 25 Lua suites, 14 packaged Lua chunks, XML/button geometry and 739 palette rows. Package SHA-256: ad9d1d3ee227e01b0c1e1a79dee6fc0a697eb6cff83aaecb4c0e18beadc5bef4. Elevated process inventory found game and mod managers closed before installation. Campaign presentation/event timing still requires a real game test.
- Source commit f6a352b; annotated local tag talkhammer-diplomacy-expansion-v0.1.0-test.24. Installed and hash-verified on 5 December at19:52 UTC using canonical [Codex] filename, after another elevated process check. Previous test.23 backed up and verified at D:/ChatGPT/TWW3/backups/talkhammer-diplomacy-expansion-before-test24-install-20261205-195226-UTC/, with installation-receipt.json. No duplicate, profile change, game launch, save mutation or remote publication. For a live check use the existing autosave112 before the war; the turn113 war is not undone.
