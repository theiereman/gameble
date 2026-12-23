---
id: 2
type: story
title: "A player finishes a daily mission and collects its capsule"
parent: epic-personal-missions
covers: [E65-REQ-01, E65-REQ-03, E65-REQ-06, E65-REQ-08, E65-REQ-12, E65-REQ-13, E65-REQ-14, E65-REQ-15, E65-REQ-16, E65-REQ-19, E65-REQ-21, E65-REQ-22]
invariants: [INV-1, INV-3, INV-4]
context: [_bmad-output/initiative-gameble/spec-gameble/personal-missions.md, _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, docs/design-system.md]
after: [1]
refined: true
hitl: false
risk: medium
---

# A player finishes a daily mission and collects its capsule

## Description

The Missions panel takes the daily capsule's place on the hub with three missions the game already counts by itself (20 standard capsules, the Daily Pixel, a practice duel), and one click on a finished one puts a lime mission capsule in the special reserve, which the player opens at its published odds.

## Requirements

### Counting

- **E65-REQ-01 — Three a day:** WHEN a UTC day starts, the game shall give every player "Ouvrir 20 capsules", "Jouer au Daily Pixel" and "Terminer un entraînement", each at zero.
- **E65-REQ-03 — Capsules:** WHEN a player opens a standard capsule, the capsules mission of that UTC day shall gain one.
- **E65-REQ-03 — Daily Pixel:** WHEN the player's Daily Pixel game ends, found or not, the Daily Pixel mission of that UTC day shall be finished.
- **E65-REQ-03 — Practice duel:** WHEN a practice duel ends on points, whoever wins, the practice mission of that UTC day shall be finished.
- **E65-REQ-21 — Silent end:** IF a mission is unfinished at midnight UTC, THEN the game shall replace it without a message.

### Collecting

- **E65-REQ-06 — Mission capsule:** WHEN a player collects a finished daily mission, the game shall add one 3-card mission capsule to the special reserve.
- **E65-REQ-06 — Odds:** The game shall draw each card of a daily mission capsule at Peu commune 80 %, Rare 18 %, Épique 1.9 %, Légendaire 0.1 %.
- **E65-REQ-06 — Opening:** WHEN a player opens a mission capsule, the capsule screen shall show the lime canister and its band "CAPSULE DE MISSION".
- **E65-REQ-08 — Refused collection:** IF a mission is unfinished, already collected or not one of the day's, THEN the game shall refuse the collection and give nothing.
- **E65-REQ-22 — No season:** IF no season is published, THEN the game shall refuse the collection and keep the mission to collect.
- **E65-REQ-08 — Another day:** IF the line pressed was drawn for another day, THEN the game shall refuse it as no longer running.

### Hub

- **E65-REQ-12 — Missions panel:** The hub shall show the Missions panel first in the right column and first on a phone, in place of the daily capsule's panel.
- **E65-REQ-12 — Hub order:** The hub shall order its other panels as in EXPERIENCE.md, Hub content.
- **E65-REQ-13 — Daily capsule line:** The daily section shall open with the daily capsule's line and its "Récupérer".
- **E65-REQ-14 — Mission line:** Each mission line shall show its name and its figure, with no gauge.
- **E65-REQ-14 — To collect:** WHEN a mission is finished, its line shall show "Récupérer" in place of the figure.
- **E65-REQ-14 — Collected:** WHEN a capsule is collected, its line shall show a check and its muted name.
- **E65-REQ-14 — Focus:** WHEN the player presses "Récupérer", the focus shall move to the panel's next "Récupérer", else to the head of its section.
- **E65-REQ-14 — Canister flight:** WHEN a capsule is collected on the hub, a small canister shall fly to the capsules chip, or to the CAPSULE tab on a phone.
- **E65-REQ-14 — Reduced motion:** WHILE motion is reduced, the game shall show no canister flight.
- **E65-REQ-15 — Folded section:** WHEN the daily capsule and the three mission capsules are collected, the section shall fold to one line with the time left.

### Published odds and records

- **E65-REQ-16 — The section's "i":** The daily section's "i" shall show the odds of the daily mission capsule.
- **E65-REQ-16 — How it works:** How it works shall publish the daily missions, their targets, their UTC change and the odds of their capsule.
- **E65-REQ-19 — Export:** The player's export shall list their mission records and mission capsules.
- **E65-REQ-19 — Deletion:** WHEN a player deletes their account, the game shall erase their mission records.
- **E65-REQ-19 — Notices:** The legal page and the account deletion shall name the mission records.
- **E65-REQ-06 — Luck detail:** The profile's luck detail shall count daily mission capsules on their own line, against their own odds.

## Invariants & Boundaries

- Binding invariants: `INV-1` (one capsule per mission), `INV-3` (duels played out), `INV-4` (standard capsules only)
- Must not change: the daily capsule's rules, odds, bell line and its block on the capsule screen.
- Must not change: the Daily Pixel, practice duels, their rewards and their screens.
- Out, story 3: the shuffled rotation, the four other daily missions, tied accounts.
- Out, story 4: "Missions de la semaine", its capsule and the completion figures. Until then the panel holds one section.
- Out, story 5: the notice "Mission accomplie" and the waiting line. Until then a finished mission not collected leaves the panel at midnight UTC, its record kept.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| E65-REQ-01, INV-4 | 19 standard capsules and one of every special kind opened today | "19 / 20" | Domain test |
| E65-REQ-03, target | The 20th standard capsule | "Récupérer" on its line; one record | Domain test |
| E65-REQ-03, day | A standard capsule opened at 23:59:59 UTC, read after midnight | Counted on the first day, "0 / 20" on the second | Domain test |
| E65-REQ-03, late record | The recording job runs after midnight for an action before it | The record is on the action's day | Domain test |
| E65-REQ-03, Daily Pixel | Found; five misses; one attempt only | Finished; finished; "0 / 1" | Domain test, table |
| E65-REQ-03, INV-3 | Practice duel won, lost or drawn on points; left; replaced by a new one | Finished three times; "0 / 1" twice | Domain test, table |
| E65-REQ-21 | 12 / 20 at midnight UTC | "0 / 20", no message, no record | Domain test |
| E65-REQ-06 | A finished mission collected | One capsule of 3 cards, none Commune, in the special reserve | Domain test |
| E65-REQ-06, odds | The constants of the draw, How it works and the "i" | The same four figures, totalling 100 % | Domain and controller tests |
| E65-REQ-06, opening | A mission capsule opened | It opens like the other special kinds; band "CAPSULE DE MISSION" | Test opening every kind; page fixture |
| E65-REQ-08, INV-1 | Collected twice; two at the same instant; at 19 / 20; an unknown or another day's mission | One capsule at most, then refusals; nothing given | Domain test, concurrency test |
| E65-REQ-08, another day | Yesterday's finished line pressed after midnight UTC, the same mission running today | "Cette mission n'est plus en cours."; today's mission untouched | Domain and controller tests |
| E65-REQ-14, focus | "Récupérer" pressed with another one left; with none left | Focus on the next one; focus on the section's head | Happy-dom test |
| E65-REQ-14, flight | Daily capsule and mission capsule collected; same with reduced motion | One flight each; none | Happy-dom test, as for today's daily capsule |
| E65-REQ-08, late job | Target reached, recording job not run yet | The collection succeeds; the job then adds nothing | Domain test |
| E65-REQ-22 | No published season | Refusal with the no-season message; "Récupérer" still there; collected once a season is out | Domain and controller tests |
| E65-REQ-12, 14, 15 | Each state of the mockup board, fr and en | Panel, lines, figures, check and fold as drawn | Controller tests; hub compared with the mockups at 1440px and 390px |
| E65-REQ-12, first visit | No notable pull yet | "Récupérer" buttons are secondary | Controller test |
| E65-REQ-16 | "i" on hover, focus and tap | The bubble with the four figures | Vitest or system test, as for the quota's |
| E65-REQ-19 | Export, then account deletion | Records and capsules listed; then no record left | Domain tests |
| E65-REQ-06, luck | Two daily mission capsules opened | "2 de mission du jour" and their own average | Domain and component tests |

Verify: A test player opens 20 standard capsules, collects one mission capsule on the hub and opens it; a second collection and one before the target are refused; the panel matches the mockups on desktop and phone, in fr and en.

## References

- parent — _bmad-output/initiative-gameble/tickets/epic-personal-missions/epic-personal-missions.md, section Requirements
- spec — _bmad-output/initiative-gameble/spec-gameble/personal-missions.md, sections Missions, Rewards, Hub
- design — https://claude.ai/artifact/QmAyvE6hDdzCpTJ9fwFhcB (desktop hub, phone hub, panel states, bubbles, capsule), the week's section left out
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Hub content, Copy deck (Missions, Mission names, Daily capsule, Special capsules, Score detail), Missions panel, Daily capsule line, State Patterns, the focus and motion tables, Flow 21
- design — _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, Missions panel, Capsule origins, Special capsules; docs/design-system.md
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-87 (progress, completion, collection), AD-88 (`daily_mission` only), AD-90 (calendar), AD-76 and AD-85 (every list a kind joins), AD-7, AD-14

## Notes

- Decision (author, 2026-12-23): while no season is published, the daily capsule's line stays, with neither button nor check, as the game offers no daily capsule then; today its panel disappears.
- Decision (author, 2026-12-23): the refusals read, French then English: "Cette mission n'est pas encore terminée." / "This mission is not finished yet."; "Vous avez déjà récupéré cette capsule de mission." / "You have already collected this mission capsule."; "Cette mission n'est plus en cours." / "This mission is no longer running."; "Aucune saison de cartes n'est ouverte. Revenez plus tard pour votre capsule de mission." / "No card season is open. Come back later for your mission capsule."
- Decision (author, 2026-12-23): a collection shows the toast "Une capsule de mission rejoint votre réserve." / "A mission capsule joins your reserve.", like the other capsules.
- Decision (author, 2026-12-23): How it works gains a section "Les missions" / "Missions": "Chaque jour à <time>, trois missions changent, les mêmes pour tous les joueurs. Chacune rapporte une capsule de mission : <n> cartes, jamais de <Commune>." / "Every day at <time>, three missions change, the same for all players. Each one pays a mission capsule: <n> cards, never a <Common>.", then the list of missions and the odds table.
- Decision (author, 2026-12-23): the legal page and the account deletion add "missions terminées" / "missions completed" to what they list.
- Note for the builder: a new capsule kind also belongs in lists AD-76 does not name: the luck detail's recipe table, which raises on an unknown kind; the canister label's list of kinds; the capsule screen's origin names and their strings in both languages; the origin colours of the dealt cards, where the war kind is missing today.
- Note for the builder: the canister flight shipped today is tied to the daily capsule's panel, which this story removes.
- Note for the builder: the first daily list starts before any date the existing tests load the hub at.
- Note for the builder: a practice duel is a duel of mode "practice"; its old boolean column is ignored by the model, so AD-87's "practice" is read as the mode.
- Note for the builder: the lime token joins the menu themes too, generated by their script, never by hand.
- Note: opening a mission capsule counts toward the weekly quota, as every capsule does.
