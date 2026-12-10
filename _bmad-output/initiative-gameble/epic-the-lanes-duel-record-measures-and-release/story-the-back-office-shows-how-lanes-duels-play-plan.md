---
title: 'The back-office shows how lanes duels play'
type: 'feature'
ticket: '3'
created: '2026-12-10'
status: 'built'
baseline_revision: '26a81f5694d178e98f5ea1149b3b00d9841f7816'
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

**Problem:** The back-office duel page only reads shooting duels; nothing measures the lanes duel the beta runs on.

**Approach:** `Game::DuelBalance` reads, per rules version, the lanes figures (finished, draw share, mean score and gap of duels ended on points, empty turns, absence losses, staked share, capsules per friend pair, practice apart with the win rate against the bot, players with 5 finished duels against players); version 2 keeps its shot figures.

</intent-contract>

## Implementation Notes

- Oneshot: the caller asked for no subagent.
- The page now opens on the version in force (3), not on the shooting rules.
- A mean score is per seat; an empty turn counts both seats of each revealed turn, the bot's included in practice.
- "Players with 5 finished duels" counts each rules version on its own.

## Verification

**Commands:**
- `bin/rails test` -- expected: green
- `bin/rails test test/system/back_office_duels_test.rb` -- expected: green
- `bin/rubocop`, `bundle exec packwerk check`, `script/check_*` -- expected: clean

## Auto Run Result

The duel page reads the lanes figures for version 3 (`Game::DuelBalance`), practice apart with the share won by the player, and the players with 5 finished duels against players; version 2 keeps its shot figures.

Files:
- `app/domains/game/app/queries/game/duel_balance.rb` -- lanes figures, regulars, kind per version.
- `app/controllers/back_office/duels_controller.rb` -- opens on the highest version.
- `app/views/back_office/duels/` -- one figures partial per kind, regulars line.
- `config/locales/en.yml`, `fr.yml` -- the new columns, intro and line.
- `test/controllers/back_office/duels_controller_test.rb`, `test/system/back_office_duels_test.rb`.

Review: none, no lenses launched.

Verification: full `bin/rails test` (7574 runs, 0 failures), the controller test and the new system test after the last test edits, rubocop, zeitwerk, packwerk and `script/check_*` clean.

Residual risks: not looked at in a browser at phone width; the table reuses the ledger's scroll container.
