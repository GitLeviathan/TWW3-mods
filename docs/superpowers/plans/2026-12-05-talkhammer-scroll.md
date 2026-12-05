# TalkHammer message scrolling and side-only dragging

**Goal:** User requests normal message scrolling and window movement only from the side borders, referring to the cult manager as a UI reference. Keep test.24 mediation behavior.

**Evidence:** Current TalkHammer th_body is noninteractive, native ui.scroll jumps whole-message pages, th_handle/track are noninteractive and only display position. ui.apply_drag enables the entire frame. Existing cult management uses a native movable window and themed controls; its current source/installed pack has paged lists rather than a wheel implementation. Cult tracker dropdown and existing gift picker use the game's native list/vertical slider callbacks. Reuse those native controls rather than invent wheel events.

**Design:** Add a native clipped listview in the existing message rectangle, with wrap/height measured for each complete history entry. Retain all lines and full long messages, native wheel/thumb/arrow handling. Reuse rows for live updates; preserve scroll position while reading and follow the bottom only when already there or entering a different conversation. Keep original history identity for thinking updates. Keep the existing single-body renderer as fallback if initialization fails. Side strips report hover; enable native frame movement only over a strip or while a drag is already active. Existing frame move listener retains clamping and saved position. Buttons, personal input, group input and mediation retain their behavior.

**Files:** conversation-scroll.lua/test, conversation-scroll-layout.mjs/test, build.mjs, group-panel.lua (explicit room context), verify.py, README/context.

**Steps:**

1. [x] Add failing Lua regressions for full long-message rendering, native row sizing, unchanged history, conversation switching, bottom-follow versus reading position, repeated updates and side-drag gating. Add Node geometry/layout regressions for native clipping/slider callbacks and nonoverlapping border strips.
2. [x] Implement focused runtime/layout modules and package hooks. Verify against shipped native Listview/VSlider/List and text component contracts. Run targeted tests.
3. [x] Full package build/checks, independent review, test.25 local source commit and annotated tag with SHA-256. Install using canonical [Codex] filename after closed-process check and backup, consistent with authorized session workflow.

**Constraints:** Preserve unrelated bridge README/old plans and cult code. No save mutation, game launch, remote publication or profile changes. A real game check is needed for native wheel/thumb and pointer timing.

**Review focus:** modal overlays/gift picker must not scroll underlying messages; unchanged history must not jump to bottom; new context must not inherit another conversation's position; long single message must not be clipped; /ui drag off and movement outside border must work.

## Verification and review

- Baseline:25 Lua suites passed. RED tests first showed missing runtime/layout modules; targeted regressions subsequently reproduced deferred slider max, fallback recursion, missing legacy controls and partial native tree overlay. Fixes passed individually.
- Native contracts checked against shipped data_script.pack/ui3.pack and stock TalkHammer UI. [CA-generated UIComponent documentation](https://chadvandy.github.io/tw_modding_resources/WH3/campaign/uicomponent.html) confirms TextDimensions, Layout, property access, IsDragged/IsMouseOverChildren and native movement APIs. List slider properties/callback names come from shipped listview.twui.xml.
- Deferred layout follows on the next UI tick only if the reader has not moved. Fallback uses captured original render directly, restores its arrows/track, hides incomplete overlays and skips stale-root pointers. Border gating remains independent of list initialization.
- Independent review/fix pass: no outstanding actionable findings; reviewer reran updated Lua regression suite. Final package checks pass26 Lua suites,15 packaged Lua chunks, XML/button geometry and739 palette rows, plus Node native-list/border-layout test. JS syntax and scoped git diff --check pass.
- SHA-256 test.25:7a97135c2c4c1518a155aba16e158424ccb2207b4c1fe626b59a0419a1814eb5. Real wheel/thumb and pointer timing remain to be checked in game.
- Source commit3be4b64 and annotated local tag talkhammer-diplomacy-expansion-v0.1.0-test.25. Installed5 December20:15 UTC after elevated closed-process checks; source/installed hashes match. Verified backup test.24 and receipt: D:/ChatGPT/TWW3/backups/talkhammer-diplomacy-expansion-before-test25-install-20261205-201534-UTC/. No duplicate/profile/save changes, game launch or remote publication.
- Post-install Node fixture initially depended on the previous installed expansion layout; reproduced its already-installed assertion, changed fixture to the stable True Changeling base input and reran successfully. Package/runtime unchanged.
- Screenshot follow-up:test.26 increases message font12/body_12 to16/body_16. This is a layout-only readability correction; row sizing remains native. Rebuilt and verified all26 Lua suites, Node layout,15 packaged chunks/XML/geometry/739colours and packed font attributes. Source099e6ec, tag talkhammer-diplomacy-expansion-v0.1.0-test.26, SHA-25657bd004ed959d351efad9aa9bf28a5e4d009b0bacd0580ab5ae0f383c9cc7bf8. Installed after closed-process checks, verified backup/receipt in backups/talkhammer-diplomacy-expansion-before-test26-install-20261205-203124-UTC. Actual readability awaits user game check.
