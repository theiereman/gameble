---
title: 'The back-office shows the shape of the decks that win'
type: 'feature'
ticket: '4'
created: '2026-12-10'
status: 'built'
baseline_revision: '5d3b77c60ef0398a6e0cd099501e3286fc4583c1'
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

**Problem:** Nothing says which deck shapes win under the price in force, so the price of a card cannot be tuned.

**Approach:** `Game::DuelDeckShapes` reads, per rules version, both shapes (size, ATQ, DEF, cost under that version) and the result of each non-practice duel ended on points, from the frozen snapshots; the duel page groups them into styles against each other, five bands of mean DEF a card and the five deck sizes, read apart.

</intent-contract>

## Implementation Notes

- Oneshot: the caller asked for no subagent.
- A style follows the spec (mean DEF a card, or size), not the entry's "DEF total", which cannot compare decks of different sizes. Cuts from the forge's sweep: under 1.8, 2.6, 3.4, 4.2, and 4.2 up.
- A win rate is wins over duels against another style, draws counted as not won; two decks of one style are in no cell.

## Verification

**Commands:**
- `bin/rails test` -- expected: green
- `bin/rails test test/system/back_office_duels_test.rb` -- expected: green
- `bin/rubocop`, `bundle exec packwerk check`, `script/check_*` -- expected: clean

## Auto Run Result

The duel page of a lanes version reads two tables of deck styles against each other, by mean DEF a card and by deck size, each rate with its number of duels. `Game::DuelDeckShapes` gives one line per duel; `Game::DuelDeckStyles` groups them.

Files:
- `app/domains/game/app/queries/game/duel_deck_shapes.rb`, `duel_deck_styles.rb` -- shapes read from snapshots, styles grouping.
- `app/controllers/back_office/duels_controller.rb`, `app/views/back_office/duels/` -- the styles section and its table.
- `config/locales/en.yml`, `fr.yml`, the controller and system tests.

Review: none, no lenses launched.

Verification: full `bin/rails test` (7576 runs, 0 failures), the system test, rubocop, zeitwerk, packwerk, `script/check_*` and `format:check` clean.

Residual risks: the page does not list each deck's line, only the styles; not looked at in a browser.
