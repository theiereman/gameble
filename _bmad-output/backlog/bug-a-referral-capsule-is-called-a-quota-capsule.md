---
type: bug
title: "A referral capsule is called a quota capsule"
context: [_bmad-output/initiative-gameble/ux-gameble/DESIGN.md, _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md]
after: []
refined: false
hitl: false
risk: low
severity: P3
---

# A referral capsule is called a quota capsule

## Description

A player whose referral opens a first capsule earns a capsule. The game names it after the community goal's reward: "Récompense de mission" today, "capsule de quota" once story 65.1 ships. It shall carry a name of its own.

## Reproduction

1. A new player signs up through a player's referral link and opens a first capsule.
2. The referrer opens the capsule earned.
3. Actual: the capsule screen and the profile's luck detail name the community goal's reward. Expected: they name the referral.

Read in the code on 2026-12-23, not run.

## Cause Hypothesis

The referral grants a pack of the kind `reward`, the one the community goal's reward uses, and every name is read from the kind.

## Acceptance Criteria

- **BUG-01 — Capsule screen:** WHEN a player opens a referral capsule, the capsule screen shall name it "Capsule de parrainage" ("Referral capsule").
- **BUG-02 — Luck detail:** The profile's luck detail shall count referral capsules on their own line.
- **BUG-03 — Odds unchanged:** The game shall draw a referral capsule at the odds it has today.
- **BUG-04 — Regression tests:** WHEN the test suite runs, new regression tests shall fail without the fix and pass across affected cases.
- **BUG-05 — No-change proof:** IF the reproduction passes on current code, THEN the implementer shall record proof in `Notes` (superseding `BUG-01`, `BUG-02` and `BUG-04`).

## References

- parent — none
- related — _bmad-output/initiative-gameble/tickets/epic-personal-missions/tickets/story-the-community-goal-becomes-the-weekly-quota.md, Notes

## Notes

- Decision (author, 2026-12-23): fixed apart from story 65.1, which leaves the referral capsule under the quota's name.
- Assumption: the name is "Capsule de parrainage" / "Referral capsule".
- Open question: the colour and the emblem of its canister (Sally).
- Open question: what the referral capsules already opened are counted as.
