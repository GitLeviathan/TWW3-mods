# TalkHammer Group Chats Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Create and reopen named chats with selected rulers in Diplomacy Expansion.

**Architecture:** Keep campaign data and the request lifecycle in a Lua service. Reuse the TalkHammer conversation window for the room and its diplomacy field for group names, filters and replies. The existing Codex transport returns individually attributed dialogue.

**Tech Stack:** Lua 5.1, TWUI XML and the Node.js pack builder.

**Spec:** `docs/superpowers/specs/2026-11-24-talkhammer-group-chats-design.md`

1. Test campaign persistence, contact selection, one request per turn of dialogue, speaker validation and response routing. Implement the group service and connect it to existing group-independent helpers in the bridge.
2. Add the group list, creation flow and history UI. Cover open, back, filter, picker and submit events with a test UI. Confirm group mode owns input and releases it on close and in direct dialogue.
3. Build with the installed mask and Slaanesh layers. Run Lua tests and verify packaged Lua and XML. Save the source and checksum under the next test tag.
