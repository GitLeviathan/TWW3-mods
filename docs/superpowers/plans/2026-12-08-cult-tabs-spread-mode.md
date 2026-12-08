# Cult tabs and spread mode implementation plan

> **For agentic workers:** Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Rename Other to «Прочее» and fold demolition into Spread, freeing top navigation space.

**Architecture:** Keep existing internal spread/remove result groups, filters, sorting and queue validation. Replace the remove navigation button with a mode toggle in Spread's filter panels. Remember the selected Spread mode during the campaign session and label it both on the toggle and list status. Map markers are preview only, pending the user's choice.

**Tech Stack:** Lua 5.1 campaign UI, generated TWUI XML, existing native CCO queries.

**Spec:** User request dated 2026-12-08, points 1 and 2. Point 3 authorizes marker previews only.

## Constraints

- No changes to construction, same-branch rules or demolition eligibility.
- Preserve the shared selection queue across mode changes.
- Preserve separate filters and sort orders for improvement and demolition.
- Keep the panel's drag settings intact.
- Do not modify or install the tracker until a marker variant is chosen.

## Tasks

- [x] Add failing campaign coverage for mode switching, active tab, filter persistence and selection preservation.
- [x] Rename and resize Other; remove the top-level remove control; add the mode toggle in filter layouts.
- [x] Route Spread navigation through the remembered internal mode and retain existing safeguards.
- [x] Run all four Lua suites and build/inspect the packed layout; review and commit/tag the management build.
- [x] Prepare three native-icon previews with grayscale and strike-through treatments, without changing tracker source.

## Verification

Campaign regression failed at the missing mode control before implementation, then all four Lua suites passed. Independent review repeated the four suites. Software rendering of both packed filter modes shows no overlap; drag callbacks are unchanged. Test.27 pack SHA-256: `33eba66c0bb8ab7254248f55e55cb3f07aa05bcd53502f2b0f3942705f961531`.

Ruling: remember the Spread mode during the session and show it in the list status as well as filter toggle, so closing filters never hides the active operation. Keep empty filter panels available in demolition mode to allow switching back from every column.
