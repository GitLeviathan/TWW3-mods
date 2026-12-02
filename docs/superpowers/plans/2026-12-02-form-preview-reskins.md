# Reskin preview corrections

**Goal:** Correct the six reported form previews and provide explicit scene rotation without relying on the equipment controller's undocumented support for composite scenes.

**Evidence:** test.6 placement matches the holder. Five reported scenes use frontend cameras/environments; working Sigvald has an empty environment. Grombrindal's mesh uses humanoid01 but its scene animates humanoid03. Belakor has a valid humanoid16c mesh but no native preview scene.

**Scope:** Keep other forms and native campaign controls unchanged. Use private scene paths, selected-form assets and compatible animations. Keep Sigvald's original model/animation/camera as the control at angle zero. No campaign character or save mutation; no automatic game launch. Preserve existing unrelated edits. Prior restriction on remote publication remains in effect.

**Execution:** User approved the preceding debugging plan and requested implementation. Work in the existing feature checkout to retain prepared local assets. No additional worktree or delegation for implementation.

- [x] Reproduce missing private scene and rotation handling with failing package/Lua tests.
- [x] Adapt the known-working Sigvald CAAB scene into private scenes for the six reported forms. Preserve unknown fields; round-trip original bytes. Replace asset and compatible animation; retain the control's animation-set key only for Sigvald and clear it for direct clip loading on other forms. Use the control camera scaled by test height, with a humanoid minimum. Clear frontend environment; do not modify textures or external mods based on missing-reference guesses.
- [x] Add left/right rotation controls for these private scenes, changing model yaw in 30-degree steps. Preserve selected form, reset on selection change, ignore hidden/stale input; keep other forms' behavior unchanged.
- [x] Build and independently parse scene output, run existing and new checks, review changes. Hash `6f49376eea8ef92d58a05e8dedda455f13837b60b485bed9e47623eb27f9c216`. Camera/colour/rotation rendering still needs the engine; source release is preserved at the end of preparation.
- [ ] With game closed, install verified package with backup, then inspect six forms and rotation. Ask for the concrete user action when engine observation or installation is blocked.

**Review focus:** Wrong rig/animation; scene leaking frontend environment; binary offsets after string changes; stale rotation clicks; compound models outside the six-form scope.

Engine observation: user opened Sigvald. Two opposite left-button drags showed the rotation cursor but did not change model orientation. Belakor was blank and Vlad was shifted/clipped with patchy colours. Returned selection to Sigvald, did not equip a form or change the campaign.

Review: no P1/P2 findings. Top toolbar replaces a proposed bottom placement to avoid native battle-selection controls. A hover-state reset on polling was reproduced RED and fixed GREEN. A mutated unknown root version was accepted before validation and rejected after the added guard. Original control CAAB byte-round-trip and independent Python parsing of all72 outputs pass. User asked to save and close the game for installation. No remote publication, installation or game launch yet.

Release: source commit `7e85b1e`, annotated local tag `changeling-form-preview-v0.1.0-test.7`. After user replied «Закрыл», installed test.7 with matching SHA-256. Verified test.6 backup and receipt: `D:/ChatGPT/TWW3/backups/form-preview-test7-install-20261202-202236-UTC/`. No game/manager process found at installation; no game launch by agent. Waiting for user to open Sigvald for engine checks; final task remains unchecked until rendering is inspected.

## Test.8 follow-up after engine inspection

User resumed engine test: Scarb/Tyrion good. CUA observed Grom grey material/plane defects and confirmed a 30-degree button turn; Belakor severe vertex deformation; Neferata blank; N'Kari visible/clipped without controls; Vlad centred but patchy materials. Returned selection to Sigvald without equipping a form.

- [x] Reproduce Belakor wrong body clip in a failing package assertion. Read actual animation headers: the selected shield clip is p_shield01_hu16c,11bones, not humanoid16c. Choose the114-bone body stand clip; validate headers of all eight effective clips, including v7 Tyrion.
- [x] Produce a private Grom definition with only the WSModel version of duplicate body geometry; preserve weapon/empty slots. Parse resulting XML independently. Material improvement is a hypothesis pending engine, not a proven fix. Do not edit original reskin.
- [x] Add Neferata and N'Kari private scenes/rotation, test Lua controls/context/angle reset.
- [x] Verify all96 CAAB scenes with independent Python parser; verify24 Scarb/Tyrion scenes byte-identical to installed test.7; all four relevant suites and3 bridge tests pass. Reviewer found no actionable issue.
- [ ] Install test.8 after user closes game; inspect Grom materials, Belakor body, Neferata visibility and N'Kari framing/rotation. Vlad materials remain a separate unresolved issue.

Test.8 SHA-256: `b6dc7a440867c420f3e4edcca78742bd594c5ef8304a571d5401c309b5a7263f`. Request to close game issued; no installation yet. Installed destination must use ` [Codex].pack` per catalog. No remote publication permitted by current session restriction.

3 December: user requested installation. Installed test.8 under the catalog name with matching hash; verified test.7 backup and receipt at `D:/ChatGPT/TWW3/backups/form-preview-test8-install-20261202-210948-UTC/`. No game or mod-manager process found, no duplicate legacy filename, no game launch. Engine inspection remains pending.
