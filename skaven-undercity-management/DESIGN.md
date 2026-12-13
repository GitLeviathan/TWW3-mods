# Native manager design

Mode: Operate. The user manages many under-cities inside a strategy campaign. Use the original brown and olive panel palette, parchment text, native body/brand_header fonts and the three stock button frames used in test.6. Keep the approved panel hierarchy and the centered navigation icons.

Panel: 1120 × 684, movable. Header and faction/balances precede two views and a separate preset button. The default inventory has four cities per page and four fixed slots per city. The city row shows discovery, and the slot shows its building and availability. Clicking a slot expands two job options inline and shifts subsequent rows. Page only when there are more cities or options. The secondary work view groups matching actions by slot and shows only four quick filters. Queue review and detailed effects use the same content area.

Type uses native body and header fonts. Warm wood, olive and parchment inks carry over from test.10. City slots use quiet olive states. Stock navigation and action buttons retain the previous centering of visible frames and the 26 × 14 arrow and 12 × 12 close textures. The queue bar anchors the lower edge.

Assets/provenance: solid-color textures and the arrow/close raster masks are procedurally authored by build.mjs. Native frame, building-slot, emblem and launcher icons are referenced by their stock game paths, not redistributed in source. No external raster, generated illustration or remote font is used. Gameplay and translated building names remain native data.

Validation: packed layout links, GUIDs, bounds, icon centering and Lua 5.1 compilation. The campaign fixture exercises city slots, inline work, shared selection, review, presets, projects and refresh. The game renders the final UI assets during the user-run campaign check.
