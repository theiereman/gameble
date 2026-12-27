---
type: bug
title: "A referral can be lost without a word"
context: [_bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md]
after: [bug-a-referral-capsule-is-called-a-quota-capsule]
refined: false
hitl: false
risk: medium
severity: P3
---

# A referral can be lost without a word

## Description

A new player who came through a friend's link is recorded as a referral only if they come back signed in to the link's page, within a day and before their first capsule. Otherwise the two players can still become friends, the referrer earns nothing, and neither is told.

## Reproduction

1. A new player opens a player's referral link, then signs up elsewhere: in the app, or from another browser.
2. They open a first capsule, then follow the link again and accept the invitation.
3. Actual: the two are friends, no referral is recorded, and no screen says so. Expected: to settle, see the open questions.

Read in the code on 2026-12-27, not run. Production held one referral in all on 2026-12-27, which does not say whether others were lost.

## Cause Hypothesis

Only the link's page records a referral. It ignores the refusal, and it submits nothing when the two players are already friends or an invitation already waits. Adding a friend by code or by name never records one.

## Acceptance Criteria

- **BUG-01 — Size of the loss:** The implementer shall record in `Notes` how many recent sign-ups became friends of an older player within a day without a referral.
- **BUG-02 — Regression tests:** WHEN the test suite runs, new regression tests shall fail without the fix and pass across affected cases.
- **BUG-03 — No-change proof:** IF the count shows no lost referral, THEN the implementer shall record proof in `Notes` (superseding `BUG-02`).

## References

- parent — none
- related — _bmad-output/backlog/bug-a-referral-capsule-is-called-a-quota-capsule.md

## Notes

- Open question: does a new player who enters a friend's code within a day count as their referral?
- Open question: does the referrer or the newcomer learn that a referral was refused, and where?
- Open question: are the referrals already lost made good?
