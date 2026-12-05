# Income rendering failure and clipped row buttons

Evidence: script_log_051226_1937.txt reports CULT_MANAGEMENT callback failure at packed script line825, exactly the `job.payback < math.huge` expression. The first partially rendered income row in the screenshot is consistent with stopping there. A campaign regression with math.huge removed reproduces the same comparison error.

Fix: render finite payback by positive gain and numeric payback, without math.huge. Ranking uses 1/0 as the numeric no-payback sentinel, retaining sort/filter semantics in the reduced game math library. Both full calculation and campaign tests now deliberately omit math.huge.

Layout: pick buttons return to34px instead of24px. Use four89px rows per lane spaced90px; both gains, cost and button have separate vertical ranges. Last row ends553 before footer566. Increase building/province area to60px and add counts to lane headings. Preserve independent pages and shared selection.

Spread question: native Symbiont and Parasite use different buildings (Birdhouse versus Hooligan hut). Different counts are possible because each branch has its own available jobs; actual reason for screenshot's page-count difference is not proven from the screenshot. Add one bounded scan summary logging new/existing recommendations separately per branch. No candidate eligibility changes in this patch.

Validation: reduced-math regression RED→GREEN; all three Lua5.1 suites pass; independent review found no issues. Verify packed XML layout and software preview, then commit/tag test.17. In-game verification remains separate. No UI automation.
