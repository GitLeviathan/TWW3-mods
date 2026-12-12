# Changeling runtime English implementation plan

**Goal:** Add English to player-facing text in all seven Changeling mods while preserving Russian and existing gameplay.

**Architecture:** Keep every pack standalone. Use the existing TalkHammer language selection for the Mask. Standalone Lua text uses the game's localized vanilla text as a language fingerprint, with English fallback when unavailable. Never depend on another optional mod for language detection. Native game text should remain native, rather than overriding every language with Russian .loc entries.

**Tech stack:** Lua 5.1/LuaJIT, Node.js pack builders, Python/Lupa verification, Steam PFH5 packs.

## Constraints

- Change presentation only; keep gameplay, save keys, identifiers, timers and profile contents intact.
- Preserve unrelated user edits, generated packs stay local.
- One source commit and unique annotated test tag per changed mod build; include package SHA-256, push origin.
- Back up and hash installed packages; install only after unrestricted game/launcher process check. User launches the game.

## Tasks

- [x] Cult manager: cover headings, filters, preset controls, queues, errors and generated XML; RU/EN behaviour tests and existing regression suites.
- [x] Mask and form preview: audit existing bilingual paths and every visible label/tooltip; test RU/EN and absent language handling; keep packed base TalkHammer main/world intact.
- [x] Teleport, tracker and staff: translate all custom controls/messages and localization resources; prefer native item descriptions; test standalone operation and correct localized output.
- [x] Chaos construction: verify it introduces no language-specific player text and relies on native building localization; rebuild only if localization requires source changes.
- [x] Integrate: check dictionaries, formatting substitutions, missing API fallback, packed assets, syntax and regression tests; review changes per module.
- [x] Update language documentation to describe actual runtime behaviour, retain experimental preview caveats.
- [x] Build, separate source commits/tags, push and verify remote tags; prepare a hashed RU/EN release bundle. Installation explicitly deferred by user; no installed files changed.

## Review focus

Language detection must not become permanently English because localization was unavailable at script load. UTF-8 detection must not use a Lua byte-class as a Unicode range. Translation must not alter persisted identifiers or player/model text. English labels may need shorter layouts. Unknown localization keys and missing APIs must yield readable fallback rather than a crash. Offline checks do not prove visual fit or rendering in a running campaign.

## Completion evidence

Six changed mods were built, independently reviewed and published with individual annotated tags and hashes. All twelve RU/EN bundle files were copied and hash-checked. The Chaos construction mod uses native localization and the current game already contains its permissions, so no new fix pack was built. All seven installed packages remain byte-identical to the initial receipt. Existing user changes remain outside the commits.

Preview uses localization-only installed refresh: 32,690 asset entries retained, only Lua and custom label text changed. Generic scene regeneration and one current-game animation-path test have pre-existing failures also reproduced against the installed baseline; the delivered update preserves those scenes. Runtime language suites and structural checks passed. Live campaign testing remains deferred.
