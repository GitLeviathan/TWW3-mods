# The Changeling: Cult Management

[Русский](README.md) | English

A vast cult network should not turn every turn into a tour of dozens of settlements. One panel brings available work together, helps compare returns and submits your choices to the normal construction queues.

## Features

- Tabs for income, Grimoires, spreading and other buildings.
- Symbiotic and parasitic buildings, filters, sorting, pages and a shared selection queue.
- Review the total cost before submission; the game rechecks availability and resources.
- Demolish spreading buildings in cults with no eligible neighbours.
- Switch building branches through normal permitted transitions when Change Type is explicitly enabled.
- A preset of up to four buildings for initial construction, with manual cult selection and automatic application on the player's turn.

## How to use

1. Open Provinces and click the round cult icon with the small blue hammer on the right of the header.
2. Choose a tab, adjust filters and add work to the shared selection queue. Selections persist between pages and tabs.
3. Use Check Queue, review the cost and then use Queue Construction.
4. Use Building Preset for empty slots. The four preset icons refer to specific slots; an occupied slot is not automatically replaced with another free one.

## Requirements and installation

Total War: WARHAMMER III and access to the Changeling campaign. The other mods in this series are not required dependencies.

Local pack name: changeling_cult_management [Codex].pack. With the game fully closed, place it in the game's data folder and keep a backup of the version being replaced. This is a Mod pack: enable it in the mod-manager profile you use. Do not leave a second copy under the previous name.

## Compatibility

Cult-building overhauls and mods replacing the province list need separate compatibility checks. The game determines prices and construction times. Multiplayer support has not been confirmed.

## Language

Custom labels, tooltips, filters, presets and queue messages support Russian and English. Russian is selected from the game's native Russian text; English is used for English and other locales. Detection is retried if the game APIs are not ready.

## Current status

Test.30 adds RU/EN interface support; installation is deferred at the user's request. Window position retention, button readability and some upgrade displays still need campaign checks; details remain in the technical documentation.

## Building and checks

Run from the repository root with Node.js 24+ and the game installed:

```text
node changeling-cult-management/build.mjs
```

Exact check commands, asset preparation, detailed rules and previous build history are preserved in the [technical documentation (Russian)](DEVELOPMENT.md). See the [runtime language release notes](../docs/changeling-runtime-english.md) for the new builds.

[English Workshop description](steam-workshop-description.en.txt) · [All Changeling mods](../docs/changeling-mods.en.md)

## Presets and selected work

The normal tabs upgrade existing buildings. Initial construction uses the preset. For demolition, open the Spreading filters and change mode; for transitions between branches, explicitly enable Change Type. Preset icon positions are top left, top right, bottom left and bottom right. Save Preset saves the settings. Automatic mode checks availability on the player's turn; an occupied slot is not replaced with another free slot. Detailed filter, resource and partially accepted work rules are in the technical documentation.
