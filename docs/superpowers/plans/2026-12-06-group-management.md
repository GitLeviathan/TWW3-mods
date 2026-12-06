# Group management Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Keep the growing group list usable with active/archive views, automatic closure of finished disputes, manual permanent rooms, pin/rename/restore/delete and readable status/search.

**Architecture:** Keep all room journals in existing campaign storage and reconcile them regardless of visibility. Separate management metadata and display listing from the existing all-room API used by mediation. Existing records migrate lazily without resetting IDs, histories or consents.

**Tech Stack:** Lua5.1, existing native TalkHammer XML, Node pack builder, Lupa verification.

**Spec:** User-approved design in this chat: active/archive, autoarchive completed disputes, permanent user rooms until manually closed; pin/rename/status/search; safe delete only without outstanding obligations.

## Global Constraints

- No changes to saves/profiles outside normal in-game persistence, no game launch or remote publication.
- Preserve stock drag, native scroll, Russian controlled labels, existing agreement consent/execution protections.
- Archived journals continue ticking. Pending reply, amendment, any discussion card, running execution/manual state, active condition/protection/truce/queued protection alert or unresolved dispute blocks manual archive, automatic archive and deletion. An abandoned discussion must be cancelled before archiving; a permanent room without obligations can be archived manually. No state transition grants consent or executes a deal.
- Pin prevents automatic archive. Restored completed disputes stay active until manual archive. Manual user-created rooms never autoarchive.
- Delete requires explicit separate confirmation and idle state; retain an internal tombstone/journal if needed for references, never reuse IDs.

## Review Focus

- Legacy rooms, repeated list reconciliation, stale UI clicks and pending asynchronous replies.
- Archive must not interrupt guarantees, earned conditional rewards or native verification.
- Terminal mediation room vs later unrelated active agreement; restored/pinned room must remain stable.
- Renaming a dispute overrides only its displayed title and leaves factual linkage intact.
- Empty search/results, paginated lists, Cyrillic-safe search and orderly management controls.

## Tasks

- [x] Core metadata/APIs, status/sort/list filtering, autoarchive/dedup and focused RED/GREEN lifecycle regressions.
- [x] Native panel controls, active/archive/search/status display and management/confirmation UI with regressions.
- [x] Integrate, full build/test, independent review. Final37 suites/16 packaged modules/XML/geometry/739colours/Node pass. No actionable P1/P2 remains. Source commit/annotated test.35 tag follow.
- [x] Verified installation with closed processes; installed hash matches source/tag, test.33 backup verified.

Final SHA-256: 09aedb12be383557b998c71f35094abd546b2fc5a89b4a3441901abd50deae67. Conservative partial dedup setup returns failure for manual review instead of resetting saved terms/consents. Parent added agreement.prepare/execute archived/deleted guards and regression. Final preview/search avoids new native Unicode pattern dependencies and uses two bounded display lines.

Test.35 установлен 6 декабря по прямому указанию пользователя при закрытых игре/менеджере. Исходники66f54ff, тег talkhammer-diplomacy-expansion-v0.1.0-test.35; установленный SHA-25609aedb12be383557b998c71f35094abd546b2fc5a89b4a3441901abd50deae67 совпал с тегом. Test.33 и квитанция сохранены и проверены в D:/ChatGPT/TWW3/backups/talkhammer-diplomacy-expansion-before-test35-install-20261206-140859-UTC/. Test.34 включён в35, отдельно не устанавливался. Сейвы/профили не менялись, игра не запускалась.
