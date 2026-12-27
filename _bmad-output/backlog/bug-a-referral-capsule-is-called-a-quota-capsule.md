---
type: bug
title: "A referral capsule is called a quota capsule"
context: [_bmad-output/initiative-gameble/ux-gameble/DESIGN.md, _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, docs/design-system.md]
after: []
refined: true
hitl: false
risk: medium
severity: P2
---

# A referral capsule is called a quota capsule

## Description

A player whose referral opens a first capsule earns a capsule. It drops into the special reserve with no notice, under the name of the weekly quota's reward. The player cannot tell that it came, nor where it came from. The bell shall announce it, the player shall collect it with a button, and it shall carry a name and a colour of its own.

## Reproduction

1. A new player signs up through a player's referral link and opens a first capsule.
2. Actual: the referrer's special reserve gains a capsule and nothing tells them. Expected: the bell tells them that a capsule waits, and they collect it.
3. The referrer opens the capsule.
4. Actual: the capsule screen and the profile's luck detail name the weekly quota's reward. Expected: they name the referral.

Met in production on 2026-12-23: the author's capsule was created at 22:11 and opened at 23:42, and the author believed it never came. Replayed on 2026-12-27 in a throwaway test: no notice left, and the capsule was a quota capsule.

## Cause Hypothesis

The referral grants a pack of the kind `reward`, the one the weekly quota's reward uses, and every name is read from the kind. The grant happens inside the newcomer's opening and nothing tells the referrer's screens or bell.

## Acceptance Criteria

Earning:

- **BUG-01 — Waits:** WHEN a referred newcomer opens a first capsule, the game shall record one waiting referral capsule for the referrer.
- **BUG-02 — Not in the reserve:** WHILE a referral capsule waits, the special reserve shall not count it.
- **BUG-03 — Weekly limit:** The game shall let a referrer earn at most 3 referral capsules per week, counted in the week they were earned.
- **BUG-04 — Gauge:** The Friends screen's weekly gauge shall count the capsules earned that week, collected or not.
- **BUG-05 — No expiry:** The game shall keep a waiting referral capsule until its owner collects it.

Announcing:

- **BUG-06 — Bell line:** WHILE at least one referral capsule waits, the bell shall show one line that leads to the Friends screen.
- **BUG-07 — Line ends:** WHEN the player has collected every waiting referral capsule, the bell shall no longer show that line.

Collecting:

- **BUG-08 — Button:** WHILE at least one referral capsule waits, the Friends screen shall show a collect button under the weekly gauge.
- **BUG-09 — Collect all:** WHEN the player presses the button, the game shall add every waiting referral capsule to the special reserve.
- **BUG-10 — Once only:** IF the same capsule is collected twice, THEN the game shall add it once.
- **BUG-11 — No season:** IF no season is published, THEN the game shall refuse the collection with a message and keep the capsules waiting.

Name and look:

- **BUG-12 — Name:** The capsule screen shall name a referral capsule "Capsule de parrainage" ("Referral capsule").
- **BUG-13 — Colour:** The capsule's label band and light shall take a pink of their own, #e0559a.
- **BUG-14 — Luck detail:** The profile's luck detail shall count referral capsules on their own line.
- **BUG-15 — Odds unchanged:** The game shall draw a referral capsule at the odds and size it has today.

Proof:

- **BUG-16 — Past capsules:** The game shall leave the capsules granted before this change under the quota's name.
- **BUG-17 — Regression tests:** WHEN the test suite runs, new regression tests shall fail without the fix and pass across affected cases.

## References

- parent — none
- mockup — https://claude.ai/artifact/NNxWdYykWK44MBpySNVdWh, the Friends screen, the bell and the capsule
- design — _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, Capsule origins and Special capsules
- related — _bmad-output/initiative-gameble/tickets/epic-personal-missions/tickets/story-the-community-goal-becomes-the-weekly-quota.md, Notes
- related — _bmad-output/backlog/bug-a-referral-can-be-lost-without-a-word.md

## Notes

- Decision (author, 2026-12-23): fixed apart from story 65.1, which leaves the referral capsule under the quota's name.
- Decision (author, 2026-12-27): the capsule is announced and collected with a button, so that earning it is not a hidden act.
- Decision (author, 2026-12-27): the bell alone announces it. No toast, no phone notification.
- Decision (author, 2026-12-27): the capsule already opened in production stays a quota capsule. It is the only one granted so far.
- Decision (author, 2026-12-27): no expiry, one button for every waiting capsule, the weekly limit counts the capsules earned, #e0559a.
- Decision (2026-12-27): no emblem; the capsule screen no longer draws one for any origin. #e0559a is ΔE 13.0 from its nearest colour, `goal-2`, and `outline` reads 5.6:1 on it.
- Assumption: no toast after a successful collection either; the button goes and the special reserve's count rises. A refusal still shows its message.
- Constraint: another session is changing the capsule's look. The colour (BUG-13) is built once that work is committed.
- Check beyond the criteria: replay a referral from the invite link to the opened capsule on a real browser.
