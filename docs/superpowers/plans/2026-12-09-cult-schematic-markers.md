# Cult schematic markers implementation plan

**Goal:** Show the accepted gray absent-cult marker on the strategic/global map as well as the normal map.

**Evidence:** The user confirmed both modes work at normal zoom in test.5. At schematic zoom blue icons disappear correctly, but absent-cult markers do not appear. Stock `city_info_bar.twui.xml` contains a separate `schematic_1_zoom/icons_list` for strategic icons; our gray marker exists only under the normal `icon_holder`.

**Architecture:** Keep the working normal marker and all native cult components intact. Insert a separately identified copy of the gray marker into the native schematic icon list. Let the native zoom container control its zoom visibility; both gray markers use the existing settlement context, published absence flag and keyed notifications.

**Files:** `changeling-cult-tracker/build.mjs` inserts the schematic reference and definition; `layout.test.ps1` verifies packed zoom placement, distinct GUIDs, and matching mode/status callbacks; Lua changes only the release log to test.6; README describes the added strategic marker.

- [x] Add a packed-layout regression requiring a gray marker in the schematic icon list; verify it fails against test.5.
- [x] Clone the marker with a unique id and GUIDs and append it to the strategic icon list without changing native children or normal placement.
- [x] Run Lua 5.1 and packed-layout regressions; inspect the diff and obtain independent review.
- [x] Preserve the installed pack, install test.6 when game/launcher are closed, verify SHA-256, commit and tag the release.

Review focus: no duplicate GUIDs; same absence/mode predicate at both zooms; preserve native foreign-slot child order and icon opacity; no province-list changes; actual zoom behavior remains a live-game check.

## Verification and release

The new packed-layout regression first failed against test.5 for the absent schematic marker. Lua 5.1 and packed-layout regressions pass. Comparing the packed city layout to test.5 confirms every pre-existing definition and hierarchy link is identical after removing the new schematic link. Independent read-only review found no blockers and verified clone references.

Installed test.6 with game and launcher closed; previous pack backed up. Source and installed SHA-256: fe8d4957d15c30aa09a27df2e104371d7e45db7da9fed2eda4e7a7b50dfe6f57. Management test.29 unchanged. Engine rendering remains to be checked in-game: both modes at both zooms, including switching zoom while missing mode is active.

