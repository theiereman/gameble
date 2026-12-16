---
title: 'The three game decks are rebuilt under the new price'
type: 'feature'
ticket: '8'
created: '2026-12-10'
status: 'done'
baseline_revision: 'e5a6b45150a5c1eec0d1da41e6cac2909e47b7a3'
route: 'oneshot'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
followup_review_recommended: true
context: []
warnings: []
deferred:
  - summary: >-
      The deck editor controller is over the file size limit, so CI refuses the branch.
    evidence: |-
      script/check_file_sizes reports 403 lines for a limit of 400; the file was not touched by this ticket.
    location: >-
      app/frontend/controllers/deck_editor_controller.ts
    severity: medium
---

<intent-contract>

## Intent

**Problem:** The game decks are still built as 8 cards ordered by shields, under recipes that predate the new price.

**Approach:** `DeckBuilder` builds each recipe (stars offensive, balanced, cults defensive) under the rules in force, 8 to 12 cards within the budget of 85, each game once, ties by card-season id; `CreateGameDecks` uses it; `Game::RebuildGameDecks(player:)` rewrites the card rows of unedited game decks under the bank lock, keeps the rows of a recipe that can no longer be fielded, publishes `Game::GameDecksRebuilt` and reports the player's over-budget decks.

</intent-contract>

## Implementation Notes

- Oneshot: finishes an interrupted build whose diff was already mostly written.
- Recipes, data of version 3 (`DuelRules::V3::GAME_DECKS`): stars 8 cards costing at most 15, weights ATQ 100 / DEF 1; balanced 10 cards costing at most 13, weights ATQ 4 / DEF 5; cults 9 cards costing at most 14, weights ATQ 1 / DEF 100.
- A recipe's cards have a cost ceiling and no floor: a floor refused every deck to a collection of cheap cards. Each recipe takes its size, more (up to 12) when the dearest cards of that many cannot spend the budget, fewer (down to 8) when the cheapest do not fit it; among equal totals the dearer deck wins, then the lower card-season ids. A collection is fieldable when all three recipes are.
- On a collection holding every pair of values the decks total ATQ/DEF 77/8, 65/20 and 31/45, each costing 85.
- Balanced weights: DEF priced 1, 2, 4, 5, 6 makes a linear objective settle on one DEF per card; only a DEF weight between 1 and 4/3 times the ATQ weight settles on DEF 2. At 3/4 the balanced deck came out more defensive than cults.
- The rebuild leaves a deck whose cards would not change, so a second run publishes nothing.
- `BotDeck` still draws 8 cards: it belongs to the start of a lanes duel.

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: 4 findings — high 0, medium 2, low 2, false 0, maybe-false 0
- findings:
  - `[medium]` `[patch]` Cost floors refused every game deck to a collection of cheap cards — floors removed, ceilings kept.
  - `[low]` `[patch]` The no-deck message was false under the floors — true again without them, no locale change.
  - `[medium]` `[patch]` Fixed sizes left budget unspent that more cards would use — a recipe now takes up to 12 when its dearest cards cannot spend the budget.
  - `[low]` `[patch]` New comments stated no external constraint — removed.

## Verification

**Commands:**
- `bin/rails test test/domains/game test/controllers/decks_controller_test.rb test/controllers/duels_controller_test.rb` -- expected: no failure
- `bin/rails test test/system/deck_editor_test.rb test/system/duels_test.rb` -- expected: no failure
- `bin/rubocop app/domains/game test/domains/game`, `bundle exec packwerk check`, `script/check_planning_references`, `bin/rails zeitwerk:check` -- expected: clean

## Auto Run Result

The three game decks are built under version 3's recipes and `Game::RebuildGameDecks` rewrites the unedited ones.

Files changed:
- `app/domains/game/app/models/game/deck_builder.rb`: recipe-driven knapsack, sizes 8 to 12.
- `app/domains/game/app/models/game/duel_rules/v3.rb`: the three recipes as data.
- `app/domains/game/app/operations/game/deck_steps.rb`: card-row writing shared with the rebuild.
- `app/domains/game/app/operations/game/rebuild_game_decks.rb`, `app/domains/game/app/events/game/game_decks_rebuilt.rb`: the rebuild and its event.
- `test/domains/game/`: builder, game decks, save deck and rebuild tests.

Review: 4 patches (2 medium, 2 low), none rejected. Follow-up review recommended: the sizing rule changed after the review and no second reader saw it.

Verification: domain game plus decks and duels controller tests, 2656 runs, 0 failures; deck editor and duels system tests, 14 runs, 0 failures; rubocop, packwerk, zeitwerk, planning references clean. `script/check_file_sizes` fails only on the deferred controller.

Residual risks: the balance of the three recipes was not simulated against each other; building from a 2,000-game collection takes under 2 s per recipe.
