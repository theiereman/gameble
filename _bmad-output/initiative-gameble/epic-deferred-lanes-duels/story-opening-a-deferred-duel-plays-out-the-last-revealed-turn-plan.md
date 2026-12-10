---
title: 'Opening a deferred duel plays out the last revealed turn'
type: 'feature'
ticket: '3'
created: '2026-12-10'
status: 'built'
baseline_revision: 'f23c8c8d9'
route: 'oneshot'
route_source: 'auto'
review: 'none'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: false
context: ['{project-root}/AGENTS.md']
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** A deferred lanes duel looks like a live one without a clock: no deadline on the board, nothing telling the first to place that they may leave, every unwatched turn replayed, an empty-turn warning gone after one turn, and a result that does not say its pace.

**Approach:** Add the deferred strip (with a back to Duels on the phone) and the cards-placed block, replay only the last unwatched turn of a deferred duel, keep the empty-turn warning while the duel runs, and add the deferred line to the result. The reveal staging, the seen turn and the deferred rematch already exist.

</intent-contract>

## Implementation Notes

- On a phone the board still fits 360 x 640: the strip is two short lines, the lanes give up a few pixels, and once the cards are placed the hand makes way for the cards-placed block. The design document allows scrolling under 664 and does not say the hand is hidden; the author may prefer otherwise.
- The result counts the days from acceptance to the end, rounded up, at least one.

## Verification

**Commands:**
- `bin/rails test` -- full run
- `bin/rails test test/system/lanes_deferred_duel_test.rb test/system/lanes_phone_duel_test.rb` -- green
- `bundle exec rubocop`, `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `script/check_*`, format and CSS lint -- clean

## Auto Run Result

- Deferred strip, back to Duels, cards-placed block, last-turn-only play-out, lasting empty-turn warning and the result's deferred line.
