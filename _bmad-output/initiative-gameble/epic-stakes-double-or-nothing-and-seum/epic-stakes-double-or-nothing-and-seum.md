---
tracker_id: ""
key: ""
type: epic
title: "Stakes, double-or-nothing and seum"
parent: initiative-gameble
covers: ["CAP-53", "CAP-54", "CAP-11"]
after: []
assignee: ""
risk: high
estimate: ""
estimate_basis: ""
---

# Stakes, double-or-nothing and seum

## Description

A challenge may carry a pot of cards composed like a trade, reserved until the duel ends and taken whole by the winner. A player who receives a trade proposal can answer DUEL to play it double-or-nothing. A refusal stays silent. Losing staked duels to a friend fills a seum gauge that adds 20 points to one shot against them.

## Outcome

Friends put cards at stake and settle a disputed trade by a duel, and a loser comes back with seum; the signal is staked duels per week and the share of double-or-nothing among them.

## Requirements

Completed at this epic's inception from the references below.

## Done when

1. A staked duel, live and deferred, reserves both sides, moves the loser's side to the winner at the end and returns both on a draw, with every holding's `reserved` equal to its live reservations afterwards.
2. The challenger cannot tell a refusal from no answer, in any page, stream, notice or export.
3. DUEL on a trade proposal plays it double-or-nothing: the trade stays locked while the challenge is open, closes at launch, and stays open at its terms after a refusal or a lapse.
4. Tied accounts cannot stake against each other and see no difference on screen; a deleted player's staked duel gives their stake to the opponent.
5. After three staked losses to a friend the gauge is full, one shot spends it for +20 points in one duel only, and a staked win against that friend empties it.

## Boundaries

Stakes, double-or-nothing and seum on `Game` duels, holdings and trades. Not the rewards and records (epic 53).

## References

- parent — _bmad-output/initiative-gameble/initiative-gameble.md
- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-11, CAP-53, CAP-54
- spec — _bmad-output/initiative-gameble/spec-gameble/duel-rules.md, Stakes, Seum
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-8, AD-10, AD-14, AD-46, AD-63, AD-67, AD-68
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Duels (Stake, Double-or-nothing, Seum gauge, Duel seum, Challenge accepted); DESIGN.md, Duels
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-reality-duel-beta.md, the brownfield readers this epic changes

## Notes

- Decision (2026-12-02, author): the duel beta is built directly on `develop`; no release leaves `develop` until the five beta epics (49 to 53) are done, and a fix in between ships from a branch cut from the last tag.
- Decision (2026-12-02, author): the beta ships in the 1.4 line (release 1.4.x), in AD-70's order.
- Waits on epic 50 because: a stake settles in the finishing operation.
- Waits on epic 51 because: a deferred staked challenge launches within the 48 hours.
