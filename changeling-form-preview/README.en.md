# The Changeling: 3D Form Preview [Experimental]

[Русский](README.md) | English

Inspect a chosen disguise in The Formless Horror before your next transformation. This experimental mod adds a switch between unit statistics and a 3D preview.

## Features

- A dedicated scene for the selected form, without requiring its owner to be present on the campaign map.
- Rotate in 30-degree steps: twelve views for a full turn.
- Model and animation indexing takes the installed game and active mods into account.

## How to use

1. Open The Formless Horror and select a form.
2. Use the button on the right to switch from statistics to the preview.
3. Use the rotation buttons; switch back to return to statistics.

## Requirements and installation

Total War: WARHAMMER III and access to the Changeling campaign. The other mods in this series are not required dependencies.

Local pack name: 00_changeling_formless_model_preview [Codex].pack. With the game fully closed, place it in the game's data folder and keep a backup of the version being replaced. This is a Mod pack: enable it in the mod-manager profile you use. Do not leave a second copy under the previous name.

## Compatibility

Reskins, new forms and animation changes may require an updated manifest and rebuild. The number of generated scenes does not guarantee that they render correctly.

## Language

Preview and rotation captions and unavailable-model messages switch between Russian and English based on the game's language. Language does not affect model availability, cameras or materials; the experimental limitations remain.

## Current status

Experimental test.10 with RU/EN interface support: 1,362 individual scenes have been prepared from 1,432 records, and one compound scene is preserved; 69 records remain unsupported. Earlier campaign testing found invisible forms, clipping, deformation and material defects. This update does not claim to fix the earlier visual defects. Installation of test.10 and campaign testing are deferred at the user's request.

## Building and checks

Run from the repository root with Node.js 24+ and the game installed:

```text
node changeling-form-preview/build.mjs --installed "path/to/00_changeling_formless_model_preview [Codex].pack"
```

Exact check commands, asset preparation, detailed rules and previous build history are preserved in the [technical documentation (Russian)](DEVELOPMENT.md). See the [runtime language release notes](../docs/changeling-runtime-english.md) for the new builds.

[English Workshop description](steam-workshop-description.en.txt) · [All Changeling mods](../docs/changeling-mods.en.md)

The localization refresh preserves the installed scenes and geometry. Rebuilding scenes from the current game assets is a separate task; the older reskin generator currently fails on changed game data.
