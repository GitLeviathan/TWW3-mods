# TalkHammer: The Changeling's Mask

[Русский](README.md) | English

Sometimes a borrowed face is enough to open another court's doors. Negotiate as the reigning ruler whose form the Changeling has taken, and arrange deals between other factions.

## Features

- The other ruler addresses the chosen identity; deals affect the disguised ruler's faction and the other court's faction.
- Separate conversation history for each court and disguise, faction relations and a summary of existing treaties.
- Discuss war and peace, change relations, make or break agreements and combine compatible terms into a deal.
- Major decisions appear in a confirmation card.
- Suspicion, demands for an explanation, messenger investigations and consequences for exposure.

## How to use

1. Start the TalkHammer to Codex bridge using the repository instructions.
2. In a Changeling campaign, select and confirm the battle form of a reigning ruler.
3. Open diplomacy with another faction, click SPEAK and enable the mask. Write your proposal in ordinary language.
4. Check the parties and terms before confirming. If challenged, explain yourself, withdraw or insist.

## Requirements and installation

Requires access to the Changeling campaign, the [original TalkHammer](https://steamcommunity.com/sharedfiles/filedetails/?id=3808547073) and the [TalkHammer to Codex bridge](codex-bridge/README.en.md). Install the original mod's dependencies as listed on its page. Do not run our bridge and the standard Companion at the same time.

Local pack name: 00_talkhammer_true_changeling_roleplay [Codex].pack. With the game fully closed, place it in the game's data folder and keep a backup of the version being replaced. This is a Mod pack: enable it in the mod-manager profile you use. Do not leave a second copy under the previous name.

## Compatibility

Requires the original TalkHammer and a working dialogue bridge. The submod must take priority over the original when they replace shared resources. TalkHammer updates and third-party changes to its interface need compatibility checks.

## Language

Mask labels, buttons, tooltips, statuses and messages support Russian and English using TalkHammer's language selection. An unknown language falls back to English. Dialogue language remains governed by TalkHammer's dialogue rules and the player's message language.

## Current status

Mask test.19 adds RU/EN interface support. Installation and campaign testing of this build are deferred at the user's request. Voice work is deferred and is not included in the current implementation.

## Building and checks

Run from the repository root with Node.js 24+ and the game installed:

```text
node changeling-diplomacy/build.mjs "path/to/talkhammer.pack"
```

Exact check commands, asset preparation, detailed rules and previous build history are preserved in the [technical documentation (Russian)](DEVELOPMENT.md). See the [runtime language release notes](../docs/changeling-runtime-english.md) for the new builds.

[English Workshop description](steam-workshop-description.en.txt) · [All Changeling mods](../docs/changeling-mods.en.md)

## Suspicion and exposure

A messenger may return after two turns. An exposed disguise loses access to deals at that court for five turns. Two independent exposures of different disguises by the same court may cause a scandal and warnings to its allies. Full rules and the complete action list are in the technical documentation.
