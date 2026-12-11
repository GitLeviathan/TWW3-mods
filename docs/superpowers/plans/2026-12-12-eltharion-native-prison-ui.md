# Eltharion Native Prison UI Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace test.1's standalone launcher with a collection section inside Athel Tamarha; deliver test.2.
**Architecture:** Mount two-tab navigation and the existing catalog as children of `dungeon_of_athel_tamarha`, using the verified parent parameter of `core:get_or_create_component`. Switch native content visibility; retain native background, callbacks and close button. No replacement native layout or third-party dependency.
**Tech Stack:** Lua 5.1, UIComponents, Node PFH5/TWUI builder, Python/Lupa.
**Spec:** docs/superpowers/specs/2026-12-11-eltharion-eternal-prison-design.md plus the user's explicit 12 December UI correction.

## Global Constraints

- Open via normal Athel Tamarha entry. No independent campaign HUD button/window.
- Sections: «Атель Тамара» and «Легендарные узники».
- Hide only `centre_holder`, `out_ring_mask`, `outer_ring_content_holder` for collection; restore each original visibility. Keep `movie_holder`, `button_close`, `button_info_holder`.
- Native close/Escape closes both sections. Reopen/recreated host must not retain stale UICs or leave original content hidden.
- Preserve state v1, chamber costs, capture/protection logic and TODO.
- Place content relative to native host bounds (vanilla reference 1600×900), not the campaign screen.
- Test.2 keeps installed filename. Back up installed test.1, check processes and verify SHA-256 before replacing it.

## Approaches

Standalone launcher was rejected. Full native TWUI replacement introduces unnecessary conflicts. Runtime child sections satisfy the explicit request while preserving vanilla callbacks; chosen as an implementation detail.

Less Forgetful Eltharion (WH2, Workshop 2106136967) confirms an extra menu entered within Athel Tamarha; an added native tab in WH3 was not verified. API and host names were checked against this installation's lib_core.lua and dungeon_of_athel_tamarha.twui.xml.

## Review Focus

- Missing/hidden host creates no campaign-root UI and accepts no mutations.
- Recreated host gets fresh children once; no stale UIC calls.
- Switching back/closing restores initially hidden as well as visible native groups.
- Native UI refresh cannot cover the collection or duplicate purchases/components.
- Existing saves retain collection and chambers without a HUD opener.

### Task 1: Host lifecycle and section navigation

**Files:** `eltharion-eternal-prison/ui.lua`, `native-ui.test.lua`, `campaign.test.lua`.
**Interfaces:** `ui.new(...)` unchanged; returned object adds mount/sync/detach and section state. `install()` registers native panel/click events and a lifecycle watcher; no launcher.

- [x] Run failing strict-tree tests: native parenting, two sections, restoration, close/reopen/rebuild and existing actions.
- [x] Implement host lifecycle, positive deferred initialization and host-relative placement.
- [x] Run relevant Lua suites.

### Task 2: Package and delivery

**Files:** `build.mjs`, `build.test.mjs`, `verify.py`, `campaign.lua`, `README.md`, `RESEARCH.md`, `BUILD-NOTES.md`.
**Interfaces:** Embedded panel has no own close button; `tabs.twui.xml` replaces `open.twui.xml`; save schema remains v1.

- [x] Run failing package checks for absent HUD opener, labelled sections, valid IDs/GUIDs and native-close preservation.
- [x] Generate embedded page and active/selected tab art; bump test.2; document findings and game test steps.
- [x] Build/test and obtain independent read-only review; fix material issues and re-test.
- [ ] Commit/tag with SHA; publish approved branch/tag; export and install if game/managers are closed, with backup/hash verification.

## Execution

User explicitly requested this UI correction. Execute inline in the existing isolated worktree. Actual game rendering remains a manual check.

## Verification record

- RED: strict native-tree test rejected the old root-level launcher before UI changes.
- GREEN: native parenting, original visibility, close/reopen, full host and own-page rebuild, existing purchase/transfer behavior.
- Review identified quick reopen without close notification, cached leaf UICs, visibility snapshot identity and 1280×720 overlap. Added regression cases and fixed all four; compact and full page bounds are validated in actual packaged XML.
- Fix verification identified resize-while-closed reusing a retained page with the wrong dimensions. The actual existing page dimensions are now checked before reuse; both compact-to-full and full-to-compact closed-window cases pass.
- Final checks: 4 Lua 5.1 suites, Node package/catalog/action checks and 3 XML/GUID/page-bounds validations PASS; 112 legendary lords and 25 races. Actual in-game rendering and Escape remain unverified.
- Implementation choices: runtime child components preserve native callbacks; resize swaps only our page and returns to native view; saved collection is unchanged. No new framework dependency or third-party source files.
