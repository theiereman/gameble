---
tracker_id: ""
key: ""
type: epic
title: "The Direction speaks on the hub"
parent: initiative-gameble
covers: []
after: []
assignee: ""
risk: medium
estimate: ""
estimate_basis: ""
---

# The Direction speaks on the hub

## Description

A discreet "Communiqué de la Direction" ("Message from Management") area on the hub changes through the day: the UTC day is cut into four windows, each showing one official Brotherhood communication, the same for every player at the same moment and in both languages, drawn from a library of approved French and English messages. An exceptional communication takes some of the windows while it is active, so the area never shows the same thing all day; only one is visible at a time. This is GitHub issue #76 as written; the generated announcements and the personal messages are the two epics after it.

## Outcome

For the players: the hub carries a short, quiet line of institutional voice that changes every day and builds the Brotherhood's character without getting in the way of the collection. For the author: a single slot where any later official communication can take over.

## Requirements

- R1 — The UTC day is cut into four windows (00:00, 06:00, 12:00 and 18:00); each window has one communication, identical for every player, stable across reloads and server instances, and independent of the language, so a player meets up to four different communications a day. (#76 §1; author, 2026-12-16)
- R2 — Selection is a deterministic shuffled rotation over the library, one step per window: no message repeats before the whole library has been used, and the first message of a new cycle never equals the last of the previous one. (#76 §1)
- R3 — Each message has a stable identifier shared by its French and English versions; the library is version-controlled, and a message is added without touching the selection logic. (#76 §1, §6)
- R4 — The library holds the 40 approved French/English pairs of the issue and the 40 more of `library-additions.md`, so a cycle lasts 20 days at four windows a day. (#76 §5; author, 2026-12-16)
- R5 — A discreet area on the hub, headed "Communiqué de la Direction" / "Message from Management", shows the heading and one communication to signed-in players, in the retro-terminal style, with no popup, sound, animation or interaction, readable on desktop and phone, near the hub heading without pushing essential gameplay down. The LIVE ticker is unchanged. (#76 §3)
- R6 — Staff add exceptional communications in their own record, separate from the red technical banner: each has French and English text, optional activation and expiry dates, and an optional repeat so a message can come back periodically at any point in the game's life. While one is active it takes some of the day's windows (it alternates with the daily messages rather than staying all day); when none is, the daily messages fill every window; only one communication shows at a time. (#76 §2; author, 2026-12-16)

## Done when

1. Two players in different languages see the same message in the same window, and it changes at the window's start and not on reload.
2. Over a whole cycle of the library no message repeats, and the next cycle does not open with the last message of the previous one.
3. An exceptional communication takes some windows between its dates, comes back at its repeat, and the daily messages fill every window after.
4. The hub shows the area on a desktop and a phone without moving the menu out of the first screen, and the ticker is untouched.

## Boundaries

The selection, the library, the hub area and the exceptional slot. Not generated text, player-specific selection, a calendar-style scheduling screen (a plain back-office form is enough), a lore page or any reward.

## References

- input — GitHub issue theiereman/gameble#76, "[Lore] Daily Brotherhood Communications on the Command Bridge" (the 40 messages are in its §5)
- constraint — _bmad-output/initiative-gameble/spec-gameble/brotherhood-tone.md, Writing rules, Presence
- input — _bmad-output/initiative-gameble/forge-ai-brotherhood-communications/forge-ai-brotherhood-communications.md

## Notes

- Decision (2026-12-16): the original issue is epic 62 as written; the model-written announcements (epic 63) and the personal templates (epic 64) come from the forge and follow it, in the author's order: official communications, then global announcements, then personalisation.
- Decision (author, 2026-12-16): exceptional communications are a new means of communication with their own record; the existing red banner stays for technical notices such as server maintenance and is not reused.
- Assumption (to confirm): the library lives in the locale files under stable keys, not in the database, as the issue asks for a version-controlled library; the 40 pairs are copied from the issue.
- Decision (author, 2026-12-16): the area rotates through the day, four or five different messages for a player, like the greeting that changes with the hour; the daily messages, the exceptional ones and the personal message of epic 64 share those windows.
- Decision (author, 2026-12-16): four windows a day, and 40 messages added to the issue's 40 to lengthen the cycle to 20 days; the added ones are Fable's in `library-additions.md`, accepted by the author on 2026-12-16. The messages are not tied to the hour, so UTC windows are enough.
- Assumption (Claude, 2026-12-16, to confirm): an active exceptional communication takes the 06:00 and 18:00 windows and the daily messages keep 00:00 and 12:00; a repeat is an interval in days from the activation date with a stated duration for each occurrence, and an optional last date.
- Checked (author, 2026-12-16): the mechanics the added messages mention are true (a season brings new cards, common cards exist, members list cards on the market, the daily bonus is daily, friends can be found among members); the English Chattomètre is written Flukeometer, as in the game.
- No requirement of the spec covers this epic yet; `covers` stays empty until the author adds a capability for it (the spec is the author's to edit).
