---
title: 'The practice bot plays the lanes duel'
type: 'feature'
ticket: '10'
created: '2026-12-10'
status: built
baseline_revision: '1681364b2'
route: 'oneshot'
route_source: 'pinned'
review: 'none'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/AGENTS.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** A lanes practice duel waits forever after the player's placement: the bot job only knows the shooting duel, and a past-deadline practice duel re-queues that job for nothing.

**Approach:** A pure lanes planner picks the bot's placement from its own seat's view, trying with the engine's reveal what the refusal allows, the look ahead counting wear. `Game::DuelBotJob` dispatches by kind to `Game::PlaceBotCards(token:, turn:)`, which plans outside any transaction, then locks, rechecks and applies as `Game::PlaceCards` does. The practice board is the live one with no clock, "Deck drawn from the catalog" under the bot's name and a result that says it counts for nothing.

</intent-contract>

## Implementation Notes

- Oneshot (pinned): the caller asked for the work to be done in this session, without an implementing subagent.
- `Game::LanesPlanner` is the lanes planner; `Game::DuelPlacing` holds what `PlaceCards` and `PlaceBotCards` share. `BotDeck.pick` became public so the seeded test draws decks with no database.
- Measured: 92.0 to 93.1 % wins against random legal play over 2,000 seeded duels (four slices of 500, each held to 85 %); 69.3 % over 200 duels against the whole budget on a new lane each turn, which the mockup's planner lost; 9 ms for a first turn (30 placements). The seeded test costs about 70 s of one worker.

## Plan Change Log

## Review Triage Log

## Verification

**Commands:**
- `bin/rails test` and the new system test, on `gameble_test_lanes` -- green
- rubocop, packwerk, `zeitwerk:check`, every `script/check_*` -- clean

## Auto Run Result

Status: built. Full `bin/rails test` green (7529 runs), the new system test green, rubocop, packwerk, zeitwerk and `script/check_*` clean. No review (pinned `none`).
