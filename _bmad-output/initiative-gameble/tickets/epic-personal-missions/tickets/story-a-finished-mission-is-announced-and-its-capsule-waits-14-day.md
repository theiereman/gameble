---
id: 5
type: story
title: "A finished mission is announced, and its capsule waits 14 days"
parent: epic-personal-missions
covers: [E65-REQ-08, E65-REQ-09, E65-REQ-10, E65-REQ-11]
invariants: [INV-1]
context: [_bmad-output/initiative-gameble/spec-gameble/personal-missions.md, _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, docs/design-system.md]
after: [4]
refined: true
hitl: false
risk: medium
---

# A finished mission is announced, and its capsule waits 14 days

## Description

Finishing a mission shows a short notice on whatever screen the player is, and capsules left uncollected at the change wait 14 days on the panel's first line, all collected in one click.

## Requirements

### Notice

- **E65-REQ-09 — Notice:** WHEN a player finishes a mission, the game shall show "Mission accomplie" and the mission's name on the screen the player is on.
- **E65-REQ-09 — Once:** The game shall show the notice of a finished mission once.
- **E65-REQ-09 — Several at once:** WHEN one action finishes two missions, the game shall show one notice for each.
- **E65-REQ-09 — During an opening:** WHILE a capsule's cards are being revealed, the game shall hold the notice until the reveal ends.
- **E65-REQ-09 — On the hub:** WHEN a mission is finished while the player is on the hub, its line shall show "Récupérer" without a reload.
- **E65-REQ-09 — Away:** IF the player is not connected when the mission is finished, THEN the game shall show no notice later.

### Waiting capsules

- **E65-REQ-10 — Waiting line:** WHILE finished missions of past days or weeks are uncollected, the panel's first line shall show their count and one "Récupérer".
- **E65-REQ-10 — One click:** WHEN the player presses that "Récupérer", the game shall add every waiting capsule to the special reserve.
- **E65-REQ-10 — Own capsule:** The game shall give each waiting mission its own capsule, daily or weekly.
- **E65-REQ-10 — All or nothing:** IF one waiting capsule cannot be added, THEN the game shall add none.
- **E65-REQ-10 — Hub left open:** WHEN the missions change while the hub is open, the panel shall show the new missions and the waiting line.
- **E65-REQ-10 — Release:** WHEN the missions are released, the game shall record once, without a notice, the missions of the day and the week already finished.
- **E65-REQ-11 — Expiry:** IF a finished mission stays uncollected 14 days after its change, THEN the game shall drop it without a message.
- **E65-REQ-08 — Refused collection:** IF no capsule waits, or those left are past their 14 days, THEN the game shall refuse the collection and give nothing.
- **E65-REQ-10 — No season:** IF no season is published, THEN the game shall refuse the collection and keep the waiting capsules.
- **E65-REQ-11 — How it works:** How it works shall say that an uncollected mission capsule waits 14 days.

## Invariants & Boundaries

- Binding invariants: `INV-1` (one capsule per mission)
- Must not change: the collection of a mission still running, mission by mission.
- Must not change: the daily capsule, which never waits, and the weekly quota's reward and notice.
- Must not change: the completion figures, which count a finished mission whether its capsule was collected or dropped.
- Out: a phone notification, a bell line and any reminder before the 14 days end.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| E65-REQ-09, another screen | On the collection, a friend accepts the player's trade | "Mission accomplie · Faire un échange" once, no reload | System test with a live broadcast |
| E65-REQ-09, once | The recording job runs twice; the page is reloaded | One notice | Job test |
| E65-REQ-09, two | A trade finishes the day's and the week's missions | Two notices, one name each | Job test |
| E65-REQ-09, opening | The 20th capsule opened | The notice carries the mark that holds it until the last card is revealed | Job test, as for achievements |
| E65-REQ-09, on the hub | The mission is finished while the hub is open | "Récupérer" on its line without a reload | System test with a live broadcast |
| E65-REQ-09, away | Finished while the player has no page open; the player comes back | No notice, "Récupérer" on the hub | Controller test |
| E65-REQ-09, language | Player in English | "Mission accomplished", the mission's English name | Job test |
| E65-REQ-09, collected first | Collected before the recording job runs | One capsule, no second record, no late notice | Domain test |
| E65-REQ-10, count | One past mission; two; none | "1 capsule en attente"; "2 capsules en attente"; no line | Controller test, fr and en |
| E65-REQ-10, one click | One daily and one weekly mission waiting | One capsule of each kind, 3 cards each; the line is gone | Domain and controller tests |
| E65-REQ-10, release | 3 friends traded with before the release that week, no action after; the recording run twice | One record; the capsule waits on the next Monday | Domain test |
| INV-1 | Two clicks at the same instant; a second click later | Each capsule once; then a refusal | Concurrency test |
| E65-REQ-10, no season | No published season | Refusal; the line still there | Domain test |
| E65-REQ-11, day | Finished on 1 January, changed on 2 January at 00:00 UTC | Offered until 15 January 23:59:59 UTC, gone on 16 January at 00:00 UTC | Domain test |
| E65-REQ-11, week | A weekly mission of the week of Monday 4 January | Offered through 24 January, gone on 25 January at 00:00 UTC | Domain test |
| E65-REQ-08 | The line left open in a tab past the 14 days, then pressed | Refusal, nothing given, the panel up to date | Controller test |
| E65-REQ-10, hub open | Midnight UTC passes with the hub open | New missions at 0, the waiting line, focus where it was | System test |
| Figures | A finished mission dropped after 14 days | Still counted as finished | Domain test |

Verify: A player on another screen sees the notice once when a trade they proposed is accepted; after the change the waiting line collects two capsules in one click; on day 15 it is gone and a late collection is refused.

## References

- parent — _bmad-output/initiative-gameble/tickets/epic-personal-missions/epic-personal-missions.md, section Requirements
- spec — _bmad-output/initiative-gameble/spec-gameble/personal-missions.md, section Rewards
- design — https://claude.ai/artifact/QmAyvE6hDdzCpTJ9fwFhcB (notice, panel states)
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Copy deck (Missions, Mission names), Toast, Waiting line, State Patterns, Flow 21
- design — _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, Missions panel, Toast; docs/design-system.md
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-87 (completion, waiting, collection), AD-13 (private stream)

## Notes

- Decision (author, 2026-12-23): a mission finished during an opening is announced after the reveal, as the achievements are.
- Decision (author, 2026-12-23): a player who collects a mission before its notice left gets no notice.
- Decision (author, 2026-12-23): the hub left open changes by itself at midnight UTC, focus unmoved.
- Decision (author, 2026-12-23): the 14 days run while no season is published.
- Decision (author, 2026-12-23): the missions already finished at the release are recorded once, so their capsules wait like the others.
- Decision (author, 2026-12-23): the collection of waiting capsules shows "2 capsules de mission rejoignent votre réserve." (one: "Une capsule de mission rejoint votre réserve.") / "2 mission capsules join your reserve." (one: "A mission capsule joins your reserve."); refused: "Aucune capsule de mission ne vous attend." / "No mission capsule is waiting for you."
- Decision (author, 2026-12-23): How it works adds "Une capsule non récupérée vous attend 14 jours après le changement de mission." / "A capsule you have not collected waits for you 14 days after the mission changes."
- Decision (author, 2026-12-23): no phone notification, no bell line and no reminder; the hub is the only place that shows the waiting capsules.
