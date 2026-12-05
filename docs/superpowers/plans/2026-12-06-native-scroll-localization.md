# Test.31: native scroll transport, real ticker and localized controlled UI

User confirms test.30 still starts at the beginning, while manual wheel, thumb and bottom arrow all work. User also shows original English strategy instructions inside the system mediation seed and rejects English/raw-key controlled labels.

## Evidence and design

- Installed test.30 was confirmed in script_log_061226_0056.txt, with no SCROLL exception. Simulated native arrow clicks/property writes are therefore not evidence of viewport movement.
- Installed ui3.pack `ui/dev_ui/custom_dev_ui/twitch_test.twui.xml` implements a Listview ContextCommandEvent with `self.ScrollToValue(999999,true)`. Reuse this proven native route with isolated UI events emitted by global UiMsg through common.call_context_command. Manual scrolling uses documented ScrollByValue.
- Actual packaged main.lua only ran ui.tick for pending_scroll/pending_moved. Native retries alone never reached the ticker. Extend that existing guard with ui.needs_scroll_tick; do not add another timer or change stock drag.
- Verify last-row geometry against list_clip after native dispatch. Bounded retries end in verified native success or the original final-page renderer. Do not equate transport success or slider user properties with a successful scroll.
- Separate controlled mediation display from private nomination/model instructions. Resolve controlled names through game localization, including saved auto-room rendering; retain raw keys and arbitrary player/model prose internally. Reject unknown technical labels as a display fallback.

## Work

- [x] RED/GREEN native command transport and exact native XML regression; old simulated clicks are silent no-ops in the regression.
- [x] RED packaged ticker regression runs the actual extracted main guard and checks its actual notify adapter; GREEN in the built package.
- [x] Geometry regression distinguishes a stationary viewport from updated slider properties and tests bounded final-page fallback.
- [x] Controlled label module, mediation source/display separation and saved-room rendering regressions.
- [x] Initial full package verification: 34 Lua suites, 16 packaged Lua modules, XML/geometry, 739 colours, Node layout.
- [x] Resolve final localization review findings; final build/check. Reviewer confirmed original scheduler omission and a localization issue hiding amendment text. Both fixed and independently rechecked; no actionable P1/P2 remains.
- [x] Local commit/unique annotated test.31 tag with SHA-256, closed-process installation with verified test.30 backup.

Final full check: 34 suites, 16 packaged Lua modules, XML/geometry/739 colours and Node layout pass. SHA-256: 79d698fb00e17cf6a66b2ba003c122d8b3b4cd27584026770ef2ff473a4881c8.

Installed on 6 December (Moscow), source c24a2d7/tag talkhammer-diplomacy-expansion-v0.1.0-test.31. Installed hash matches above; test.30 backup hash b5e7084991355d3201be0ebc14fa415ae5623c910752904a7bdd6bb85338bc77 matches before replacement. Backup and JSON receipt: D:/ChatGPT/TWW3/backups/talkhammer-diplomacy-expansion-before-test31-install-20261205-222154-UTC/. No active game/managers or duplicate unmarked pack; no save/profile writes or launch.

No game launch, save/profile edits or remote publication. Real game behavior remains a campaign verification limit.

References: installed native XML above; [CA common interface](https://chadvandy.github.io/tw_modding_resources/WH3/campaign/common.html), [CA context commands](https://chadvandy.github.io/tw_modding_resources/WH3/cco/documentation.html).
