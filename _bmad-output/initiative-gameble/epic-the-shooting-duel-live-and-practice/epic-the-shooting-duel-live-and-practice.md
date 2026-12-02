---
tracker_id: ""
key: ""
type: epic
title: "The shooting duel, live and against the bot"
parent: initiative-gameble
covers: ["CAP-41", "CAP-50"]
after: []
assignee: ""
risk: high
estimate: ""
estimate_basis: ""
---

# The shooting duel, live and against the bot

## Description

Two friends duel live under rules version 2: a face-to-face board, a drag that spawns a reticle to shoot, the honest hit roll drawn by the server, ripostes, exposed players, the 8 s clock with 3 s of impact, a turn passed at 8 s, and the loss by absence at the third passed turn or after 60 s disconnected; the game never plays for a player. Practice pits the player against a bot that thinks. Each deck is frozen when its player commits. The Top Trump rounds leave; alpha duels still open are cancelled at the deploy.

## Outcome

A player challenges an online friend or the bot and plays a duel to its end, understanding every shot from the figures on the target; the signal is the spec's duel beta line, starting with practice and live duels finished.

## Requirements

Completed at this epic's inception from the references below.

## Done when

1. A practice duel against the bot, with a game deck, plays to its end on the phone and the desktop; the bot beats a safe-instinct player clearly over seeded runs.
2. Two friends play a live duel: each sees the chance, damage and riposte before shooting, never the other's queue order (checked in every page, broadcast and export), and the result matches a replay of the stored shots.
3. A shooter who waits 8 s passes their turn and is warned; the third passed turn loses the duel; a player who closes the page has 60 s, with no turn passed, before losing it; the game never plays for a player.
4. A deck edited after its player sent or accepted the challenge does not change that duel.
5. The deploy step cancels every version-1 duel still open with no result, and version-1 duels stay readable in the history.

## Boundaries

The live and practice duel: `Game` duels, shots, rules, view, planner, clock and the duel screens. Not deferred duels (epic 51), not stakes or seum (epic 52), not rewards, records or achievements (epic 53).

## References

- parent — _bmad-output/initiative-gameble/initiative-gameble.md
- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-41, CAP-50
- spec — _bmad-output/initiative-gameble/spec-gameble/duel-rules.md, Starting a duel (Live), A duel, Time and absence, Practice duel
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-54, AD-55, AD-56, AD-70
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Duels (Duels screen, Défier un ami, Challenge received, Duel board, Duel aiming, Duel card details, Duel impact, Duel time and absence, Duel result, Practice duel); DESIGN.md, Duels
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-reality-duel-beta.md, the brownfield readers this epic changes

## Notes

- Decision (2026-12-02, author): the duel beta is built directly on `develop`; no release leaves `develop` until the five beta epics (49 to 53) are done, and a fix in between ships from a branch cut from the last tag.
- Decision (2026-12-02, author): the beta ships in the 1.4 line (release 1.4.x), in AD-70's order.
- Waits on epic 49 because: a duel snapshots decks through `EffectiveDeck` and reads ATQ and DEF from the catalog.
