---
title: 'A duel stores each seat''s placements, and the lanes columns and checks exist'
type: 'feature'
ticket: '5'
created: '2026-12-09'
status: 'built'
baseline_revision: '03551a59444475299e0a63b87827299f4645a467'
route: 'oneshot'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: true
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** The lanes duel has nowhere to store placements, its turn state or its seat bookkeeping, and the database does not hold its rules.

**Approach:** Expand migrations (checks added NOT VALID, validated in a following migration) and the `Game::DuelPlacement` model; no operation writes the new columns yet.

</intent-contract>

## Implementation Notes

Oneshot: schema-only change over a settled rule. Ten migrations from 20261209200000: the placements table (its checks and two unique indexes inline, being a new empty table), the four `game_duels` columns, the lanes, started-lanes and by-version score checks added NOT VALID then validated with `game_duels_scores_check` dropped, the three seat columns with their checks and their validation, the notice kind check with `your_turn` swapped in, and the drop of `game_deck_cards_eight_slots_check`. The started-lanes check reads snapshots as JSON arrays of 8 to 12 cards with draw orders of the same length. `Game::Duel` gains `placements`. `test/models/game/deck_test.rb` now asserts slots 1 to 12.

## Review Triage Log

Quick review: author-run verification only; a deeper pass is recommended for the check expressions.
