# Test.32: group labels and native string compatibility

User screenshot after test.31 shows blank group buttons, including static captions and unused rows. Log script_log_061226_0123.txt confirms31, then group-open269.6s followed by cross-mod UIComponent type-check failures270.1s. There is no EXPANSION group-panel exception. Stock is_uicomponent uses string.sub(tostring(value),1,12), yet its error prints the expected prefix. A similar unresolved symptom exists in the earlier cult-page compatibility investigation. Do not equate this evidence with stale pointers or confirmed global mutation.

New31 player-labels passed a malformed UTF-8 byte pattern and localized haystacks to native string.find. Remove that unsupported dependency: byte-check Cyrillic/underscores; use existing byte-safe index_of plus a byte terminal-deadline check for new31 legacy recognition. Preserve user/amendment prose and localization. Cache contacts once per list render. Add read-only log probes around name resolution/render; no global string/type repair.

- [x] RED/GREEN label regression with native Unicode find unavailable.
- [x] Real group/scroll controller integration with real localized labels: nonempty Russian room/static captions, unused rows hidden, open/reopen behavior, zero native Unicode find calls.
- [x] Final34 suites,16 packaged Lua modules,XML/geometry,739colours,Node layout pass.
- [x] Independent review clean. Reviewer explicitly distinguishes compatibility checks from causation or actual game resolution.
- [x] Local source commit/annotated test.32 tag, verified closed-process install with test.31 backup.

SHA-256 d1c156f7294a03e6a48acb9b1c488c540bf1ac7201a5ae649b14257846148c62. Campaign confirmation remains required. Do not launch game, mutate saves/profiles or publish remotely.

Installed on 6 December (Moscow), sourcee931647/tag talkhammer-diplomacy-expansion-v0.1.0-test.32. Installed hash matches above. Prior test.31 backup/receipt: D:/ChatGPT/TWW3/backups/talkhammer-diplomacy-expansion-before-test32-install-20261205-223944-UTC/. Backup hash79d698fb00e17cf6a66b2ba003c122d8b3b4cd27584026770ef2ff473a4881c8 verified. No active processes, duplicate unmarked pack, game launch or save/profile edits.
