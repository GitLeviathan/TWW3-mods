# Cult map two-mode correction

**Request:** Keep only existing-cult and absent-cult views; leave the accepted artwork intact. Existing blue icons must disappear in the absent view, and gray icons must mark unculted settlements.

**Evidence:** The user's three screenshots show that test.4 successfully switches smoke and count badges but leaves native blue artwork. Log2223 confirms mode changes and missing=27. The last save has572 regions,542 managers for the player, and30 regions without that manager; the earlier eligibility filter omits ruins. Native `CampaignCityInfoBar` owns the native icon visibility/state. Stock `character_details_panel_dae_gifts.twui.xml` demonstrates `ContextOpacitySetter` with boolean predicates and `all_states`, preserving native state handling.

## Changes and checks

- Replace only native icon visibility control with all-state opacity; keep working smoke/badge notifications and native hierarchy/artwork.
- Remove all-mode code and clip artwork. Migrate saved all-mode to existing cults.
- Publish absence from actual cult inventory without unrelated ownership/ruin eligibility restrictions.
- Lua regression covers two-state cycling, migration, absent ruins and retained cults; packed-layout regression fails without opacity/all_states and without removal of the all-mode.
- Run Lua/layout checks and a fresh-context review before commit/tag and installation with backups.

Live game rendering is not established by the Lua/XML checks. Verify that native opacity stays hidden after mode changes and that gray markers appear in actual unculted regions.

## Release

Lua 5.1 regression and packed-layout verification passed; independent review found no blockers. Installed tracker test.5 after verifying the game and launcher were closed. Source and installed SHA-256: e8f4c7da9a7ea98f28baaad4fac63d8b8bfbb0089cf4745171be688984768320. Previous test.4 preserved in backups/changeling-cult-management/tracker-before-test.5-4FA6F20CF7A2.pack. Management test.29 unchanged. In-game rendering still requires the user's smoke test.

