# Skaven manager redesign implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Deliver the approved manager redesign with both scopes and defensible money conversion recommendations.
**Architecture:** Keep native.lua as the authority for quoted actions. Extend pure management functions for grouping and comparison, and replace only the generated panel arrangement and campaign presentation/selection glue. Native execution, saved preset schema and tracker remain compatible.
**Tech Stack:** Lua 5.1, generated TWUI XML, Node pack builder, Python/Lupa verification.
**Spec:** ../specs/2026-12-12-skaven-manager-redesign.md

## Global Constraints
- All Skaven clans; no separate map; only native legal actions, no demolition/rebuild emulation.
- Section labels and 10/20/40 horizons are fixed by the approved design.
- Unknown recommendation data must remain explicit; protected buildings and manual projects retain safeguards.
- Install only in closed game after elevated process verification, backup and SHA-256 checks; user launches game.
- Commit, annotated -test.N tag containing SHA-256, push configured origin; packs remain local.

## Review Focus
- Different jobs for the same slot must replace each other, not sum; selection survives view/city changes.
- Unknown host income, damaged structures and non-gold resources must not fabricate a winning conversion.
- Zero targets can change during review/dispatch and must cancel demolition.
- Long translated titles, small control geometry and all UI transitions must remain usable without fragile string helpers.
- Large networks need independent city/list pagination, and destroyed selected cities must recover to All.

### Task 1: Pure grouping and comparison
Files: management.lua, management.test.lua, catalog.mjs, catalog.test.mjs.
Interfaces: management.income_groups(jobs,sites,builds,horizon,region,filter,reverse) -> groups with upgrade/replacement/reason; management.income_valid(selected,jobs,sites,builds) -> boolean. Catalog levels gain section metadata.
- [x] Add failing tests for profitable/unprofitable/unknown/resource/damaged conversions, construction intervals, horizon changes, per-slot grouping and exact native sections.
- [x] Implement conservative intervals, native job grouping and freshness check. Existing rank/preset/forecast remain compatible.
- [x] Run Lua management and Node catalog suites; record evidence.

### Task 2: Native panel and campaign presentation
Files: build.mjs, campaign.lua, campaign.test.lua, layout.test.py.
Interfaces: consume Task 1 groups, preserve selected native jobs; new actions for view, city scope, money mode, horizon, collapsed filters, details and queue.
- [x] Add failing campaign behavior checks for All-first scope, individual city filtering, persistent selection, conversion exclusivity, native section names, stale recommendations and explicit confirmation.
- [x] Generate panel with two views, paginated sidebar, native sections, paired income options, compact footer, details/queue views and relocated preset. Adapt campaign rendering and dispatch; retain fault-injection regression tests.
- [x] Run campaign tests, build, packed XML/Lua and geometry checks. Fix all failures.

### Task 3: Review, release and installation
Files: README.md, docs/talkhammer-project-context.md, PRODUCT.md, DESIGN.md (manager-scoped).
- [x] Run relevant complete mod suites and inspect generated layout preview at native dimensions; obtain fresh whole-change review and resolve important findings.
- [x] Build next unique test version, document true validation limits and test checklist.
- [x] Prepare the release source commit and annotated tag metadata; publish source/tag to existing origin and verify remote refs as the final release step.
- [x] Check elevated processes; if closed, back up installed pack and install with matching source/backup/installed hashes; otherwise retain ready build and request game closure.
