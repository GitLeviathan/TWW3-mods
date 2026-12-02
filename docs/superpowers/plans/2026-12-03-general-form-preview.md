# General selected-form scene loading

**Goal:** Replace the character-dependent fallback for every resolved form with a selected-unit private scene, rather than adding another small list of exceptions.

**Evidence:** With installed test.8, CUA found Kairos, Yuan Bo, Tehenhauin and Aislinn blank. The same fresh log reports direct loader success for them without scene initialization. Durthu and Greasus use old lord-selection scenes and render clipped. Only eight units currently enter the new scene path. Audit of1432 manifest entries found1378 correctly matching animation headers,52 wrong-rig clips and2 missing clips.

**Constraints:** No campaign/equip/save actions; keep game open during investigation. Preserve original full-body compound scenes, existing eight explicit settings and proven Scarb/Tyrion scenes. Validate the real clip-header rig, not its directory. Unknown/unresolved animations must not fall through to a loader known to display blank. Source/installed names follow the Codex catalog. Prior no-publication restriction persists.

- [x] Add failing package checks for observed blank forms and all generic scene routes.
- [x] Generate private scenes for resolved single-model forms. Keep configured clips when header-compatible; replace prop/wrong-rig or missing clips using a deterministic matching body-stand clip. Retain proven fullbody compound scenes. Record rejected inputs explicitly.
- [x] Update generic verification and Lua expectations; verify selected-unit contexts, rotation, unchanged controls, truthful unsupported handling, body-header compatibility and stable known-working scenes. Independent ESF parse and review.
- [ ] Build/tag next test release; install only when user closes game, with verified backup. Inspect observed failures and previous regressions in engine before claiming success.

Camera sizing uses existing manifest data and explicit overrides; visibility correction does not claim per-form framing/materials perfect. Generic mounted/compound assets remain a review risk and must be reported honestly if unresolved.

Review found DB rigs can describe mounts/platforms, not the effective mesh (Nagash dummy01 vs humanoid01p, mounted Gunnery Wight/Fleet Admiral crab01 vs humanoid01). Literal regressions failed before the fix. Resolve effective unattached geometry via VMD/WSModel and RMV2 header; require a single rig, ignore attached props, fail closed with diagnostic reasons. All generated animation headers now match effective body headers. 1362 private previews, one native compound, 69 explicit exclusions. Original96 scenes and Glottkin layout unchanged. Independent ESF validation of16344 scenes, five preview checks and three bridge tests pass. No graphics-engine success claim.
