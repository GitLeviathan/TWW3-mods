# Eltharion Eternal Prison Test Build Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a local test.1 package with a permanent legendary-lord collection, chamber purchases and a usable campaign panel.

**Architecture:** Keep the collection in versioned saved Lua data, independent of the native prison. Transfer only actual native prisoners using a private RELEASE action without vanilla rewards, then prevent their return with recruitment locks and long convalescence; reconcile recreated characters by subtype. Derive a legendary-lord catalog from installed game DB records and learn eligible modded lords encountered in the campaign.

**Tech Stack:** Lua 5.1, Node.js PFH5/TWUI/DB generation, Python/Lupa verification.

**Spec:** docs/superpowers/specs/2026-12-11-eltharion-eternal-prison-design.md (approved for a test build in chat).

## Global Constraints

- Only legendary lords; exclude all heroes, generic lords and Eltharion himself.
- One free chamber; chamber n costs 500 × (n − 1); unlimited purchases, no upkeep.
- Keep captured lords after faction destruction and saves; block recruitment and respawns.
- Race effects interpolate between first/full endpoints; full completion additionally grants a special reward. Test.1 provides calculation infrastructure but no unapproved gameplay bonuses.
- Recruitment of prisoners and acquisition of lords defeated before capture remain TODO.
- Initial test targets single-player human Yvresse, including existing saves; no installation or save modification is needed to deliver the package.
- Build artifact remains local; installed naming convention is `eltharion_eternal_prison [Codex].pack`.

## Review Focus

- Native release failure must keep the original prisoner and must not grant an unearned collection entry.
- A recreated lord with a different CQI must remain captured by stable subtype identity.
- Buying with insufficient funds, stale double clicks and invalid save state must not create free chambers.
- Destruction/revival of a faction must not remove collection progress or disable protection.
- Catalog refresh and special generic unique characters must not falsely complete a race or include heroes.

### Task 1: Collection state and price/progress rules

**Files:** `eltharion-eternal-prison/collection.lua`, `collection.test.lua`, `verify.py`.

**Interfaces:** `collection.new(saved) -> state`; `collection.buy(state, treasury, debit) -> ok, reason`; `collection.capture(state, record) -> ok, reason`; `collection.progress(state, catalog, race) -> captured, total, complete`; `collection.interpolate(k,N,first,last) -> number`.

- [ ] Write and run failing behavior tests for free first chamber, prices, insufficient funds, duplicate/full capture, persistence and interpolation boundaries including N=1.
- [ ] Implement versioned validated state, transaction rules and independent roster progress.
- [ ] Run Lua 5.1 tests; commit task sources with plan/spec.

### Task 2: Native transfer and persistent protection

**Files:** `eltharion-eternal-prison/adapter.lua`, `adapter.test.lua`, `campaign.lua`.

**Interfaces:** `adapter.new(cm, core, collection, state, catalog) -> controller`; `controller.transfer(subtype)`, `controller.reconcile()`, `controller.scan_catalog()`; only real eligible native prisoners may transfer.

- [ ] Write and run failing tests against narrow engine-boundary fixtures for confirmed/failed RELEASE, faction destruction, CQI replacement, respawn, recruitment-lock calls, wounded-state maintenance and excluded character types.
- [ ] Implement the private action transfer with pending state and confirmation, event protection, versioned saves and diagnostics. Keep native lists fresh; never permanently kill a prisoner.
- [ ] Run complete new mod Lua suites and commit task sources.

### Task 3: Campaign catalog panel and reproducible package

**Files:** `eltharion-eternal-prison/build.mjs`, `ui.lua`, `ui.test.lua`, `README.md`; `.gitignore`; `mod-tools/local-mod-names.json`.

**Interfaces:** Build produces `eltharion_eternal_prison.pack`, a private RELEASE DB record, composed campaign Lua, portrait catalog and custom TWUI panel. UI consumes collection/controller; it does not mutate engine state outside player-turn actions.

- [ ] Write and run failing packaged checks for Lua compilation, XML structure/assets, exact RELEASE row, LL-only catalog and UI purchase/transfer behavior.
- [ ] Build installed-data catalog and panel: race filter, all/captured/native-prisoner tabs, paginated portraits, selected lord details, transfer and buy controls. Use the existing native-styled component pattern without replacing another mod's layout.
- [ ] Run all new suites and package checks plus baseline bridge tests; independent code review; fix material findings and re-run affected checks.
- [ ] Document manual in-game test path, untested engine assumptions and TODO; create a unique test.1 commit/tag with SHA-256; deliver local package. Apply repository publication rules without altering unrelated changes.

## Execution record

The user explicitly authorized starting the test build. Execute inline without another approval round. The prototype's wound/lock behavior is experimental until verified in the game; automated engine fixtures do not prove actual campaign behavior.
