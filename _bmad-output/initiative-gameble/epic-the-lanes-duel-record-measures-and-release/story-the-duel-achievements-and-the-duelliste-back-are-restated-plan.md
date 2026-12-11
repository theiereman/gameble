---
title: 'The duel achievements and the Duelliste back are restated for the lanes duel'
type: 'feature'
ticket: '2'
created: '2026-12-11'
status: 'built'
baseline_revision: '8fda0d9d848770840f13b4a4ca465ff8b67b3fd4'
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

**Problem:** The duel achievements read the shooting duel's lives and shots, and Certified Versatility is missing.

**Approach:** The ten metrics read duels since the beta: the counting ones as the record does, the three restated ones lanes wins ended on points, the game decks the seat's recipe. All ten are withheld until the release offers them, which hides the Duelliste back until then.

</intent-contract>

## Implementation Notes

- Offering them is one line: `Achievements::OFFERED = CATALOGUE`; the boot's backfill then grants what history holds without a toast.
- A deck's rarities are read from the catalog by the card seasons frozen in the duel, which stores no rarity.
- The nine earlier duel achievements are offered in production v1.4.10: an unlock earned there stays stored and is hidden until they are offered again.

## Verification

**Commands:**
- `bin/rails test` -- expected: green

## Auto Run Result

Status: built. Review skipped as pinned.
