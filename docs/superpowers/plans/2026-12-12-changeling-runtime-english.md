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

- [ ] Cult manager: cover headings, filters, preset controls, queues, errors and generated XML; RU/EN behaviour tests and existing regression suites.
- [ ] Mask and form preview: audit existing bilingual paths and every visible label/tooltip; test RU/EN and absent language handling; keep packed base TalkHammer main/world intact.
- [ ] Teleport, tracker and staff: translate all custom controls/messages and localization resources; prefer native item descriptions; test standalone operation and correct localized output.
- [ ] Chaos construction: verify it introduces no language-specific player text and relies on native building localization; rebuild only if localization requires source changes.
- [ ] Integrate: check dictionaries, formatting substitutions, missing API fallback, packed assets, syntax and regression tests; review changes per module.
- [ ] Update language documentation to describe actual runtime behaviour, retain experimental preview caveats.
- [ ] Build, separate source commits/tags, push, verify remote tags; safely install changed builds if game is closed and record receipt.

## Review focus

Language detection must not become permanently English because localization was unavailable at script load. UTF-8 detection must not use a Lua byte-class as a Unicode range. Translation must not alter persisted identifiers or player/model text. English labels may need shorter layouts. Unknown localization keys and missing APIs must yield readable fallback rather than a crash. Offline checks do not prove visual fit or rendering in a running campaign.
