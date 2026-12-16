---
tracker_id: ""
key: ""
type: epic
title: "Deferred duels"
parent: initiative-gameble
status: done
covers: ["CAP-52"]
after: []
assignee: ""
risk: medium
estimate: ""
estimate_basis: ""
---

# Deferred duels

## Description

A player challenges a friend, online or not, with 1, 2 or 3 days per shot; the challenge lapses unless it starts within 48 hours. The player hears of their turn in the bell and by push, is reminded once 2 hours before the deadline, and opening the duel plays out the friend's last shot first.

## Outcome

Friends who are rarely online together finish duels over days; the signal is deferred duels finished per week in the back-office.

## Requirements

- R1 (CAP-52) — A deferred challenge goes to any friend open to friends, online or not, at 1, 2 or 3 days per shot; a player holds any number of deferred duels beside one live duel. (duel-rules.md, Starting a duel; AD-55)
- R2 (CAP-52) — Accept, launch and the first shot fit in 48 hours from the challenge or it lapses with no result; afterwards a missed shot deadline loses the duel. (duel-rules.md, Time and absence; AD-56)
- R3 (CAP-52) — One bell line per player and deferred duel, replaced as the duel moves, hidden through the bell's read keys; it replaces the alpha's duel line for deferred duels. (AD-69; EXPERIENCE.md, Turn notice)
- R4 (CAP-52) — Device pushes for a deferred duel's challenge, acceptance, turn, lapse and finish, and one reminder 2 hours before a shot's deadline; none for a live duel and none to a challenger on a refusal. (duel-rules.md, Time and absence; AD-44, AD-56, AD-69)
- R5 (CAP-52) — Opening a deferred duel plays out the friend's shots the player has not seen. (AD-56)
- R6 (CAP-52) — Duels lists deferred duels under DIFFÉRÉ and in À VOUS DE JOUER, the Deferred duels screen opens with "◀ DUELS", and the DUELS tab counts the duels waiting on the player. (EXPERIENCE.md, Deferred duels, Duels screen)

## Done when

1. A deferred challenge to an offline friend is accepted, played over several days and finished, with one bell line per duel that follows its state.
2. A device registered for pushes receives the turn and the 2-hour reminder after commit; a live duel sends none.
3. A challenge not started within 48 hours lapses with no result; a player who misses a shot's deadline loses the duel, a stake going to the friend.
4. A player holds several deferred duels beside one live duel, and the DUELS tab counts the duels waiting on them.

## Boundaries

Deferred mode on top of epic 50's duel: deadlines, notices, pushes and the Deferred duels screens. Not stakes (epic 52).

## References

- parent — _bmad-output/initiative-gameble/initiative-gameble.md
- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-52
- spec — _bmad-output/initiative-gameble/spec-gameble/duel-rules.md, Starting a duel (Deferred), Time and absence
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-55, AD-56, AD-69, AD-44
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Duels (Deferred duels, Turn notice, Duels screen); DESIGN.md, Duels
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-reality-duel-beta.md, the brownfield readers this epic changes

## Notes

- Decision (2026-12-02): entry 1 is the tracer bullet, a deferred duel challenged, played over days and finished with time travel in tests.
- Decision (2026-12-02, author): the duel beta is built directly on `develop`; no release leaves `develop` until the five beta epics (49 to 53) are done, and a fix in between ships from a branch cut from the last tag.
- Decision (2026-12-02, author): the beta ships in the 1.4 line (release 1.4.x), in AD-70's order.
- Waits on epic 50 because: a deferred duel is the same duel with other deadlines.
- Decision (2026-12-08): the lanes duel (rules version 3) replaces the shooting duel (change-lanes-duel, approved by the author). Entries 1 to 4 are superseded in part by epic 59: entry 1's days per shot, first shot within 48 hours and missed-shot forfeit by 59.1 (days per turn for both players at once, no placement from either within 48 hours, a second empty turn loses); entry 2's unseen shots played out and its "waiting on the player" by 59.3 (the last revealed turn played out) and 59.4 (the Duels screen and the tab count read placements); entry 3's "your shot" and "staked challenge to launch" lines by 59.5 (`your_turn` for each seat until it has placed); entry 4's `RemindDuelShot` by 59.5 (`RemindDuelTurn`). Deferred challenges, unlimited deferred seats, `game_duel_notices`, the pushes after commit and the two-hour reminder stand.
