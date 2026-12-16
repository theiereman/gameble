---
tracker_id: ""
key: ""
type: epic
title: "Stakes, double-or-nothing and seum"
parent: initiative-gameble
status: done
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

- R1 (CAP-53) — A challenge may carry a stake composed like a trade proposal: up to 4 card-seasons per side with quantities, at least one on each side, cards only; both sides shown with rarity and Prix moyen. (duel-rules.md, Stakes; AD-67)
- R2 (CAP-53) — The challenger's side is reserved at sending, the friend's at accepting from free copies; staked copies show "En jeu"; every end before the start releases what was reserved. (AD-67)
- R3 (CAP-53) — A staked challenge accepted shows the challenger the friend's 8 cards, never their order; the challenger launches or withdraws within 30 s live or the 48 hours deferred, and the launch rechecks friendship, privacy and ties. (duel-rules.md, Stakes; EXPERIENCE.md, Challenge accepted)
- R4 (CAP-53) — The winner takes the pot with the capsule-opening burst, a draw returns each side, through the same receipt a trade runs. (AD-67)
- R5 (CAP-53) — A banned or deleted player's staked duel settles at once, their side to the opponent; unfriending or going private ends a staked challenge and releases it. (duel-rules.md, Time and absence; AD-14, AD-46, AD-67)
- R6 (CAP-53, CAP-11) — DUEL on a received trade proposal plays it double-or-nothing: the trade is locked at its proposal while the challenge is open, closes at launch, and stays open after a refusal or a lapse. (duel-rules.md, Stakes; EXPERIENCE.md, Double-or-nothing)
- R7 (CAP-53) — Tied accounts cannot stake against each other; the refusal names no tie and no screen differs; settled stakes feed the alt signals. (AD-63, AD-67)
- R8 (CAP-54) — A seum gauge per player against each friend fills one notch per staked loss to them, up to 3; a full gauge, held by one duel at a time, is spent on one played shot for +20 points; a staked win against that friend empties it; both gauges show when challenging and accepting. (duel-rules.md, Seum; AD-68)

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

- Decision (2026-12-02): entry 1 is the tracer bullet, a staked live challenge reserved and released; settlement follows in entry 3 once the launch step exists.
- Decision (2026-12-02): entries 5 and 6 run after 3, one after the other, since both change ChallengeFriend and the challenge sheet.
- Decision (2026-12-02, author): the duel beta is built directly on `develop`; no release leaves `develop` until the five beta epics (49 to 53) are done, and a fix in between ships from a branch cut from the last tag.
- Decision (2026-12-02, author): the beta ships in the 1.4 line (release 1.4.x), in AD-70's order.
- Waits on epic 50 because: a stake settles in the finishing operation.
- Waits on epic 51 because: a deferred staked challenge launches within the 48 hours.
- Decision (2026-12-08): the lanes duel has no seum (change-lanes-duel, approved by the author; CAP-54 leaves the spec, AD-68 is retired). Entry 7 (the seum gauge) is obsolete: built and in production since v1.4.5, its gauges are deleted at the switch (60.7), its code leaves with the shooting play (60.8) and its table and columns in the contract release (60.12). R8 and Done when 5 no longer hold. Stakes, double-or-nothing and the settlement stand, since they need only a winner or a draw; the trade duel under the lanes rules, and the trade a lapse after an acceptance left `duelled`, are 59.2. Entry 6 (hitl) stands.
