# Native manager design

Mode: Operate. The user manages many under-cities inside a strategy campaign. Use restrained olive surfaces, parchment text, native body/brand_header fonts, quiet rectangular action areas and small centered native-style navigation icons. The prototype was explicitly approved; retain its hierarchy within TWUI limits.

Panel: 1280 × 760, movable. Header and faction/balances precede the native building-section row, with preset at the far right. View controls select A network list or B city sidebar. All cities is first and initially selected; sidebar and work-list pagination are independent. Money rows expose current building and side-by-side upgrade/replacement options. Food and future discovery remain visible; detailed effect comparisons are paginated in the same central content region. Filters collapse behind one control. The shared queue is a full-width compact footer; queue review replaces central content until collapsed or a section is chosen.

Sizes: title 21, city names 16, ordinary building names 13, action/resource text 12, table headings 11. Icon textures are 26 × 14 arrows and 12 × 12 close, centered in every active/selected/inactive state. Preset tile indices remain fixed; candidate tiles are 60 × 60 so four rows fit without navigation overlap.

Assets/provenance: solid-color textures and the arrow/close raster masks are procedurally authored by build.mjs. Native frame, building-slot, emblem and launcher icons are referenced by their stock game paths, not redistributed in source. No external raster, generated illustration or remote font is used. Gameplay and translated building names remain native data.

Validation: packed layout links/GUIDs and Lua 5.1 compile checks; campaign-state tests including broken global lookup/string helpers; visual review of snapshots using the packed TWUI coordinates, with approximate browser font/skin rendering. Finish verdict: accepted for test.7 packaging, live campaign rendering and CCO acceptance await the user-run check.
