# Internal grievances before hostile actions

**Goal:** Members of the player's diplomatic bloc raise disputes before TalkHammer executes hostility; vassals notify the suzerain first. Unsettled disputes may escalate after a grace period without suzerain permission.

**User policy:** On 5 December the user explicitly rejected an absolute ban or permission requirement: war may begin without approval, but with a delay to find a way out. Executor default: three full player turns. The timer, pending action and counterpart must be visible from the first notification; repeated AI nominations never restart or shorten it.

## Evidence and scope

script_log_051226_1823.txt:11384 has TH|STRAT|NOMINATE war cult_of_pleasure against har_ganeth, weight42. Lines11861–11866 show a generated declaration then native force_declare_war. Lines11890–11893 incorrectly treat the immediate read as refusal; lines11930–11936 observe Morathi's vassalage breaking and war with the player. Her later explanation is action=none, not the cause. The same nomination/false immediate verification repeats in script_log_051226_1841.txt. Screenshot shows the player's allied-war dilemma.

The known source is TalkHammer autonomy. Block it BEFORE the engine call, not by forcing peace after damage. Do not edit the current save or undo existing wars without an explicit request. Other mods/native AI bypassing TalkHammer are outside this first implementation; never claim universal engine interception.

## Design

- Pure persistent internal-disputes service owns pair/kind dedup, raised_at/due, pending/resolved/cancelled/executing/completed/manual states. Before execution recheck current living factions, bloc membership and relation, unchanged exact intent, absence of an already active war. No replay on load after ambiguous execution. Defer native result verification to avoid the original false-negative pattern.
- Bloc = player plus living AI vassals and allies. Intercept autonomous parley war BEFORE generating dialogue, parley apply war/hostile attitude and relevant native action handlers, plus autonomous vassal rebellion BEFORE breaking allegiance. External unrelated diplomacy remains as before.
- Notify player before any hostile call. For a two-ruler dispute create/reuse a saved group with a pure dispute card and an explicit three-turn deadline. Both parties state positions and may discuss compensation; ordinary chatter does not resolve a dispute. A completed mediated agreement resolves the linked intent, cancellation does not silently settle it.
- For a vassal grievance against the player request an audience instead of inventing a second AI participant. Preserve the vassal until due escalation.
- At deadline an unresolved eligible intent may execute once without approval. Use original native handlers with a narrow one-shot bypass. Verify the actual outcome after the native update and record failure/ambiguity visibly.
- Persist complaints, group link, clock and completion markers with the campaign. No stale campaign callbacks, duplicate groups or repeated declarations.

## Work

- [x] TDD pure timer, dedup, mediation and delayed native verification (internal-disputes.lua/test).
- [x] TDD original-handler interception, notifications and group/audience adapter (bloc-mediation.lua/test).
- [x] Build hooks, native packed integration checks, full suite and review.
- [x] README/context, unique test.23 commit/tag with SHA-256; local package only until installation is requested.

Existing bridge README and old user plans are preserved. No save mutation, game launch, remote publication or automatic repair of the current conflict.

## Execution and review

Pure queue tests reproduce and verify grace, symmetric pair/kind dedup, explicit mediation, live membership, stored execution marker, delayed native result verification, reload/campaign switching and failures. Adapter tests first failed on absent interception; after implementation they cover nomination before generation, war/cool/rebellion guards, exact original calls after due, external/benign pass-through, live relationships and actual core/agreements integration.

Review findings fixed with regressions: grace is not negotiation_until (the latter blocked immediate suzerain arbitration); vassal-to-player audience now has a reachable explicit resolution via native handle_command AND talk_to routes, limited to a current personal vassal petition. Independent allies still need agreement consent. Pending factual allegations are supplied without fabricating accomplished betrayals. End states are published once in histories/news/linked room, including deferred failure; original stale dispute cards close. Incomplete saved notification/discussion markers enter manual review rather than silently escalating after load. Named group titles identify both parties. All substantive findings addressed; final complete adapter suite includes the last title regression.

Native shipped actions has no hostile break treaty entries in TREATIES/CONCLUDE; no invented native functionality added. Existing CONCLUDE break* entries are guarded defensively if a compatible base supplies them. The known real paths are autonomous parley war/cool, direct TalkHammer war handler and vassals.rebel. Cool/treaty outcomes expose no authoritative reader and only retain native accepted-return semantics; war and rebellion have explicit native-state verification. Protection outside TalkHammer is not claimed.

Final verification: rebuilt Slaanesh/True Changeling [Codex] profile, node verify.mjs + verify.py pass 23 suites, 13 packaged Lua chunks, XML/button geometry and 739 palette rows. Build JS syntax and new Lua UTF-8 checked. Package SHA-256: 2fe67349995b43a6d1ac1a19cd59543d3dd43ffefe2e04453cc42938b4c33381. Release tag: talkhammer-diplomacy-expansion-v0.1.0-test.23. Local build only, not installed or published. User-facing generated mediation and real engine event timing remain to be observed in campaign.

Subsequent authorized installation, 5 December: user requested installation for testing. Elevated process checks confirmed game/managers closed. Backed up and hash-verified test.22 under backups/talkhammer-diplomacy-expansion-before-test23-install-20261205-160937-UTC, installed test.23 using canonical [Codex] filename, verified hash against tag. Receipt saved beside backup. No legacy duplicate, profiles unchanged, no game launch or save edits. Campaign verification remains pending; reproduce Morathi/Hellebron from a save before the declaration.
