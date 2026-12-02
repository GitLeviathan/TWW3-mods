# Correct direct viewport placement

**Goal:** Align both forms of the engine-created viewport with the visible form-preview holder; verify the user's clipping symptom in game after installation.

**Evidence:** User showed the actual 2560×1440 game window on 2 December. Selected Ungrim reskin renders at the right edge, clipped; this is not a universally missing model. Current script_log_021226_2153.txt records direct viewports at 1329,328, size470×510. Existing code aligns only wrapper returns. Native lib_help_pages.lua in data_script.pack demonstrates disabling docking before MoveTo.

**Architecture:** Keep existing model manifests, scene paths and camera configuration unchanged. Remove the return-shape condition from alignment; disable inherited equipment docking before absolute positioning. Log holder and viewport geometry together. This corrects a reproduced placement defect; whether it is the entire cause of the visible clipping remains an in-game question.

## Steps and execution

- [x] Observe game screenshot and current logs; identify clipped visible model.
- [x] Add real Lua 5.1 regression for direct-return alignment. It failed before implementation.
- [x] Apply SetDockingPoint(0) then MoveTo(holder:Position()) to either returned component shape; assert docking cleared before MoveTo.
- [x] Rebuild; verify.py checks 1432 model layouts/132 native scenes, original controls, XML and package contents. test-preview.py passes wrapper/direct returns, selection, context and error cases.
- [x] Independent review: no actionable findings; visual result explicitly unverified.
- [x] Preserve source as local commit and unique test.6 tag with package SHA-256.
- [x] After user closes the game, back up installed test.5, install test.6 and compare hashes.
- [ ] Reopen the preview and verify visible centring/clipping. Inspect holder and viewport positions if clipping remains.

**Package:** b62edb1e5650c5c5a61e760e2144323f76ceb0db82e25f04f1aadadc0a0674ab.

**Scope:** Only changeling-form-preview and its documentation. Concurrent cult-management edits, bridge README and old user plans are preserved. No game launch, save modifications or remote publication performed. Existing prior restriction on remote publication remains in effect.

Installation: user explicitly requested copying to game. Elevated process checks confirmed game and manager closed; test.5 backup verified under backups/form-preview-test6-install-20261202-193052-UTC. Installed test.6 SHA-256 matches the release tag. Receipt saved beside backup. In-game positioning remains unverified.
