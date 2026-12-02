# Cult panel readability and production lists

Approved scope: improve existing presentation and split Grimoires into two independent lists ranked by production gained per turn, not construction cost. Both building branches participate. Shared queue, one alternative per slot, existing confirmation, filters and availability checks remain.

- [x] Add full-row highlighting, toolbar separation, readable price lines, compact filter spacing and a distinct right-side message/summary/action layout.
- [x] Verify supply production from installed db.pack: symbiotic 2/4/6; parasitic 3/6/9. Add supplies_output distinct from construction supplies.
- [x] Rank books and supplies separately; apply shared filters before candidate choice. Retain positive gains even when the other resource decreases.
- [x] Render two five-row lists, each with sorting, pagination and page selection, sharing existing slot-based selection.
- [x] Run Lua 5.1 calculation and campaign tests for production ordering, independent sorting, shared selection and filters.
- [x] Review independently, check packed XML and inspect a rendered layout preview, then commit/tag a local test build. Install only when game and launcher are closed; remote publication remains pending authorization from the earlier approval rejection.

Presentation decisions: show gold, cult resource cost and time in each compact price row, with full units in the tooltip; preserve the existing filter screen. The same work can appear in both lists and is charged only once. Sorting one list should not move the other list's page. No unrelated mod files may be staged.

Verification: both full Lua 5.1 suites pass; the production regression fails against the previous ranking implementation. Independent review identified overlapping filter reset/page selection and cross-list page resets; both fixed, page independence covered by a RED/GREEN regression. Packed XML controls verified within panel bounds without interactive overlaps in normal, dual-list and filter modes. Software-rendered preview inspected using test campaign state and native button textures; this is not an in-game screenshot. Actual game verification outstanding. Installation deferred because Warhammer3 is running.
