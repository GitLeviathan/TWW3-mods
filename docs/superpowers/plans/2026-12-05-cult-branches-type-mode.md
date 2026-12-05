# Native cult branches, bulk type changes and spread audit

User scope: strict native Symbiont/Parasite separation in improvement views; remove Replacement tab; provide bulk type changes; audit dismantle/spread recurrence.

Implementation decisions:
- Income, Grimoires and Spread use the existing two-lane layout. Left is Symbiont, right Parasite. Ordinary jobs may build in an empty slot or upgrade within the same branch; cross-branch higher-tier edges are also conversions and are excluded.
- Type change is a toolbar mode button, not a tab. It lists native same/higher-tier conversions by CURRENT branch: Symbiont→Parasite on left, reverse on right. Both directions and all native alternatives are available, even when a resource decreases. Shared selection still permits one job per slot and a single aggregate confirmation; no demolition/intermediate steps.
- Gold shows income delta and payback; Grimoires both signed production deltas; Spread the available neighbor count and existing occupancy. Sorting and paging are independent per lane, with sort direction retained per tab.
- Recheck actual targets for ordinary spread work before review and issue; dismantle still requires zero targets. Explicit type changes do not require useful neighbors.
- Count queued spread construction as occupied at region scope. Native occupied/dismantling slots remain unavailable for new work.

Audit evidence: installed DB validates all 18 economic levels and six production effect pairs. Native upgrade junctions include cross-branch higher-tier edges, so filtering only PossibleUpgradeOnlyConversionsList would not fix the problem. User's −4 grimoires/+3 supplies screenshot is a cross-branch growth III conversion leaked into ordinary work.

No remove→rebuild recurrence proven by logs reviewed on 5 December. The last log has two spread builds and fifteen removals in different regions. Fresh ranking already excludes zero-target construction. Reappearance after genuinely new eligible neighbors is expected; pending occupancy and stale selected spread jobs were separate gaps now addressed. Do not claim a live recurrence was reproduced.

Validation: full Lua calculation, campaign and native occupancy tests; packed XML controls/bounds and no removed tab; preview rendering; independent review; local version commit and annotated hash tag. Installation only with game and launcher closed, using the canonical [Codex] filename. No UI automation or save modification.

Results: all three full Lua 5.1 suites passed; campaign suite also passed LuaJIT 2.1 during independent adaptation. Review found loss of reachable Remove sorting; a RED/GREEN regression now verifies both button visibility and actual reversed rows. Preserved spread selections now recheck pending occupancy at review and dispatch, with a RED/GREEN regression. XML bounds/overlap checks passed for ordinary, dual and filter modes; software preview inspected. No confirmed review issues remain. Live gameplay verification and installation pending because Warhammer3 is running.
