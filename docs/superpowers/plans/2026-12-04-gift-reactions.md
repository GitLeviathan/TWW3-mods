# Automatic gift correspondence

**Goal:** After a confirmed AI-to-AI settlement gift, the donor addresses the recipient and the recipient answers the donor with their actual relationship and character, including sarcasm or resentment.

**Approach/design:** Reuse ask_envoy and the existing histories/news renderer with a dedicated post-transfer service. Ordinary correspondence requires a new order and is therefore unsuitable as an automatic trigger. This exchange describes an accomplished event, never asks permission or reruns a transfer. Trigger only after game ownership verification, including deferred transfers. One batch yields one exchange listing only successfully transferred cities; failed/cancelled gifts yield none. Free group settlement transfers use the same path; paid exchanges remain agreement discussions.

**Constraints:** No prescribed gratitude, no invented bilateral relationship facts, no false assertion that an ordered gift was voluntary. Both speakers use their own identities and bilateral relationship facts. Publish donor line then recipient response without another user command. Avoid human player impersonation. Persist dedup status before asking the bridge; duplicate, late or old-campaign responses cannot replay the exchange. Errors leave the gift intact. Do not install while the game is running; remote publication remains deferred.

**Files/interfaces:** gift-reactions.lua install(deps,api).confirmed(gift), settlement-gifts.lua success hooks and ruler.notify_settlement_gift, agreement.lua free-transfer hook, build.mjs module injection. Tests: gift-reactions.test.lua + actual gift adapter integration.

- [x] Add failing service tests and implement sequential announcements/reactions with saved duplicate guards.
- [x] Test and wire single, deferred, batch and free-group gift success; exclude failed gifts and confederations.
- [x] Build/test full package, independent review, README/context and unique local version tag with SHA-256.

User authorized this concrete feature on 4 December. Voice work is deferred in active TODO. Existing bridge README and old user plans must remain untouched. Baseline release is diplomacy test.21; new release test.22.

## Execution record

Service regressions first failed before the new module. Root adapter tests failed on absent confirmed single-gift reaction and absent free-group gift reaction; both pass after success-only wiring. Batch tests cover one exchange after deferred verification and only the successful city in a partial batch. Module tests cover forced vs unknown voluntariness, AI identities, no campaign mutations, duplicate/late callbacks, changed ownership, human/dead parties, campaign/turn changes, same numeric transfer ID after reload, storage/report/bridge errors.

Numeric bilateral attitude API verified in the installed game's data_script.pack: wh2_dlc13_empire_politics.lua, wh2_dlc14_tzarkans_whispers.lua and wh3_campaign_ogre_contracts.lua call diplomatic_attitude_towards with a faction-key string. Regression verifies asymmetric -100/+80 values and unknown fallback. Peace is not interpreted as friendship.

Group reaction payload persists on the agreement without a campaign-table self-reference; ordinary batch reuses one reaction-result object. Reactions are cosmetic post-event correspondence and cannot undo a transfer. Existing user-directed letters remain unchanged.

Final verification: rebuilt against installed Slaanesh/True Changeling [Codex] profile. node verify.mjs + verify.py pass 21 suites, 11 packaged Lua modules, XML/geometry and 739 palette rows. Independent review reran four relevant suites and reported no important actionable findings. SHA-256: c2515bc04bf9d1dab855dbb15e08f08c99ed1943a47c43b7e3b7e1dd72b06fe3. Local tag talkhammer-diplomacy-expansion-v0.1.0-test.22. No installation, game launch or remote publication; generated in-game tone remains to be observed.

Subsequent installation authorized by user, 4 December (Moscow): elevated process check confirmed game/managers closed; backed up verified test.21 to backups/talkhammer-diplomacy-expansion-before-test22-install-20261203-221712-UTC; installed test.22 under canonical [Codex] filename, hash matches tag. Receipt saved, no legacy duplicate, profiles unchanged, no game launch or remote publication.
