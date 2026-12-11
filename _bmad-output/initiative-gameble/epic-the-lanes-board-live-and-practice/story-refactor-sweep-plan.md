---
title: 'Refactor sweep'
type: 'refactor'
ticket: 14
created: '2026-12-11'
status: built
baseline_revision: '5f9645d70'
route: 'oneshot'
route_source: 'pinned'
review: 'none'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Cleanup of what the epic's build records and deferred findings name.

**Approach:** Name a finished lanes duel in the recent duels with its score or its forfeit, as the screen reader copy of the UX has it; check that the other deferred findings are closed or are the author's.

</intent-contract>

## Implementation Notes

- A recent lanes duel reads "... on points, 31 to 24" or, won by absence, "... by forfeit"; a loss by absence keeps the plain name, the UX writing none for it.
- Already closed by later stories: stale pushes are dropped, the reveal's staging time is added to a live turn, the deferred copy says "per turn"; the deck copy was fixed by the rules epic's sweep.
- Left to the author: the "Duel rules" link under the record, which the hub redesign of 2026-12-03 removed; an announcement banner above the board makes a 640px screen scroll.
- Left as built: focus goes to the first hand card when a turn opens, as the UX says; the narrow phone keeps its two one-line ellipses; the dash afterimages, impact sparks and landing dust are not drawn.
- Left to the end review: the full lane's focus ring, the reticle and the score row were never checked by eye.

## Auto Run Result

- Verification: touched query, controller and model tests; the branch-wide run recorded with the last sweep.
