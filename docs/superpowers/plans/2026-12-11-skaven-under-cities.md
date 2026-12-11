# Skaven Under-Cities Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans for the manager and integration; independent tracker work may use superpowers:dispatching-parallel-agents. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build and install two independent Skaven under-city mods with management, presets, resource forecasts, discovery information and map tracking for every clan.

**Architecture:** Keep Lua 5.1 and Node PFH5 builders. A shared, packaged `undercity` module identifies the current Skaven faction, owned under-city slot sets and eligible expansion targets. The manager owns resource forecasts, verified native construction and its UI; both trackers package identical compatible settlement/province XML.

**Tech Stack:** Lua 5.1 (Lupa runner), Node.js, stock CCO and TWUI XML, installed campaign DB.

**Spec:** `docs/superpowers/specs/2026-12-11-skaven-under-cities-design.md` (approved by user on 11 December 2026).

## Global Constraints

- Every Skaven clan, local player's own cities only; culture `wh2_main_skv_skaven`.
- Separate `skaven_undercity_management [Codex].pack` and `skaven_undercity_tracker [Codex].pack`; no third runtime dependency.
- Preserve stock construction, faction restrictions, balance, fog and special project scripts.
- Four fixed preset positions; do not overwrite occupied slots or the unique laboratory.
- Unknown forecasts remain unknown; automatic construction fails closed for critical missing data.
- Normal/unique/Scruten startpos under-cities included; UNDEREMPIRE_ENDGAME excluded.
- Each released build has a source commit, annotated unique `-test.N` tag and SHA-256, pushed to origin. Packs remain local.
- User explicitly authorized implementation and installation; no additional plan approval required.

## Review Focus

- Two upgrades to one city must combine discovery changes and food costs; conflicting slot jobs cannot both submit.
- Native CCO changes, malformed nil values or partial queue acceptance must show an accurate result and stop stale commands.
- Percentage income and upkeep must use different accounting from the Changeling's host income bonus.
- A zero local spread chance with a positive global bonus must not be described as impossible.
- Load order between both trackers must not remove one race's UI; scripts must not reveal foreign hidden cities.

### Task 1: Shared game rules and verified catalog

**Files:** Create `skaven-undercity-common/undercity.lua`, `catalog.mjs`, `catalog.lua`, `rules.test.lua`, `catalog.test.mjs`, `run-tests.py`.

**Interfaces:** `undercity.player()` returns the local Skaven faction or nil; `undercity.is_city(manager)` checks owned supported slot sets/templates; `undercity.targets(region,faction_key)` returns eligible region interfaces in stock order. Generated catalog has `builds[level]` with chain, tier, gold/share/upkeep, food, warp, spread, discovery, label/icon, project flag; starter levels are ordered separately.

- [ ] Write literal tests for different clans, supported/special/endgame slots and eligibility (ruins, own region, other clan, occupied foreign slot).
- [ ] Run `python run-tests.py skaven-undercity-common/rules.test.lua`: expected missing module RED.
- [ ] Implement shared rules; generate catalog from installed DB using existing decoder and the existing schema path (do not copy proprietary assets into git).
- [ ] Test literal DB-derived examples: crafting income 200/400, food -1/-2, warp 20/40; mine spread 5/10, upkeep 50/100; unique lab protected, special projects marked. Run both suites GREEN.
- [ ] Commit task sources and ledger result.

### Task 2: Complete manager

**Files:** Create `skaven-undercity-management/{management.lua,native.lua,campaign.lua,build.mjs,management.test.lua,native.test.lua,campaign.test.lua,README.md}` and reuse/extract building primitives into `mod-tools/twui.mjs` as needed.

**Interfaces:** `management.delta(site,current,target)` produces separate gold/food/warp/upkeep/discovery/spread changes; `rank(jobs,sites,builds,tab,filter,reverse,conversion)` returns matching jobs. `management.preset(jobs,site,levels,builds)` returns a fixed-slot plan or reason. `management.forecast(jobs,sites,builds,balances,automatic)` aggregates changes and warnings and rejects unsafe automation. `native.scan(faction)` returns `{jobs,sites}`; `validate(job)` rechecks identity/quote/buildability; `issue(job)` and `queued(job)` use stock CCO.

- [ ] Write tests for income share versus fixed income, upkeep, multi-resource deltas, damaged/unknown data, category ranking/filtering, conversion availability, 5 tiers, no duplicate slot selection and cumulative forecast.
- [ ] Run the tests RED, then implement pure management logic and verify GREEN.
- [ ] Write native boundary tests for normal/lab/startpos slots, CCO construction quotes, upgrade chain discovery, busy/dismantling slots, changed manager/current level/price and partial acceptance. Run RED.
- [ ] Adapt the proven native adapter to shared ownership rules; read stock discovery and resource balance contexts defensively. Verify GREEN.
- [ ] Write campaign harness tests covering all tabs, page/selection/filter persistence, review then submit, preset missing positions/manual/offer/auto/save/load, events and project exclusion from bulk selection. Run RED.
- [ ] Implement UI/campaign with familiar layout, Skaven categories and a separate manually selected project group. Builder packages Lua, TWUI and stock icons; test packed syntax and references and verify campaign GREEN.
- [ ] Commit task sources and ledger result.

### Task 3: Tracker and compatible shared layout

**Files:** Create `skaven-undercity-tracker/{tracker.lua,tracker.test.lua,build.mjs,README.md}` and needed XML definitions; modify `changeling-cult-tracker/build.mjs`; create `mod-tools/foreign-tracker-layout.mjs` and integration layout test.

**Interfaces:** Tracker consumes `undercity` functions from Task 1 and publishes uniquely prefixed ScriptObject values for region/province counts, tooltips, missing state, map mode and revision. Shared builder exports compatible stock layout rendering used by both tracker pack builds.

- [ ] Write tracker tests for every clan, supported slot sets, other races, duplicate targets, present/missing save/load, zero local/global bonus, refresh events and standalone button positioning. Run RED.
- [ ] Implement tracker with common target rules and local ownership; verify GREEN.
- [ ] Write packed layout regression that requires identical combined city/province XML in both packs, race-gated markers at both zooms, distinct GUIDs and preserved native callbacks. Run RED.
- [ ] Implement composable shared layout builder and both package builders, verify existing Changeling tests plus new layout suite GREEN.
- [ ] Commit task sources and ledger result.

### Task 4: Review, release and installation

**Files:** Modify `mod-tools/local-mod-names.json`, `.gitignore`, spec status; create install/verify script under `skaven-undercity-common` if necessary.

**Interfaces:** Release script uses only explicit catalog-installed pack paths, verifies packed Lua/XML and SHA-256; reads launcher profile and updates the active profile to include the new mods without changing other order/composition. Installation backs up affected files/profile.

- [ ] Run shared, manager, tracker, packed-layout and original cult suites; expected no failures. Check every Lua chunk in actual packs loads under Lua 5.1.
- [ ] Fresh independent whole-change reviewer checks spec, native boundaries and integration; fix important findings with regression tests.
- [ ] Build all three changed packages, commit source, tag each build with change description and SHA-256, push branch and tags to origin.
- [ ] Detect game process. If closed, install verified packs and update existing launcher profile, backing up replaced tracker/profile. Never terminate the running game.
- [ ] Verify installed bytes/hashes and enabled mod entries. Report installed test versions and clearly distinguish offline checks from unperformed live-campaign checks.

## Execution record

Baseline: all four existing cult-manager Lua suites passed in the isolated checkout.
Execution method: native manager/integration, independent tracker domain may run in parallel under its own file ownership; one whole-change review before release.
