# Cult map display modes implementation plan

> **For agentic workers:** Use superpowers:executing-plans for the tracker. Independent management-opener art is delegated under dispatching-parallel-agents.

**Goal:** Add the selected gray, unstruck absent-cult marker and a three-state round map button.

**Architecture:** Tracker owns a saved UI mode (`present`, `missing`, `all`) and publishes missing-region flags. Native CCO callbacks select map markers without rebuilding map bars. Preserve native foreign-slot roots and add an independent absent-marker sibling. Use the existing native grayscale shader; compose the half-color button with clipped native glyphs. Management receives a separate blue hammer overlay.

**Tech Stack:** Lua 5.1, TWUI XML, Node PFH5 pack builder.

**Spec:** User selected plain gray then specified the button cycle: colored = existing cults, gray = absent cults, half colored/gray = both. Management icon keeps its cult glyph and gains a blue construction hammer.

## Constraints

- Round mode button sits immediately left of the existing management opener in the Provinces header.
- Approved revision: both buttons44×44; glyph26×26 at(9,6); management native hammer16×16 at(21,21), blue native glow under its original steel/wood body. Use the active native skin, including the user's turquoise Tzeentch theme, rather than a red fallback preview.
- Count only actual Changeling cult templates; unrelated foreign managers do not count as cults.
- Absent markers exclude abandoned or player-owned settlements; native map bars determine map visibility.
- Existing target counts and province list remain valid; existing map badge is hidden only in missing mode.
- Native foreign-slot holder's managed child order is unchanged.
- No campaign construction or turn actions.

## Tasks

- [x] Failing tracker tests for three-mode cycle, save/restore, UI placement and missing-region lifecycle.
- [x] Implement Lua mode button and missing-region context publication.
- [x] Add native gray marker, mode-bound original icon/smoke/count visibility and clipped half-glyph layout.
- [x] Build/roundtrip/parse layouts, run tracker and management suites, fresh-context review.
- [x] Commit and tag both versioned packages; install only when game and launchers are closed.

## Verification and release

Tracker regression failed before implementation, then passed with three modes, saved-mode fallback, stale-context clearing, cult creation/removal, zero-target cults and original expansion counts. Four management Lua suites passed. Packed layouts were parsed, checked for native child order, factory root, shader/clipping geometry and province isolation, and every entry was read back. Independent review found no blocker. Live rendering, native callback ordering and active skin substitution remain in-game checks.

Both packages were installed under their canonical `[Codex]` names with game/launchers closed; old packages were backed up and both installed hashes verified.

- Management test.28 SHA-256: `f6f29bdbca16b93f2bc4070c98acdd898c751fa8a453791acfdb7c5a17df5f33`.
- Tracker test.3 SHA-256: `aa9c5e0844ffe7a7472a0c53460f02413bcc98d5c8940cb3e8bc3b91e92ac688`.

Ruling: preserve native foreign-slot roots and hide only their Changeling icon/smoke/badge in missing mode, with an explicit faction guard. An independent gray sibling avoids interfering with the engine's required smoke/icon child order. Native context callbacks may leave an empty native slot or briefly surviving particles; do not claim those runtime details were verified by Lua/XML checks.
