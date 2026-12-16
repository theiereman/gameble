---
tracker_id: ""
key: ""
type: epic
title: "Deferred lanes duels"
parent: initiative-gameble
status: done
covers: ["CAP-52", "CAP-53"]
after: []
assignee: ""
risk: high
estimate: ""
estimate_basis: ""
---

# Deferred lanes duels

## Description

Two friends play a lanes duel at their own pace. The challenger chooses 1, 2 or 3 days per turn, for both players at once: each places when they want and the turn is revealed once both have. At a turn's deadline a missing placement is an empty turn, and a second one loses the duel. A challenge the friend has not accepted, or in which nobody has placed, within 48 hours is cancelled with no result. Opening the duel first plays out the last revealed turn. The Duels screen, the tab count, the bell and the pushes say it is a player's turn until they have placed, and remind them once when 2 hours remain. A trade played double-or-nothing is a deferred lanes duel, and its trade is settled whatever way the duel ends.

## Outcome

A player challenges a friend who is not online and plays a lanes duel over days, told of each turn without opening the game. The signal is the spec's duels beta line: lanes duels finished against players, live or deferred.

## Requirements

- R1 (CAP-52) — A player challenges a friend, online or not, to a deferred duel with a deck, choosing 1, 2 or 3 days per turn for both players at once; the duel plays the lanes turns under the same rules, each placing when they want, the turn revealed once both have. (duel-rules.md, Starting a duel, Time and absence; AD-54, AD-56)
- R2 (CAP-52) — A challenge the friend has not accepted, or with no placement from either player, within 48 hours is cancelled with no result or reward; at a turn's deadline a missing placement is an empty turn, and a second one, whether or not it follows the first, loses the duel. (change-lanes-duel.md, decision 10; AD-56)
- R3 (CAP-53) — A trade proposal played double-or-nothing is a deferred lanes duel with a deck and a time per turn; the winner takes both sides, a draw returns them or reopens the trade, and a duel that lapses after its acceptance settles its stake and its trade as a draw does, so that no trade is left closed for a duel for ever; the trade's screen shows the duel as it stands. (duel-rules.md, Stakes; AD-67)
- R4 (CAP-52) — A deferred duel is the Duel board with a deferred strip, a back to Duels and no clock; a player who places first may leave; opening the duel first plays out the last revealed turn the player has not seen, once. (EXPERIENCE.md, Deferred duels; AD-56)
- R5 (CAP-52) — The Duels screen lists under "À VOUS DE JOUER" the deferred duels in which the player has not placed and under "EN ATTENTE" those in which they have; the DUELS tab counts the first with the challenges received. (EXPERIENCE.md, Duels screen; AD-69)
- R6 (CAP-52) — Each player is told it is their turn by one bell line and a push until they have placed, and reminded once when 2 hours remain; a placement tells the other player nothing; a refusal never reaches the challenger; a live duel sends no push. (duel-rules.md, Time and absence; AD-44, AD-69; EXPERIENCE.md, Turn notice)

## Done when

1. Two friends play a deferred lanes duel over several days to its result on points, each placing when they want, with any number of deferred duels beside one live duel.
2. A challenge nobody answered, and a duel nobody placed in, end at 48 hours with no result; a player who misses two deadlines loses; every holding's `reserved` equals its live reservations afterwards.
3. A trade played double-or-nothing as a lanes duel ends won, lost, drawn or lapsed with its trade settled each time.
4. A player who opens a deferred duel sees the last revealed turn played out once, and not again after a reload.
5. The tab count, the bell line and the push follow each player's own turn: they leave when that player has placed, and a reminder comes once at 2 hours.

## Boundaries

Deferred play of the lanes duel: its deadlines, lapses, the deferred strip and the play-out, the Duels screen's deferred groups, the tab count, the notices, pushes and reminder, and the trade duel. Not the board, the live clock or the bot (epic 58), not the record, the measures or the switch (epic 60). Stakes keep their rules (AD-67): only what a lapse after an acceptance does to the trade, and what the trade's screen reads, change here.

## References

- parent — _bmad-output/initiative-gameble/initiative-gameble.md
- change — _bmad-output/initiative-gameble/change-lanes-duel/change-lanes-duel.md, Sections 2, 4.4 and 6 (decision 10)
- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-52, CAP-53
- spec — _bmad-output/initiative-gameble/spec-gameble/duel-rules.md, Starting a duel (Deferred), Time and absence, Stakes
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-44, AD-54, AD-55, AD-56, AD-67, AD-69; Deferred (A late acceptance of a deferred challenge)
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Duels (Duels screen, Défier un ami, Deferred duels, Turn notice, Double-or-nothing); State Patterns (Deferred turn past its deadline); DESIGN.md, Duels (Deferred duels, Turn notice)
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-adversary-lanes-duel.md, findings 2, 7 and 15
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-reality-lanes-duel.md, findings 1 and 3

## Notes

- Decision (2026-12-08, author, decision 1): nothing here starts before the author locks the mode; every entry waits on epic 57's entry 1 through entries 58.8 and 58.12.
- Decision (2026-12-08, author, decision 10): 1, 2 or 3 days per turn; each player places when they want and the turn reveals when both have; at the deadline a missing placement is an empty turn, and a second one loses; a challenge with no placement from either side within 48 hours is cancelled.
- Decision (2026-12-08): entry 1 is the tracer bullet, a deferred lanes duel challenged, played over days and finished with time travel in tests.
- Decision (2026-12-08): sequencing. Entry 1 opens the epic, after the server's clock (58.8) and after 58.12, which changes the same Défier un ami sheet; entries 2, 3 and 4 follow it side by side: the trade duel, the board's deferred states (after epic 58's sweep, 58.14, which may change the same board) and the Duels screen with its count touch different code; entry 5 (the notices and their pushes) follows entry 4, which owns the reading of a seat that has not placed and whose tab count `PlayerStream` refreshes. Entry 6 is the sweep.
- Decision (2026-12-08): against Section 4.4, entry 2 (the trade duel) is added: the reality review found that a trade duel lapsed after its acceptance leaves its trade `duelled` and never closed, in production today, and that `TradeDuels` reads the shooter, the lives and the shots; and "The Duels screen, the bell and the pushes say whose turn it is" is split into the screen with its count (entry 4) and the notices, pushes and reminder (entry 5), as epic 51 split them.
- Handoff: entry 58.5 builds `SeeDuelTurns` and the staging of a reveal, which entry 3 reuses to play out a turn; entry 58.8 builds `RevealOverdueTurn`, `DuelDeadlines.settle` and the sweep, which entry 1 extends to deadlines of days; entry 57.9 stores `turn_days` and began the lanes times of `DuelClock`; entry 57.10 left `TradeDuels`, `DeferredDuels` with the tab count, and `DuelNotice.follow`, `PlayerStream` and `DuelPushNotice` skipping a lanes duel, which entries 2, 4 and 5 end; entry 3 adds the deferred line to the result of 58.7, where epic 60's entry 1 then marks its feat. The trades already stranded in production are closed by epic 60's switch (`CloseStrandedTrade`), not here.
- Assumption (AD-56, `[ASSUMPTION]`): when one seat has placed within the 48 hours and the other accepted late, the other keeps until its acceptance plus the days per turn; the author's rule only cancels a challenge in which nobody placed. Entry 1 builds the assumption; the author may change it.
- Assumption (AD-69, `[ASSUMPTION]`): a placement sends no push to the other player, who already holds their own line.
- Assumption (EXPERIENCE.md, Deferred duels, `[ASSUMPTION: copy]`): the copies "Cartes posées." and "<name> joue… jusqu'à <jour> <hh:mm>", which entry 3 builds.
- Source conflict: EXPERIENCE.md, Turn notice — a player whose own "RÉVÉLER" opened the next turn gets no push for it while the duel is on their screen (`[ASSUMPTION]`) vs AD-69: a reveal tells both seats it is their turn. Entry 5 follows AD-69; the author chooses.
- Source conflict: EXPERIENCE.md, Duels (Challenge accepted, Stake, Duels screen's "LANCER" rows, Turn notice's "staked challenge accepted") — a challenge between friends may carry a stake with a launch step vs spec CAP-53 and AD-67: a stake comes only from a trade and there is no launch step, as built since 2026-12-03. The entries follow the spec and AD-67.
- High-risk checks: entry 1's deadlines by the time-travel tests and by the author's deferred duel between two accounts on staging (epic 60, entry 11); entry 2 by a test that every holding's `reserved` equals its live reservations after each way a trade duel ends, and a thorough review.
- Waits on epic 58 because: a deferred duel is the same duel on the same board with other deadlines. Production delivery is epic 60's release entry.
