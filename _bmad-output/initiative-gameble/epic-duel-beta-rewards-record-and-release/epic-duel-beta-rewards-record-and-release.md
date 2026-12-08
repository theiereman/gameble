---
tracker_id: ""
key: ""
type: epic
title: "The duel beta's rewards, record and release"
parent: initiative-gameble
covers: ["CAP-42", "CAP-51", "CAP-17", "CAP-20", "CAP-14"]
after: []
assignee: ""
risk: medium
estimate: ""
estimate_basis: ""
---

# The duel beta's rewards, record and release

## Description

The duel beta ships: wins give the daily duel capsule again, the record and the head-to-head count every duel since the beta, the profile shows Plus beau coup and Victoire à 1 PV, the duel achievements and the Duelliste back read the shots, the back-office measures each rules version, the export carries decks, duels and stakes, and the BÊTA tag replaces ALPHA. The release runs AD-70's order, and a later release contracts what the alpha left.

## Outcome

Every player duels under a BÊTA tag with rewards and a record, and the author measures the riposte and the first-shot edge per rules version from the back-office; the signal is the spec's duel beta success line.

## Requirements

- R1 (CAP-42) — A player's first win of the UTC day gives a duel capsule, a win by absence included; practice and a win over a banned or deleted player give none. (duel-rules.md, Reward and record; AD-57)
- R2 (CAP-42) — Wins, losses and draws since the beta on the Duels screen and the public profile; the head-to-head "Vous 7 – 4 Léo" on the friend's profile and when challenging; Plus beau coup and Victoire à 1 PV on the profile. (duel-rules.md, Reward and record; EXPERIENCE.md, Duel record, Head-to-head)
- R3 (CAP-17, CAP-20) — The duel achievements and the Duelliste back read version-2 duels and shots; alpha duels never count. (achievements.md, Duel achievements; AD-37, AD-57)
- R4 (CAP-51) — The back-office duel page reads per rules version: shots per duel, KO and own-riposte KO shares, first-shooter wins, passed turns and losses by absence, the staked share, long shots that landed, capsules per friend pair, practice apart. (spec, CAP-51; AD-57)
- R5 (CAP-14) — The export lists decks, finished duels with their shots, and stakes, the opponent unnamed; an unfinished duel appears as the player's own view. (AD-57)
- R6 (CAP-51) — The DUELS tab, the menu and the duel screens carry BÊTA in place of ALPHA. (EXPERIENCE.md, ALPHA banner)
- R7 (CAP-42) — The beta ships in AD-70's order: the whole deploy step rehearsed then run before the new code takes traffic, the decks announcement, release 1.4.x; a later release contracts what the alpha left. (AD-70)

## Done when

1. A player's first win of the UTC day gives a duel capsule, a win by the opponent's absence included; practice and a win over a banned or deleted player give none.
2. The Duels screen, the profile and the friend's profile show the record and "Vous 7 – 4 Léo" since the beta, with Plus beau coup and Victoire à 1 PV.
3. The duel achievements and the Duelliste back grant from version-2 shots, and the backfill grants none retroactively from the alpha.
4. The back-office duel page shows shots per duel, KO and own-riposte KO shares, first-shooter wins, passed turns and losses by absence per rules version.
5. The beta release is published with its deploy step run in AD-70's order and the decks announcement; the contract release follows.

## Boundaries

Rewards, record, achievements, measurement, export, labels and the release of the beta. Not new rules or tuning (a later rules version).

## References

- parent — _bmad-output/initiative-gameble/initiative-gameble.md
- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-14, CAP-17, CAP-20, CAP-42, CAP-51
- spec — _bmad-output/initiative-gameble/spec-gameble/duel-rules.md, Reward and record
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-37, AD-57, AD-70
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Duels (Duel result, Duel record, Head-to-head, ALPHA banner (now BÊTA)); DESIGN.md, Duels
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-reality-duel-beta.md, the brownfield readers this epic changes

## Notes

- Decision (2026-12-02): entry 1 is the tracer bullet, the capsule back on a beta win; entries 1 to 6 can run side by side once their prerequisites in epics 50 to 52 are built; entries 8 and 9 are the author's.
- Decision (2026-12-02, author): the duel beta is built directly on `develop`; no release leaves `develop` until the five beta epics (49 to 53) are done, and a fix in between ships from a branch cut from the last tag.
- Decision (2026-12-02, author): the beta ships in the 1.4 line (release 1.4.x), in AD-70's order.
- Waits on epics 49 to 52 because: it releases them together.
