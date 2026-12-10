---
title: 'Open shooting duels end at the switch with their stakes and trades released'
type: 'feature'
ticket: '6'
created: '2026-12-10'
status: 'built'
baseline_revision: 'e0bec68c2f46937b4be773ed422dab2f8cdbe3d0'
route: 'oneshot'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** At the switch to the lanes duel, shooting duels still open would stay open with their stakes reserved, and a trade whose shooting duel lapsed after acceptance stays `duelled` forever.

**Approach:** Two operations the switch task will call: `Game::EndSupersededDuel(token:)` ends a version-2 duel with no result, releases its stakes and deletes its notices; `Game::CloseStrandedTrade(token:)` closes a stranded trade as cancelled. Neither reaches a push or a bell line.

</intent-contract>

## Implementation Notes

- Oneshot: two small operations beside `EndVersionOneDuel`, reusing `DuelSteps` and `ReleaseStakes`.
- `CloseStrandedTrade` publishes its own `Game::StrandedTradeClosed`, which nothing subscribes to: `Game::TradeCancelled` would reach the player stream and activity.

## Verification

**Commands:**
- `bin/rails test` -- expected: green
- `bundle exec packwerk check`, `bin/rubocop`, `script/check_*` -- expected: clean

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: 4 findings — high 0, medium 0, low 4, false 0, maybe-false 0
- findings:
  - `[low]` `[patch]` An `accepted` duel ended `cancelled` although the code counts it a challenge -- it now lapses.
  - `[low]` `[patch]` Two descriptive comments -- removed.
  - `[low]` `[patch]` Reservations asserted only for trade duels -- `assert_ended` now checks them for every case.
  - `[low]` `[patch]` Locale key out of order among `errors.game` -- moved beside the `trade_*` keys.

## Auto Run Result

Added `Game::EndSupersededDuel` and `Game::CloseStrandedTrade` (events `Game::DuelSuperseded`, `Game::StrandedTradeClosed`, no subscribers) for the switch task; `ReleaseStakes` accepts no acting player. Four low findings patched, none deferred or rejected; no follow-up review needed. Full `bin/rails test`, rubocop, packwerk and `script/check_*` run clean. System tests not run: no screen changed. Nothing calls the operations yet: the switch task is the next entry.
