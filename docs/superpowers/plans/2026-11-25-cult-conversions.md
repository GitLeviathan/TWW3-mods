# Cult conversions implementation plan

> **For agentic workers:** Use superpowers:executing-plans to implement task-by-task.

**Goal:** Separate profitable symbiotic-to-parasitic income conversions into a selectable tab.
**Architecture:** Consume existing native upgrade candidates and quotes. Add a conversion result group retaining every alternative, reuse queue validation and selection by slot.
**Tech Stack:** Lua 5.1, generated TWUI XML, Node pack builder.
**Spec:** ../specs/2026-11-25-cult-conversion-design.md (approved by user).

## Global constraints
- Same or higher tier only; no demolition or invented intermediate steps.
- Positive income gain only, native availability and costs.
- Do not install. Remote publication still awaits explicit authorization from prior auto-review.

## Review focus
- Multiple alternatives in one slot: select only one, page selection keeps first.
- Unprofitable, lower-tier, reverse-branch and build/remove jobs: exclude.
- Filter and reversed order must preserve alternatives.
- Existing ordinary gold recommendations must remain unchanged.
- Native validation must still guard conversion queue execution.

## Task 1: calculation and ranking
Files: management.lua, management.test.lua.
- [x] Add failing tests for all allowed alternatives, income before/after, exclusions, filters and reverse sorting.
- [x] Add management.income(site, current, level); add result.conversion retaining each valid upgrade; sort by payback.
- [x] Run management.test.lua under Lua 5.1; expect PASS.

## Task 2: panel and selection
Files: campaign.lua, campaign.test.lua, build.mjs, README.md.
- [x] Add failing campaign tests for conversion rows, alternative replacement, page choice, filters, sorting and queue acceptance.
- [x] Add conversion tab, current-tier/effect/cost filters, compact current-to-target labels, tooltip with names, income comparison, and alternative-aware page selection.
- [x] Run both Lua tests; build and parse packed XML; expect PASS.
- [x] Review diff independently, address important findings, then local commit and test.10 tag with SHA256. Keep package local and installation deferred.

## Execution record

Baseline: both Lua 5.1 suites pass. Working in existing checkout on feature/group-agreements; unrelated work is active in other mod directories. Limit all edits and staging to cult-management and these design/plan files, without switching branches or modifying unrelated files.

Final independent review found two important edge cases. Both reproduced RED and passed GREEN after fixes: fractional gain now stays precise for eligibility, filtering and payback; page toggle now consistently uses slot occupancy even if the selected alternative is on another page. Both complete Lua suites pass after fixes. Packed XML parses, all seven top controls fit without overlaps, and all 47 button layouts retain distinct state textures. No deferred review findings. Manual in-game verification remains outstanding; installation is deferred by user request.
