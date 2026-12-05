# Dialogue settlement to an executable agreement — test.27

**Goal / approved scope:** User asked “Доработай” after the diagnosis of Elspeth/Khalida: spoken cooperation leaves the original dispute card at no consent, and group agreements cannot execute trade. Build the agreed dialogue → reviewed card → explicit participant consent → player confirmation → verified diplomacy and dispute resolution flow.

**Observed evidence:** Live UI turn113: Elspeth proposes trade, exchange of magical knowledge and border respect; Khalida supports cooperation and envoys. Card remains revision1, both decisions absent, cool escalation due116, Accept blocked. Current schema only peace/protection/coalition; prompt allows proposals only from explicit current player deal requests, not ruler suggestions this round. No inference of formal consent from arbitrary positive prose.

**Design / contracts:**

- Extend normalized diplomacy kinds with `trade` and `non_aggression`, same `{kind,from,to,turns}` representation as peace (zero duration for these engine treaties). Native adapter reads actual bilateral treaty state and verifies force calls; unavailable/unconfirmed/partial states cannot claim completion or repeat calls on load.
- Add `commitments` array `{from,to,text}` for visible roleplay promises without automatic research/economic/army effects. Validate member keys and text, require each affected participant's consent; persist with completed card.
- Add normalized `resolves_dispute` boolean, defaultfalse, permitted only for an actual linked internal dispute with nonempty dispute description. Only explicitly resolving completed terms close that queue entry. Legacy original pure-dispute cards retain their original resolution semantics.
- `chat.formalize(id)` sends an explicit current request to draft terms from the latest discussion, never invents amounts/durations or unrelated past deals. Button **Оформить условия** shares the amendment slot and is mutually exclusive with **Принять поправку** and execution confirmation.
- Permit rulers to propose concrete terms in the current mediation round. A first concrete proposal replacing the linked empty dispute placeholder becomes a new reviewed revision and starts a fresh explicit consent round; no consents carry across. Changes to substantive existing terms remain amendments requiring adoption. General unrelated chatter does not reset or rewrite a deal.
- Prompt/schema include linked dispute metadata and instruction that decisions refer to the entire active revision. A positive general reply is not automatically consent. Current saved rooms can use formalize; automatic execution remains forbidden.
- UI lists actual treaty effects, commitments and dispute resolution separately. Mediation observes completed resolving cards immediately on UI ticks and at turn start, so the linked delayed hostility is cancelled and visibly reported.

**Ownership / work:**

1. [x] Agreement engine+native adapter, tests: `agreement.lua`, new `trade-agreement.test.lua` and relevant agreement tests. Interface above is binding for parallel chat/UI work.
2. [x] Dialogue/schema/card lifecycle, tests: `group-chat.lua`, `group-chat.test.lua` and optional focused new tests. Produces `chat.formalize(id)`.
3. [x] Parent owns UI/layout, mediation link, build/version/docs and integration tests. Add full structured trade+resolution confirmation path, unrelated-card regression, saved dialogue path.
4. [ ] Full pack verification, independent final review/fix, test.27 local commit/tag with SHA-256. Install only with game/managers closed and verified backup; no save edits, launch, profiles or remote publication.

**Review focus:** old saved placeholder versus a real amendment; no stale/reordered replies or inherited consents; deferred native treaty result and save/reload must never duplicate; partial verified treaties plus failed later operation remain visible/manual; unrelated completed deal must not settle an internal grievance; roleplay pledges must not advertise nonexistent effects.

**Progress / rulings:** Existing unrelated bridge README and two old user plans are preserved. Existing feature branch continues in place with nonoverlapping file ownership. Use regression-first changes and complete the existing package suite.

- Protocol: pure core uses treaty(kind,a,b)->bool|nil, trade(a,b), non_aggression(a,b). Normalized missing fields become commitments={} and resolves_dispute=false. Resolution conservatively requires every room member's consent, so neither claimant is omitted by a one-sided remedy.
- Native bilateral readers verified in data_script.pack narrative/ Aislinn scripts; force methods verified in local episodic_scripting documentation. Trade/NAP deferred verification/reload journals never replay or issue unattempted operations. Legacy incomplete operation plans remain manual rather than falsely certifying partial success.
- Dialogue decisions now bind decision_revision to the captured active revision; direct legacy test callbacks can omit it, actual strict schema requires it. First visible duplicate reply consumes its decision slot, preventing a hidden duplicate from signing.
- Parent RED->GREEN regressions covered immediate settlement, unrelated completed cards, visible treaty/promise/settlement terms and formalize/confirm controls. Added hold(d) to persistent dispute queue: confirmed resolving card in execution waits for native result, without holding unrelated disputes or introducing an approval requirement.
- Integrated fixture settlement-flow.test.lua runs the real group service, agreement engine and mediation adapter: saved dialogue -> formalize -> fresh revision/consent -> player confirmation -> actual treaty state -> immediate grievance resolution; deadline race and no double execution pass.
- Initial full build passes29 Lua suites,15 packaged Lua chunks,XML/button geometry,739palette rows and Node layout check. Independent final review pending. Real LLM phrasing/native campaign diplomacy still require in-game observation.
- Final review found and fixed two P2s with RED->GREEN regressions: terminal linked disputes now reject resolving proposals/prepare/recovery/continuation, newer resolving cards expire at escalation, and interrupted room outcome markers reconcile; two new CP1251 journal labels repaired to UTF8. Pack verifier now fatal-decodes every Lua/XML source. Reviewer reran six focused suites and original deadline reproduction; no remaining P1/P2 findings.
- Final rebuilt package passes29 Lua suites,15 packaged Lua chunks,XML/button geometry,739palette rows and Node native-list layout test. SHA-256:c9dd4e40a7e44b77c8a65c757d7f3cacd29910859205b124a032dcf3f185d452. Game/managers were closed on elevated process inventory; installation follows local version commit/tag.
