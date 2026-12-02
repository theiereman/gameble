---
tracker_id: ""
key: ""
type: epic
title: "Deferred duels"
parent: initiative-gameble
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

Completed at this epic's inception from the references below.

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

- Decision (2026-12-02, author): the duel beta is built directly on `develop`; no release leaves `develop` until the five beta epics (49 to 53) are done, and a fix in between ships from a branch cut from the last tag.
- Decision (2026-12-02, author): the beta ships in the 1.4 line (release 1.4.x), in AD-70's order.
- Waits on epic 50 because: a deferred duel is the same duel with other deadlines.
