---
title: 'The bell, the pushes and the reminder follow each player''s turn'
type: 'feature'
ticket: '5'
created: '2026-12-10'
status: 'built'
baseline_revision: 'ae694fe56'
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

**Problem:** A deferred lanes duel tells nobody it is their turn: the bell notice, the pushes and the reminder skip it, and the stream refresh reads the shooter.

**Approach:** One `your_turn` line per seat that has not placed, gone with that seat's placement and back at the reveal; pushes for sent, accepted, revealed, reminded, lapsed and finished, none for a placement; `Game::RemindDuelTurn` reminds the seats that have not placed, only while 2 hours or less remain.

</intent-contract>

## Implementation Notes

- Oneshot: the reading of an unplaced seat, the reminder job, the notice table and its kinds already exist.
- A reveal pushes both players, as the architecture says; the UX assumption that spares the player who is on the duel is not built.
- `RemindDuelShot` is gone. `DuelShotReminded` stays as a class because stored events carry its name.
- `your_shot` is no longer written: a version-2 duel can no longer be played.

## Plan Change Log

## Review Triage Log

## Verification

**Commands:**
- `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_lanes PARALLEL_WORKERS=4 bin/rails test` -- 7552 runs, 2 failures from tests of the removed shooting notices; removed, their files rerun green
- `bundle exec rubocop`, `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `script/check_*`, i18n-tasks missing and unused -- clean

## Auto Run Result

- A deferred lanes duel now has its bell line per player, its pushes at each reveal and its single 2 hour reminder; the screens of both players refresh on a reveal, the placer's on a placement.
- The copy of the new and reworded lines (en, fr) is not reviewed by the author.
- Review: none, no lenses launched.
