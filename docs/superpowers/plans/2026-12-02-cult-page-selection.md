# Cult page selection: diagnostic compatibility candidate

User reproduction: Grimoires → select cults on page. Screenshot shows blank button labels and overlapping list/filter/preset widgets.

Evidence: script_log_021226_2232.txt and script_log_021226_2254.txt both show cmgr_books_lane_all immediately preceding repeated failures in find_single_uicomponent across multiple mods. No UIDestroyed event or CULT_MANAGEMENT callback exception appears at that transition. Cult scanning and earlier native queue operations succeeded. Installed test.13 hash was verified.

Native lib_types.lua implements is_uicomponent as string.sub(tostring(value),1,12)=="UIComponent ", yet failures print a parent with that prefix. This does not establish a stale-pointer cause. A runtime function/string-library issue or native corruption remains unresolved.

Candidate test.14 replaces only the new lane find/match dispatch with an explicit action table, removing that compatibility dependency. It also logs read-only probes before selection, after selection and after render to distinguish command handling, selection and UI update. No global functions are replaced; no building or queue calculations change. The pattern-parser hypothesis is not confirmed in-game.

Verification: regression selecting/toggling five jobs with native find/match unavailable failed on test.13 and passes with the candidate. Selecting the same five jobs individually gives the same cost as page selection. Full management.test.lua and campaign.test.lua pass under Lua 5.1. Pack round-trip validation passes.

Installation requires game closure. User stopped computer use; no game UI automation was performed in this follow-up. After installation, manually repeat the page-selection action and inspect CULT_MANAGEMENT|page_ui lines in the new game log. Do not call the issue fixed until this succeeds without UI corruption.
