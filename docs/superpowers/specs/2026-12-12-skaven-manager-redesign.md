# Skaven under-city manager redesign

Approved by the user on 12 December 2026: implement the interactive prototype `skaven-ui-comparison.html`, including its final All cities entry. This supersedes the earlier A-only preference. No separate map.

## Product behavior
- One standalone manager for every playable Skaven clan, using native availability and prices. Preserve clan-exclusive restrictions, protected laboratories, manual special projects, fixed-slot presets, safe automatic presets and existing saves.
- Two views of the same selection: A full network list; B sidebar with **Все города** first and selected initially, followed by individual cities, with pagination for large networks. Changing view, city, section or page does not clear selection.
- Sections use native Russian building browser names: Захват, Достопримечательности, Захват и разрушение, Маскировка, Пища, Деньги, Добыча минералов. Пресет sits at the far right. Expansion mines belong to Деньги with Доход / Распространение submodes. Expansion offers development and manual dismantling only where currently no eligible neighboring targets exist; recheck targets on review and before submission.
- Money rows group work by city and fixed slot, show current building and income, best same-chain upgrade, and a native conversion only when it is financially better over the chosen 10/20/40-turn period than both upgrade and leaving the building unchanged. Only one selected action per slot. Never construct imaginary conversion paths or demolition/rebuild transactions.
- Quote all costs and construction durations from the engine. Percentage income uses current host-region income, with a stated constant-income assumption. Unknown, damaged or resource-priced alternatives cannot receive a precise monetary recommendation. Because the native interface does not expose interim income, show a conservative interval (zero versus existing net income during construction); recommend only when the replacement lower bound exceeds the upgrade upper bound and zero. These are base-effect estimates, not predictions of modifiers or changing regional wealth.
- Display food and future discovery alongside money. Keep warp-stone, upkeep, other lost effects and assumptions in details. Recheck chosen recommendations after inventory/GDP changes, not merely affordability.
- Filters collapse behind one control. Queue is a compact full-width footer, with an explicit review view and second confirmation that names replacements/demolition. Preserve partial-acceptance handling and native validation.

## Direction contract
THESIS: Compare meaningful alternatives at each under-city slot without an always-open side queue.
OWN-WORLD: Restrained olive surfaces, parchment text, native fonts and small centered native-style navigation icons.
STORY: Choose scope, section and a single action; inspect its effects; review the shared queue; confirm.
FIRST VIEWPORT: Native 1280x760 draggable panel; header, native categories and preset at right; view/scope controls; central paginated rows; compact queue footer always visible. Sidebar appears in B. Details and queue replace central content while open.
FORM: seed: none (pinned), user: «Сделай такой мод» referring to the approved browser prototype.
FINISH: "unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance"

## Verification boundaries
Offline Lua and packed layout checks must pass. User launches and tests the actual campaign; do not claim a browser or mocked campaign is an in-game validation. Commit and annotated -test.N tag with SHA-256; push existing origin; install only when elevated process check proves game and blocking mod managers closed, backing up the old pack and matching hashes. Do not operate TWMM profiles.
