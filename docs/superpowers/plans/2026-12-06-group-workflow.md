# Group screens, ordered agreement workflow and latest-message opening — test.28

**Authorized requirements:** User reported automatic group -> Groups overlays old scroll history on selector; asks buttons ordered by action sequence, understandable next action after an invalid draft, and open chats at the end by default. Keep larger font and all test.27 diplomacy behavior.

**Evidence:** Screenshot shows native history and thumb above group picker. Scroll runtime re-shows host every ui.tick and knows gift/model overlays only. Selector stage stays ui.mode=group, so runtime cannot distinguish room versus list/name/roster/select. group-panel prints every agreement_error as generic terms (settlement/amounts), hiding actual validation reason. Current positions put accept/order before formalize. Current maxValue SetProperty does not reliably move native viewport on opening.

**Design:** Explicit ui.set_message_view(bool) called on stage transitions/leave, honoured by tick/paint/fallback; selector never retains history hitbox or visible old body. Add ui.scroll_to_latest() for explicit opening/reopening, preserving position for updates while reading. Use documented native controls/actual geometry when slider property change alone does not dispatch scrolling.

**Ordered row:** navigation Members; step1 Draft/Adopt at176; step2 Request consent at380; step3 Accept/step4 Confirm at584; alternative suzerain order above the flow at708/y38; Cancel792; Send918. Mutually exclusive controls share slots. Pure original dispute placeholder needs drafting before voluntary acceptance, but explicit suzerain arbitration remains available. Show fixed next-step subtitle plus contextual card guidance, precise validation reason, and no fabricated need for cities/gold on a trade/mediation draft.

**Work:**

- [x] Scroll runtime + regressions, explicit menu suspension and default/reopen bottom behavior.
- [x] Diagnose rejected draft from latest save/log if present; surface/persist actual reason, do not invent root cause or coerce invalid terms.
- [x] Parent owns group-panel/layout/tests and cross-module regression automatic presentation -> selector -> room, ordered steps and actionable errors.
- [x] Full pack tests, independent review, test.28 local source commit/tag, closed-process installation with verified backup. No save mutation, game launch, profiles or remote publication.

**Review focus:** asynchronous replies while selector open, frame close/rebuild/fallback, same room reopening versus live updates, no native callback loops or stealing deliberate reader scroll, formalize/adopt/request-consent/accept/confirm ordering, no consent or execution just from a draft.

## Evidence and checks

- Actual read-only save113 updated6 December00:11:25: room2 error resolves_dispute, original revision1, no decisions, id2/due116; latest trade/NAP discussion exists. Rejected raw proposal was not retained, so exact malformed field is unknown. A bounded diagnostic descriptor is now persisted for invalid drafts.
- Explicit boolean true + blank dispute description now reuses the actual original active linked grievance text before validation. Only that original placeholder qualifies; no link/terminal/wrong type/later revision/missing actual description still reject. New revision gets no inferred consent. RED->GREEN tests cover safe normalization and rejection boundaries.
- Runtime menu suppression and named independent overlay holds prevent paint/tick/fallback resurrection. Gift picker acquires/relinquishes its own hold atomically; releasing it cannot show history underneath another selector. Native arrow callback dispatch moves actual viewport, not only slider properties, with restored temporary step and bounded follow ticks.
- Explicit reopening goes to end; same-visible personal reply and group reply preserve reading position, including legacy fallback. Parent renderer/controller integration regression covers auto room -> Groups -> late paint -> same room reopen.
- Final build passes 31 Lua suites, 15 packaged Lua chunks, XML/geometry, 739 colours and Node ordered-layout/native-list test. Independent review found a consent display regression for threshold coalitions: fixed by reusing the read-only agreement selection rules, with a regression test. Review then found no remaining actionable P1/P2. Actual native game interaction still requires confirmation in campaign.
- Final pack SHA-256: e4752e317a099ba4479402cfd72e2047f13d6d88c7f7991b496d043282fbcf81. Source commit a9baf35; annotated tag talkhammer-diplomacy-expansion-v0.1.0-test.28. Installed with no game/manager running, installed hash matches. Prior test.27 backup hash matches c9dd4e40a7e44b77c8a65c757d7f3cacd29910859205b124a032dcf3f185d452; backup and receipt: D:/ChatGPT/TWW3/backups/talkhammer-diplomacy-expansion-before-test28-install-20261205-213028-UTC/. No save/profile mutation, game launch or remote publication.
