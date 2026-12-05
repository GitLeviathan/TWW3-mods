# Test.30: restore stock drag, bottom suzerain action, latest-message defaults

User explicitly requests returning the suzerain button to the bottom actions, removing our drag modification entirely in favor of stock TalkHammer, and opening/refreshing at the newest message. No clarification is needed to implement those requirements.

- [x] Bottom row: members; draft/amendment; consent; suzerain order; accept/confirm; cancel; send. Keep existing execution and consent protections.
- [x] Remove side drag hitboxes, hover listeners and apply_drag override. Preserve the stock function and setting unchanged.
- [x] Show native host before callbacks; never reset Value to zero; follow the endpoint on content updates and three bounded deferred ticks, including engine resets. Thumb dragging and hidden selectors cancel deferred work. Legacy history selects the final page.
- [x] RED/GREEN regression for preserving stock apply_drag and engine reset handling; native stub ignores clicks while hidden. Updated actual controller/renderer and geometry checks pass.
- [x] Full pack: 31 Lua suites, 15 compiled packaged modules, XML/geometry, 739 colours, Node layout.
- [ ] Independent review, local source commit/annotated tag, verified closed-process installation with test.28 backup. Include test.29 callback fix; no save/profile writes, game launch or remote publication.

SHA-256: b5e7084991355d3201be0ebc14fa415ae5623c910752904a7bdd6bb85338bc77. Native engine behavior and real font fit still need campaign confirmation. API reference consulted: https://chadvandy.github.io/tw_modding_resources/WH3/campaign/uicomponent.html (Creative Assembly API documentation mirror: Layout, SetProperty, SimulateLClick). Native callback names and stepSize come from the installed ui3.pack listview template.

Independent read-only review found no actionable P1/P2. Reviewer independently reran the Node layout test and three focused Lua suites; all pass. Native disabled-arrow/callback behavior is an explicit game verification limit.
