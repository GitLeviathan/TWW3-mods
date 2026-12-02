# General selected-form scene loading

**Goal:** Replace the character-dependent fallback for every resolved form with a selected-unit private scene, rather than adding another small list of exceptions.

**Evidence:** With installed test.8, CUA found Kairos, Yuan Bo, Tehenhauin and Aislinn blank. The same fresh log reports direct loader success for them without scene initialization. Durthu and Greasus use old lord-selection scenes and render clipped. Only eight units currently enter the new scene path. Audit of1432 manifest entries found1378 correctly matching animation headers,52 wrong-rig clips and2 missing clips.

**Constraints:** No campaign/equip/save actions; keep game open during investigation. Preserve original full-body compound scenes, existing eight explicit settings and proven Scarb/Tyrion scenes. Validate the real clip-header rig, not its directory. Unknown/unresolved animations must not fall through to a loader known to display blank. Source/installed names follow the Codex catalog. Prior no-publication restriction persists.

- [x] Add failing package checks for observed blank forms and all generic scene routes.
- [x] Generate private scenes for resolved single-model forms. Keep configured clips when header-compatible; replace prop/wrong-rig or missing clips using a deterministic matching body-stand clip. Retain proven fullbody compound scenes. Record rejected inputs explicitly.
- [x] Update generic verification and Lua expectations; verify selected-unit contexts, rotation, unchanged controls, truthful unsupported handling, body-header compatibility and stable known-working scenes. Independent ESF parse and review.
- [x] Build/tag next test release and install while game closed, with verified backup.
- [ ] Inspect observed failures and previous regressions in engine before claiming success. Resolve remaining69 unavailable records.

Camera sizing uses existing manifest data and explicit overrides; visibility correction does not claim per-form framing/materials perfect. Generic mounted/compound assets remain a review risk and must be reported honestly if unresolved.

Review found DB rigs can describe mounts/platforms, not the effective mesh (Nagash dummy01 vs humanoid01p, mounted Gunnery Wight/Fleet Admiral crab01 vs humanoid01). Literal regressions failed before the fix. Resolve effective unattached geometry via VMD/WSModel and RMV2 header; require a single rig, ignore attached props, fail closed with diagnostic reasons. All generated animation headers now match effective body headers. 1362 private previews, one native compound, 69 explicit exclusions. Original96 scenes and Glottkin layout unchanged. Independent ESF validation of16344 scenes, five preview checks and three bridge tests pass. No graphics-engine success claim.

Repeat review: no blockers; eight unique missing refs also absent from other local archives. Test9 source04450ee/tag changeling-form-preview-v0.1.0-test.9; SHA256 367a08994a3f130a9d0cab991622bbd249810ec1ce582bfcd3535bbfc9c64f5d. Installed suffixed Codex filename after no game/mod-manager processes found; test8 backup and receipt at D:/ChatGPT/TWW3/backups/form-preview-test9-install-20261202-221158-UTC/. Installed and backup hashes verified. No legacy duplicate, launch or remote push.
