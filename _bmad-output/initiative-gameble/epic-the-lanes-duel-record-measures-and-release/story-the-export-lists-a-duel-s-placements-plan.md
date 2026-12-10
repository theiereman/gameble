---
title: 'The export lists a duel''s placements'
type: 'feature'
ticket: '5'
created: '2026-12-10'
status: 'built'
baseline_revision: '58becb6552bf41f2f71ec42ed83f958d1c6c873a'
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

**Problem:** The data export leaves every lanes duel out.

**Approach:** A finished lanes duel lists its revealed placements and scores, the opponent unnamed; one in progress appears as the player's own view of it, with neither the other seat's unrevealed placement nor a draw order.

</intent-contract>

## Implementation Notes

- A finished duel lists the turns up to `revealed_turns`, so a placement of a turn never revealed is left out, whoever made it.
- A duel in progress is read through `Game::LanesDuelView`, the same view the board renders for that seat.
- Decks were already exported as their stored rows.

## Verification

**Commands:**
- `bin/rails test` -- expected: green
- `bin/rails zeitwerk:check`, `bundle exec packwerk check`, rubocop, `script/check_*` -- expected: clean

## Auto Run Result

`Game::ExportOf` and `PlayerExport` export lanes duels, finished and in progress.

The full `bin/rails test` (7572 runs) had two failures, both tests that still expected an export without lanes duels; they were updated and their files rerun green, with the export tests. zeitwerk, rubocop, packwerk and `script/check_*` run clean. System tests not run: no screen changed. No review pass.
