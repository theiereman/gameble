---
title: 'The record carries over and shows two lanes feats'
type: 'feature'
ticket: '1'
created: '2026-12-10'
status: 'built'
baseline_revision: '6ba6b3216f4c72c1e6244ecbde9fa0b23c721bed'
route: 'oneshot'
route_source: 'auto'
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

**Problem:** The duel record shows no feat of the lanes duel, and the result screen does not mark the player's widest win.

**Approach:** A new query reads the player's lanes wins ended on points (widest gap, one-point wins); the public profile's Duels figures show both, and a lanes result marks a win whose margin is the widest. Wins, losses, draws and head-to-head already count every duel since the beta and are covered by tests.

</intent-contract>

## Implementation Notes

- Oneshot: one new query, one slot already left on the result screen, two profile figures.

## Verification

**Commands:**
- `bin/rails test` -- expected: green
- `bin/rails test test/system/duel_record_test.rb` -- expected: green

## Auto Run Result

Status: built. Added `Game::DuelFeats` (widest gap, one-point wins, lanes wins ended on points), two figures in the public profile's Duels group and the "widest margin" mark on a lanes result. Full `bin/rails test`, the duel record system test, rubocop, packwerk, zeitwerk and the check scripts were run. Review skipped as pinned.
