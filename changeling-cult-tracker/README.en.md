# The Changeling: Cult Map

[Русский](README.md) | English

See where the Deceivers have taken root and where their influence can spread next. Cult Map adds available-target counters and a settlement marker toggle.

## Features

- Each cult shows its eligible neighbouring settlements, with names and spread chances in a tooltip.
- The province list counts shared targets only once.
- ON shows cults. OFF hides blue cult icons and shows grey markers for settlements without a cult.
- Grey markers also appear at the strategic map zoom level; the selected mode is saved with the campaign.

## How to use

1. Open the Provinces list.
2. Use the round button in its header to switch map modes.
3. Hover over a cult or province counter to inspect targets and chances. The counter is hidden when no targets are available.

## Requirements and installation

Total War: WARHAMMER III and access to the Changeling campaign. The other mods in this series are not required dependencies.

Local pack name: changeling_cult_tracker [Codex].pack. With the game fully closed, place it in the game's data folder and keep a backup of the version being replaced. This is a Mod pack: enable it in the mod-manager profile you use. Do not leave a second copy under the previous name.

## Compatibility

The mod changes the settlement and province-list panels. Mods replacing the same panels may override its layout. Multiplayer and arbitrary map changes have not been separately tested.

## Language

Buttons, modes, counters and tooltips automatically use Russian in a Russian game and English for other locales. Language selection does not require TalkHammer.

## Current status

Data comes from the current campaign, including existing cults. Logic checks do not confirm every icon at every zoom level and interface theme.

## Building and checks

Run from the repository root with Node.js 24+ and the game installed:

```text
node changeling-cult-tracker/build.mjs
```

Exact check commands, asset preparation, detailed rules and previous build history are preserved in the [technical documentation (Russian)](DEVELOPMENT.md). See the [runtime language release notes](../docs/changeling-runtime-english.md) for the new builds.

[English Workshop description](steam-workshop-description.en.txt) · [All Changeling mods](../docs/changeling-mods.en.md)
