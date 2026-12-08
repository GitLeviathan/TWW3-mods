# Cult map notifications and button clarity

**Goal:** Repair the map-mode callback subscriptions and improve approved button visibility without changing their44×44 footprint.

**Evidence:** Current profile's69 selected packs plus292 data-pack headers have no competing city_info_bar/dropdown override. Installed tracker matches test.3. Native cross-context ScriptObject consumers (army_banner Khorne points and nemesis-crown resource bar/tooltips) subscribe to `ScriptObjectValueUpdated<key>`; generic consumers bind CcoScriptObject directly. Our settlement callbacks used generic notifications. Native building hammer/glow use brighten_t0 (1,1,0,0); disabled grayscale uses0.70 whereas full-bright grayscale uses1.00. Native medium frames are56px versus small38px; cult map glyph is40px versus the small26px glyph.

## Changes

- Key map-mode notifications and publish one keyed revision after all data updates. City/province labels and tooltips receive revision; map visibility also receives mode.
- Preserve revision names when transforming region badges into province badges.
- Use medium frames and the40px source rendered within the approved44px buttons. Keep glyph26px at(9,6); use full-bright color/gray shaders.
- Move manager glyph/hammer into ordinary child components. Native20px hammer/glow at(20,17), glow underneath, preserving native skin.
- Log ready/mode/refresh through native callable `out`, including missing count.

## Verification

- Regression failed for missing keyed events and callable-out logging before the repair.
- Regression also failed for dim map marker before full-bright grayscale.
- Check final tracker Lua, all four management suites, packed XML events, province isolation, factory/clip geometry and entry readback.
- Independent final review before version commits/tags. Install only with game and launchers closed, with backups and hash verification.

Engine map visibility/callback precedence and rendered brightness still require an in-game check; static checks must not be reported as a successful engine reproduction.

## Release verification

Tracker Lua regression, all four management Lua suites, packed tracker layout tests and manager opener hierarchy/brightness checks passed. Independent review found no blocker. With game and launchers closed, both canonical installed files were backed up, replaced and verified by SHA-256.

- Manager test.29: `b1f08c270f6e52fec93f1bac539eded77fe035ba4399570870a0c5fdeb574610`.
- Tracker test.4: `4fa6f20cf7a28c45adf28a62f72e9a1e9d0d4983565c49049379abc3f30f32f8`.
