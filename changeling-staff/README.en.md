# The Changeling: The Trickster's Staff

[Русский](README.md) | English

Weave a new scheme every turn. Equipping the Trickster's Staff reduces the cooldown of nine Changing of the Ways actions to one turn.

## Features

- Five ritual actions and four diplomatic categories receive a one-turn cooldown.
- The effect is tied to the equipped staff.
- Reveal Shroud retains its normal cooldowns; the original item description is preserved.

## How to use

1. Equip the Trickster's Staff.
2. Use available Changing of the Ways actions through their normal interface.
3. Check the cooldown after using an action. The mod does not edit timers already running in a saved campaign.

## Requirements and installation

Total War: WARHAMMER III and access to the Changeling campaign. The other mods in this series are not required dependencies.

Local pack name: tricksters_staff_transfer_settlement [Codex].pack. With the game fully closed, place it in the game's data folder and keep a backup of the version being replaced. This is a Mod pack: enable it in the mod-manager profile you use. Do not leave a second copy under the previous name.

## Compatibility

Other mods that change the staff's effects or Changing of the Ways cooldowns may affect the final result. Compatibility with them and multiplayer has not been separately confirmed.

## Language

The staff effect description has RU and EN build variants. Select the language when building the package and load only one variant at a time. Both language variants have identical mechanics and numeric modifiers.

## Current status

The builder checks all nine actions, the resulting cooldown and the Reveal Shroud exclusion. Table checks do not replace campaign testing.

## Building and checks

Run from the repository root with Node.js 24+ and the game installed:

```text
node changeling-staff/build.mjs --language en
```

Exact check commands, asset preparation, detailed rules and previous build history are preserved in the [technical documentation (Russian)](DEVELOPMENT.md). See the [runtime language release notes](../docs/changeling-runtime-english.md) for the new builds.

[English Workshop description](steam-workshop-description.en.txt) · [All Changeling mods](../docs/changeling-mods.en.md)

Build both variants with `--language ru` and `--language en`. Copies are kept in `.build-cache/ru/` and `.build-cache/en/` inside the mod folder. The main output `.pack` matches the most recent build command. Without arguments, the builder defaults to Russian.
