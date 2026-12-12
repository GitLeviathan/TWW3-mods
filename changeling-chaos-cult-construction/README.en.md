# The Changeling: Cults in Chaos Settlements

[Русский](README.md) | English

Keep building cults where the normal construction menu was empty. This small fix adds missing cult-building permissions to Chaos altars and dark fortresses.

## Features

- Permissions for 16 Changeling cult building chains across two special settlement types.
- Also applies when a settlement retains its special type after changing owners.
- The game still determines prices, requirements, existing buildings and construction queues.

## How to use

1. Install the pack and fully restart the game.
2. Open a cult in a Chaos altar or dark fortress.
3. Check the new-construction menu. The original investigation covered Haichai, Wei-Jin and the Crimson Fortress.

## Requirements and installation

Total War: WARHAMMER III and access to the Changeling campaign. The other mods in this series are not required dependencies.

Local pack name: changeling_chaos_cult_construction [Codex].pack. With the game fully closed, place it in the game's data folder and keep a backup of the version being replaced. This is a Movie pack: it loads automatically when the game starts and needs no mod-manager checkbox. To disable it, move the file out of data. Do not leave a second copy under the previous name.

## Compatibility

The fix is based on an investigation of game version 9.0.5. Game updates and changes to settlement types or building chains require another check. The builder does not add a permission again if it is already present in the game.

## Language

The mod adds no custom labels or localization files: building names and descriptions come from the game and already support Russian and English. No separate language build is required.

## Current status

The pack and its 32 permission rows have been checked. The corrected menu has not yet been confirmed in a campaign. The pack is also intended for existing saves.

## Building and checks

Run from the repository root with Node.js 24+ and the game installed:

```text
node changeling-chaos-cult-construction/build.mjs
```

Exact check commands, asset preparation, detailed rules and previous build history are preserved in the [technical documentation (Russian)](DEVELOPMENT.md). See the [runtime language release notes](../docs/changeling-runtime-english.md) for the new builds.

[English Workshop description](steam-workshop-description.en.txt) · [All Changeling mods](../docs/changeling-mods.en.md)

## Current game data

The installed game database now already contains all 32 cult permissions. The historical builder reports that no extra rows are required; no new fix pack was built for this language update. The existing game installation was left unchanged.
