# Suzerain decision feedback

> Execute inline with superpowers:executing-plans; obtain a fresh review after the complete change.

**Goal:** Make the already authorized two-step suzerain order obvious, explain blocked actions in the fixed subtitle, and record diagnostic outcomes without changing agreement eligibility or executing anything before confirmation.

**Design:** Keep the existing action positions and consent rules. Explain the decision button in a native tooltip. Preparation shows an explicit instruction to press Confirm and states that nothing has executed yet. While armed, Back discards preparation and preserves the draft. Rejections override the generic next-step subtitle with the actual reason and a useful next action. Log room, action, revision, outcome and reason, never dialogue or prompts. Include the previously prepared test.37 list tooltips in the next package.

**Files:** `group-panel.lua` owns presentation and click handling; `group-panel.test.lua` verifies transitions; `build.mjs`, README and project context record test.38.

**Architecture:** Keep validation and campaign operations in the existing agreement service. The panel presents preparation, confirmation, contextual refusal and return states; queued Back/Cancel events retain the preparation and revision the player actually clicked.

**Tech stack:** Lua 5.1, native TalkHammer UIComponent tooltips, existing Node package builder and Lua/XML verifier.

**Spec:** The Design section above implements the user's request to make the existing decision workflow clear.

**Constraints:** No campaign operation before separate confirmation; no changes to consent eligibility; preserve drafts, saves and launcher profiles; use native three-argument tooltips. Include earlier test.37 changes when packaging.

**Review focus:** A stale Back must never cancel a new revision. Refusal remedies must name a visible action for placeholder/amendment/current package. Updated room data must clear stale feedback. Non-force acceptance must retain separate confirmation. Logs must contain metadata only.

## Implementation and verification

- [x] Add failing regressions for a rejected order's subtitle, explicit ready instruction/tooltips, Back preserving the agreement, and diagnostic outcomes.
- [x] Implement presentation and Back semantics in the panel only; retain engine prepare/execute validation and mandatory separate confirmation.
- [x] Run focused panel/engine suites, build the package, run all Lua/XML/layout checks and obtain independent review.
- [x] Commit sources and create the annotated test.38 tag with package SHA-256. Install with backup and receipt only if game and manager are closed; otherwise leave a prepared package and report that state.

## Verification ledger

The initial fixed-subtitle regression failed before implementation, then passed. Independent review identified a queued Back/replacement-revision race and a hidden Discuss remedy. Both were reproduced, fixed and covered by RED→GREEN regressions. All 37 Lua suites, 16 packaged modules, XML/geometry/palette and Node layout pass for SHA-256 b6a451430029b291ca838e52070f2edb88f62e8c0d5e0faf7ce055da29ac4e4a. Final independent review is clean after both fixes. Installed test.38 from source commit d6bf05c with verified source/installed hashes, after checking game/manager closed. Previous test.36 and receipt verified in D:/ChatGPT/TWW3/backups/talkhammer-diplomacy-expansion-before-test38-install-20261206-162440-UTC/. No game launch, save or profile changes. Native in-game appearance remains unverified.
