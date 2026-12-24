---
tracker_id: ""
key: ""
type: epic
title: "Personal communications from the Direction"
parent: initiative-gameble
status: done
covers: []
after: []
assignee: ""
risk: high
estimate: ""
estimate_basis: ""
---

# Personal communications from the Direction

## Description

A player reads, on the hub, one short message written for their situation: a long streak, a very lucky or unlucky week, a week with no capsule, a return after an absence, a rare card. The server deduces the situation from real facts, picks a template the player has not recently seen from a library written once and reviewed by the author, and fills the figures in. No model runs when a player loads the page. The voice is the Brotherhood's two registers (cold administration, and an employer playing family), with the author's rules in `gouts-auteur.md`.

## Outcome

For the players: the Brotherhood seems to watch and compare, and that makes them smile about their own week. For the author: a satirical voice of hundreds of reviewed messages at no running cost, and no unreviewed text on screen.

## Requirements

- R1 — A player's week facts are read in one place: capsules opened this week and last week, the Chattomètre index and rank among ranked players, the daily-bonus streak and a broken streak, days since last seen, account age, and the latest very rare card; profile privacy is respected. (forge; verified in the code)
- R2 — A situation is deduced from those facts by fixed rules; the library covers fourteen situations: assiduous but unlucky, broken streak, new player, return after an absence, long streak, very lucky, very rare card, very unlucky and inactive, middle of the ranking, top of the ranking, last of the ranking, a week with no capsule, a heavy opener, three unlucky weeks in a row. (forge)
- R3 — Templates are stored by situation and register with a stable identifier, their slots filled with pre-formatted figures (`{capsules}`, `{serie}`, `{chattometre}`, `{rang}`, `{absence}`, `{carte}`, `{agent}`); French and English are written natively. (forge; bibliotheque-consignes.md)
- R4 — The chosen template is one the player has not seen within 7 days; the same mechanism is not repeated inside that delay. (forge)
- R5 — Comparisons quote the player's real Chattomètre rank whatever the number of ranked players; fictional colleagues ("Agent 4417") appear only inside templates as a gag. (forge; author, 2026-12-16)
- R6 — The personal message takes one or two of the day's windows in the hub area and the Direction's communications fill the others, so a player sees both during the day; a staff exceptional communication keeps its own windows. (author, 2026-12-16)

## Done when

1. A player in each of the fourteen situations sees a message of their situation with the right figures, in their language.
2. The same player does not see the same mechanism twice within 7 days.
3. No model is called when a player loads the hub.
4. A published staff communication takes its own windows from the personal message while it is active.
5. Over one UTC day the area shows the personal message in one window and the Direction's communications in the others.

## Boundaries

The facts, the situations, the library, the selection and the hub placement. Not a model-written personal message, not a reward or a penalty, not a change of the player's rank or Chattomètre.

## References

- input — _bmad-output/initiative-gameble/forge-ai-brotherhood-communications/forge-ai-brotherhood-communications.md
- input — _bmad-output/initiative-gameble/forge-ai-brotherhood-communications/gouts-auteur.md and bibliotheque-consignes.md (the rules); the validated templates are in config/locales/fr.yml under communications.personal.templates
- constraint — _bmad-output/initiative-gameble/spec-gameble/brotherhood-tone.md

## Notes

- Source conflict: brotherhood-tone.md says official communications never address a player by name, rank or form of address, and that players first meet a welcoming organisation and discover its profit-driven side over time. The personal layer speaks about the player's own figures, in a sharper register, and "Agent 4417" is a fictional colleague. Issue #76 §6 also lists player-specific selection as out of scope for its first implementation. The author decides whether the tone file is amended (it is theirs to edit) or the register is softened.
- Source conflict: the forge calls the streak a "série de connexion"; the code measures the daily bonus streak. The author kept the wording (2026-12-16); tracking plain connections can come later.
- Decision (2026-12-16): the validated tone is the Fable library as reviewed so far; the FAMILLE register is thinner (5 to 8 templates a situation against 7 to 12) and needs a second generation with new images. The word "famille" is not used in the texts: write "Confrérie".
- Decision (author, 2026-12-16): the area rotates through the day, so the personal message is one window among four or five; the server picks by UTC time, so no browser storage and no write on a GET.
- Decision (author, 2026-12-16): real ranks are always quoted, with no minimum number of players.
