---
tracker_id: ""
key: ""
type: epic
title: "The shooting duel, live and against the bot"
parent: initiative-gameble
status: done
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

- R1 (CAP-41) — The shooting rules of version 2 live in one pure object, `DuelRules.for(version)`, with frozen values (lives 22 and 21, hand 4, front row 3, chance ATQ/(ATQ+DEF), damage max(0, ATQ−DEF), riposte max(0, target ATQ − shooter DEF), exposed, skipped turns, the end); one `apply` serves the replay and every shot. (duel-rules.md, A duel; AD-54)
- R2 (CAP-41) — A duel is two snapshots and one row per shot: the new `game_duels` columns and `game_duel_shots`, checks per rules version, the hit roll drawn by the server as an integer and stored, a shot token that makes a repeat harmless; version-1 duels stay readable through `DuelRules.for(1)`. (AD-54)
- R3 (CAP-41) — `DuelView.for(duel, seat)` is the only way a duel reaches a player, pages, streams and export: the other queue's order never leaves the server, and every hand-and-target pair carries its chance, damage, riposte and badges. (AD-54)
- R4 (CAP-50) — Practice against a bot that thinks (32 endings per option from its own seat's view) with a deck drawn from the catalog within the budget, on its own `duel_bots` queue, never seeing the player's queue; no clock for the player. (duel-rules.md, Practice duel; AD-54)
- R5 (CAP-41) — The board: face to face, life colours L1, hands and front rows, the journal, exposed sides, the result; aiming by drag with a reticle and a dashed line (B1, "T −5 / R −2" on the target, full words in the banner), or by "VISER" then "TIRER SUR <carte>" from the card details; impact staged in at most 3 s. (EXPERIENCE.md, Duel board, Duel aiming, Duel card details, Duel impact; DESIGN.md, Duels)
- R6 (CAP-41) — A live challenge to a reachable friend, accepted within 60 s or refused silently; each deck frozen when its player sends or accepts; the first shooter drawn at random; one stream per seat. (duel-rules.md, Starting a duel; AD-54, AD-55)
- R7 (CAP-41) — The live clock: 8 s per shot plus 3 s of impact; a shot not played is passed ("Tour passé · n / 3"), the third passed turn loses; a disconnected player's turns are never passed, the duel waits 60 s, then they lose; the game never plays for a player. (duel-rules.md, Time and absence; AD-55, AD-56)
- R8 (CAP-41) — A banned or deleted player loses their duels in progress at once, and the history reads "anonyme". (duel-rules.md, Time and absence; AD-14, AD-56)
- R9 (CAP-41) — The Duels screen: À VOUS DE JOUER, EN DIRECT, Défier, practice, and the history of version-2 and version-1 duels. (EXPERIENCE.md, Duels screen)
- R10 (CAP-41) — The deploy step ends every version-1 duel still open with no result or reward, and the deadline jobs skip version 1. (AD-70)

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
- Decision (2026-12-02): entry 3 is the tracer bullet, a practice duel played to its end with tap aiming; entry 1 is the rules contract every other entry calls; entries 7 and 8 can run side by side after 6 and 5.
- Waits on epic 49 because: a duel snapshots decks through `EffectiveDeck` and reads ATQ and DEF from the catalog.
- Decision (2026-12-08): the lanes duel (rules version 3) replaces the shooting duel as the mode that is played (change-lanes-duel, approved by the author). Entry 1 stays as the reader of finished version-2 duels. Entries 3 and 4 (the shot, the shooting board, aiming and the impact, the version-2 bot) are superseded by epic 58 (58.1 to 58.7 and 58.10), and the per-shot part of entry 6 (the clock of a shot, the passed turns, the third pass losing) by 58.8 and 58.9; the 60 s of absence and `ForfeitByAbsence` stand. Entries 5, 7 and 8 stand as capabilities, carried for the lanes duel by 57.9 (the challenge operations freeze the decks and draw the orders), 57.10 (a removed player loses) and 58.12 (the Duels screen). Entry 2's tables stay for the history; the shooting play leaves the code in 60.8 and its tables in 60.12. Open version-2 duels end at the switch (60.6, 60.7).
