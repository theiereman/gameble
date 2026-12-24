---
tracker_id: ""
key: ""
type: epic
title: "Trade threads and the staff queue"
parent: initiative-gameble
status: done
covers: ["CAP-57", "CAP-58", "CAP-15", "CAP-14", "CAP-13", "CAP-10"]
after: []
assignee: ""
risk: medium
estimate: ""
estimate_basis: ""
---

# Trade threads and the staff queue

## Description

Every trade gets a free-text thread between its two players, writable while the trade is open and readable after, the first conversation later chats build on. Staff see one count in the game's top bar of everything awaiting their decision (squad names flagged or reported, profile reports, trade message reports) and settle a name from its list.

## Outcome

For the players: ask a question about a trade without sending new cards. For the author: nothing waits for a decision unseen, and no player text goes unreportable.

## Requirements

- R1 — A trade has one thread where either player writes up to 1,000 characters at any time while the trade is open; it stays readable, closed, once the trade ends; only the two players read it; a trade between squadmates works as one between friends. (CAP-57, CAP-10; AD-78)
- R2 — A new message arrives live through the player's private stream, shows as unread on the bell on every device until the thread is read, and messages are rate-limited per player. (CAP-57; AD-78)
- R3 — A player reports a message as they report a player, and the report carries the message; a banned author's messages are hidden from the other player and shown again on unban. (CAP-57, CAP-15; AD-78, AD-81)
- R4 — The player's own messages are in the data export and are deleted with the account. (CAP-57, CAP-14; AD-78)
- R5 — A staff account's top bar shows one count of items awaiting a decision, live without polling, and its list confirms or dismisses a squad name in one action and opens the back-office page for every other item. (CAP-58, CAP-15; AD-79)

## Done when

1. Two players exchange messages on an open trade and see them live; the closed trade's thread is read-only.
2. The other player's unread message shows on the bell, and reading the thread clears it.
3. A message reports to staff with its text; a banned author's messages disappear for the other player.
4. A staff account sees one count that moves when a name is flagged, a report arrives or one is handled, and settles a name from the list.

## Boundaries

The trade thread, its bell line, reports of messages, its export and erasure, and the staff queue. Not squad discussions or direct messages, no automatic check of messages, and no push notification for a message.

## References

- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-57, CAP-58
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Trade thread; Staff queue; Flows 17 and 19
- design — _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, Trade thread and Staff queue
- design — _bmad-output/initiative-gameble/ux-gameble/mockups/key-social-variants.html
- constraint — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-78, AD-79, AD-81
- constraint — docs/design-system.md

## Notes

- Decision: the epic waits on epic-squads for the report subject (entry 8) and the name review states and operations (entry 7) (2026-12-02, slicing).
- Decision: the tracer bullet is entry 1, one message written and seen live on an open trade; entries 2, 3, 4, 5 and 7 run in separate lanes after it, 2 after epic-squads entry 4 (the bell) and 4 after its entry 9 (the export and deletion).
- Decision: epics squads, squad wars and this one ship as one release 1.5 social cut; entry 8 assembles it (`FIRST_WAR_MONDAY`, both recurring blocks, the `subject_kind` check validation, the BÊTA decision, release notes, the privacy notice entry) and waits on the other two epics' sweeps. A flagged or unchecked squad name is hidden from everyone but its leader with no staff way out until this epic's staff queue (entry 5), so epic-squads' name check never reaches production alone; its Done when 4 is checked on the back-office report page and the name decisions through the staff queue (2026-12-02).
- Decision: the thread's two layouts and the Échanges layout change are entry 7, with a regression test of the trade list; the staff-only slot is built to `docs/design-system.md` for 320 px and 200 %-text states and checked by a system test; every action an entry adds has a Pundit policy and every new failure code has `errors.<domain>.<code>` in `en.yml` and `fr.yml` by hand.
- Decision: no device push for a message in this release (AD-78); a later epic decides.
- Unknown: whether docs/design-system.md needs a row for the staff-only slot in the top bar; settled in entry 5, no author gate.
- Decision: epic-squads entry 9 owns the `ExportOf` and `ReleasePlayer` change and entry 4 the `BellItems` change, so entries 2 and 4 here add a step of their own after them.
- Decision: confirmed by the author on 2026-12-02: at most 500 messages per thread (architecture Deferred).
