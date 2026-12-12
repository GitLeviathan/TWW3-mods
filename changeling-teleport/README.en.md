# The Changeling: Long Jump

[Русский](README.md) | English

Appear wherever the next scheme is taking shape. This mod lets armies of the Deceivers make a long jump to a settlement selected on the campaign map.

## Features

- Select a settlement on the map and confirm before moving the army.
- The jump uses the army's remaining movement points.
- After researching the Teleportation technology, the jump no longer costs Winds of Magic.

## How to use

1. Select an army of the Deceivers and enter Teleport stance.
2. Click the small icon next to the movement stance button.
3. Select a settlement, check the destination and confirm the jump.

## Requirements and installation

Total War: WARHAMMER III and access to the Changeling campaign. The other mods in this series are not required dependencies.

Local pack name: changeling_teleport_range [Codex].pack. With the game fully closed, place it in the game's data folder and keep a backup of the version being replaced. This is a Mod pack: enable it in the mod-manager profile you use. Do not leave a second copy under the previous name.

## Compatibility

Changes to movement controls or other teleport handlers need separate compatibility checks. Support for arbitrary custom maps and multiplayer campaigns has not been confirmed.

## Language

This is an English guide and Workshop description. It does not translate the mod's in-game interface; some custom labels remain Russian. English button names in this text describe their function.

## Current status

The mechanic is implemented. This description does not certify compatibility with every mod setup.

## Building and checks

Run from the repository root with Node.js 24+ and the game installed:

```text
node changeling-teleport/build.mjs
```

Exact check commands, asset preparation, detailed rules and previous build history are preserved in the [technical documentation (Russian)](DEVELOPMENT.md). This is a documentation update; no new game pack was built.

[English Workshop description](steam-workshop-description.en.txt) · [All Changeling mods](../docs/changeling-mods.en.md)
