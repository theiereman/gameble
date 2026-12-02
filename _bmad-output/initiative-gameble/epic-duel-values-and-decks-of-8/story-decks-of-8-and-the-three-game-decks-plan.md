---
title: 'Decks of 8 and the three game decks'
type: 'feature'
ticket: '49.4'
created: '2026-12-02'
status: 'built'
baseline_revision: '673d402c0fb2ed3330f1303ce6f86603f784bf04'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: [quick]
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Decks are 12 slots with no budget and no recipe; no code builds a deck from a collection, and a player has no ready decks.

**Approach:** `game_decks` gains `recipe` and `edited_at`, the slot check becomes 1 to 8 (NOT VALID); a pure `Game::DeckBuilder` (knapsack per recipe) and `Game::EffectiveDeck` read decks; the `PlayerRegistered` handler and a per-player rake step (release alpha reservation, delete alpha decks, create the three game deck rows) create the game decks.

## Boundaries & Constraints

**Always:** budget is `Game::DuelRules::V2::BUDGET` (90), size 8; a card costs `duel_attack + duel_defence`; each game (`card_id`) once; an edition without `duel_attack` never enters; same candidates always give the same deck (candidates sorted by card-season id, ties by lowest id); order shields first (DEF desc, then id); fewer than 8 eligible games, or no 8 within budget, builds nothing; game deck rows are created once per player, a deleted one never comes back; one event per operation, inside its transaction; one player per transaction under the bank lock; migrations in the 20261202130000 series, schema regenerated as AGENTS.md says; en and fr locale keys.

**Never:** commit, stage, stash, reset or checkout anything (the parent commits); edit files other sessions changed (git status shows unrelated modified/untracked files under spec-gameble, ux-gameble, announcement files, epic-exotic-cards, epic-duels-alpha, forge-social-1-5); run the whole system suite (touched system files only); touch duel code, `game_duels`, the bot; build the editor UI, deck list rendering of game decks or the Deck tag (later stories); planning ids in code; run `i18n-tasks normalize`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected | Error Handling |
|---|---|---|---|
| Same collection twice | same candidates, any input order | identical 8 ids | none |
| Budget | any collection | cost sum <= 90, no game twice, 8 ids or none | none |
| Fewer than 8 games | 7 eligible games | `[]` | none |
| Edited deck, card gone | stored edition not owned, other edition of the game owned and fits | lowest fitting id takes the place | none |
| Edited deck, nothing fits | no owned edition of that game fits | place is `nil`, deck incomplete | none |
| Step | player with alpha decks, reserved 1 on a decked edition | reserved 0, alpha decks deleted, 3 game deck rows (stars, cults, balanced), once | skipped holdings reported |
| New player | `PlayerRegistered` | 3 game deck rows | none |

</intent-contract>

## Code Map

- `db/migrate/20261202130000_add_recipe_and_edited_at_to_game_decks.rb` -- columns `recipe` (string null), `edited_at` (datetime null), recipe check NOT VALID; `20261202130001_add_eight_slot_check_to_game_deck_cards.rb` -- slot 1..8 NOT VALID (old 1..12 check stays for the contract release); `20261202130002_validate_game_deck_recipe_check.rb`; regenerate `db/schema.rb`.
- `app/domains/game/app/models/game/deck.rb` -- `SLOTS = (1..8)`, `RECIPES = %w[stars cults balanced]`; fix every reader of the 12 (grep `SLOTS`, `12`).
- `app/domains/game/app/models/game/deck_builder.rb` -- pure: `DeckBuilder.call(recipe, candidates)` -> ordered card-season ids; `Candidate = Data.define(:card_season_id, :card_id, :attack, :defence)`; group knapsack (one edition per game, count <= 8, cost <= 90), score stars (ATQ, then DEF), cults (DEF, then ATQ), balanced (ATQ + DEF).
- `app/domains/game/app/queries/game/owned_candidates.rb` -- the player's owned (quantity > 0) editions with duel values as Candidates.
- `app/domains/game/app/models/game/effective_deck.rb` -- `EffectiveDeck.for(deck, candidates)` -> 8 entries (card-season id or nil), `complete?`; game deck (recipe, no `edited_at`) through DeckBuilder, edited deck as stored with replacement rule.
- `app/domains/game/app/operations/game/create_game_decks.rb` (+ event `GameDecksCreated`) -- creates the three rows when the player has no deck, names from locale keys (en/fr), under bank lock; handler `PlayerRegistered` calls it.
- `app/domains/game/app/operations/game/replace_alpha_decks.rb` -- per player in one transaction under the bank lock: release reservations (reuse `ReleaseDeckReservations`), delete decks, create game decks; rake `game:replace_alpha_decks` loops players (banned included, like the backfills), prints skipped, replaces `game:release_deck_reservations` (update its test and the module's API accordingly).
- `LastUsedDeck` no longer exists in develop (removed with the Top Trump play): nothing to change.
- Tests: DeckBuilder property tests (determinism over shuffles, within 90, no game twice, <8 games none), EffectiveDeck, CreateGameDecks, handler, the step; fix tests that assume 12 slots.

## Tasks & Acceptance

**Execution:**
- [ ] Migrations, schema, `Deck` constants.
- [ ] DeckBuilder, OwnedCandidates, EffectiveDeck and tests; measure DeckBuilder on a 2,000-game collection and note the figure in Implementation Notes.
- [ ] CreateGameDecks, handler, ReplaceAlphaDecks, rake task, locale keys, tests.

**Acceptance Criteria:**
- Given the same collection in any order, when decks are built, then the three decks are identical, each within 90 with no game twice; with 7 eligible games none.
- Given a fixture with alpha decks, when the step runs, then its decks are deleted, reserved lowered, and three game deck rows exist.
- Given a new player, then three game deck rows exist.

## Implementation Notes

DeckBuilder on a 2,000-game collection: about 1.2 s. The old `release_deck_reservations` test was removed with the task it covered; `game_decks_test.rb` covers the replacement step. The editor frontend and its locale strings counted 12 slots; they now count 8. The schema was regenerated on Postgres 18, which rewrites two other check constraints' text.

## Plan Change Log

## Review Triage Log

- Stale 12-slot system test and css comment: patched (also the editor `SLOT_COUNT`, locale counts and vitest the reviewer missed).
- Rake description wrongly said not idempotent: patched.
- Game deck rerun for a player with no decks recreates them: accepted, the step runs once at deploy.
- Deleted players keep alpha decks: dismissed, accounts deletion owns that.

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test` (needs `docker compose up -d` and `npm install`), `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `npm run test:js`, `npm run format:check`, `bundle exec i18n-tasks health`, `script/check_file_sizes`, `script/check_planning_references`, rubocop; system tests of touched files only.

## Auto Run Result

Built. Unit suite, vitest, packwerk, zeitwerk, i18n-tasks, file sizes, planning references pass; deck editor system file passes.
