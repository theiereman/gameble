---
title: 'Decks reserve nothing'
type: 'refactor'
ticket: '49.3'
created: '2026-12-02'
status: 'built'
baseline_revision: 'ec277559b15f545604cf65d76c53c97c9b92c932'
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

**Problem:** A deck still holds one copy per decked edition inside `game_holdings.reserved` and seven readers subtract that copy again, so a decked edition's last copy cannot be traded, sold or entrusted.

**Approach:** Deck operations stop touching `reserved`; every reader drops the deck share; `RemoveFromDecks` and its controller, route, dialogs and locale keys go; a rake step lowers `reserved` by 1 per decked edition (`reserved >= 1`) once per player under the bank lock and reports the rows it skips.

## Boundaries & Constraints

**Always:** `reserved` counts only trades and listings; deck add/remove/delete never change it; the step reads decks before anything deletes them and runs one player per transaction under the bank lock (`lock_bank`, `TradeLocks.holdings`); an operation publishes one event in its transaction.

**Never:** touch `game_duels`, seats, duel code or migrations; delete decks (the later deck-of-8 story does); build the Deck tag (a later story); add a migration; planning ids in code.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected | Error Handling |
|---|---|---|---|
| Decked last copy | quantity 1, reserved 0, in a deck | requestable in a trade, sellable to an order, reserved stays 0 | none |
| Step, normal | decked edition, reserved 1 | reserved 0, counted once per (player, edition) even in two decks | none |
| Step, drifted | decked edition, reserved 0 | row untouched, listed in the report | report names player and edition |

</intent-contract>

## Code Map

- `app/domains/game/app/operations/game/deck_steps.rb` -- drop `decked_elsewhere`, `free_copy`, `reserve_copy`, `release_copies`, `shift_reserved`; keep `lock_holdings` only if still used.
- `add_card_to_deck.rb`, `remove_card_from_deck.rb`, `delete_deck.rb` (same dir) -- stop reserving/releasing; AddCardToDeck keeps `owned`; the `:no_free_copy` failure, its `errors.game.no_free_copy` keys, `noFreeCopy` in `app/helpers/deck_editor_helper.rb` and the TS refusal path (`app/frontend/lib/deck_editor.ts`, test) go.
- `remove_from_decks.rb`, `app/controllers/deck_removals_controller.rb`, route `deck_removals` in `config/routes.rb`, `DeckPolicy#remove_card?`, `app/views/decks/_removal_dialog(s).html.erb`, `_holding.html.erb`, their renders in `trades/_board`, `trades/_draft_board`, `market/sales/new`, `deck_holding_helper.rb` removal helpers, `decks.removal.*` keys in en/fr, `app/frontend/styles/deck-holding.css` removal rules, `CardRemovedFromDecks` event -- remove (and whatever only they used).
- `queries/game/reserved_copies.rb` -- `reserved` splits only into on_sale and in_trade; drop `in_deck`, the decked join and `Reserved#in_deck`; callers `set_album_loading.rb`, `collection_grid_loading.rb`, `cards_controller.rb`, `views/library/_reserved.html.erb`, `card_details_helper.rb:81`, locales `library.grid.reserved.in_deck`, `card_details.reserved.in_deck`.
- `queries/game/held_copies.rb` -- drop `IN_DECK`, `in_deck`, `offerable` (free stays); `market/sellable_copies.rb` uses `quantity > reserved` only; `trades_helper.rb` (`reserved_elsewhere`, `offerable`, `decked?` tags), `trades_controller.rb`, `trade_proposals.rb`, `deck_editor.rb` (`held`, `decked_elsewhere`), `queries/game/decked_editions.rb` (delete).
- `operations/game/trade_steps.rb#requestable` -- offerable is plain `quantity`.
- Deck holding queries/helpers (`DeckHoldingLoading`, `deck_holding_*`) that exist only for the tag in trades and sales: leave if still read for names; remove only what the deletions orphan.
- Task: `app/domains/game/lib/tasks/game.rake` + a new `Game::ReleaseDeckReservations` (operation per player or a module with `call`) -- `UPDATE game_holdings SET reserved = reserved - 1 WHERE reserved >= 1` for each distinct (player, edition) in `game_deck_cards` joined to `game_decks`; returns the skipped (player_id, card_season_id) rows; the task prints them. Not idempotent by nature: say so in `desc`.
- Tests to rewrite or delete: `test/domains/game/{reserved_copies,held_copies,remove_from_decks,add_card_to_deck,remove_card_from_deck,delete_deck,trades_of}_test.rb`, `test/controllers/{deck_blocked_copies,collection_reserved_copies}_test.rb`, `test/helpers/card_details_helper_test.rb`, trade/sale tests that expect a deck block, `app/frontend/lib/trade_board_markup.test.ts`, system tests touching removal dialogs (grep `removal`).

## Tasks & Acceptance

**Execution:**
- [ ] Remove the deck share from every reader and operation above, delete the removal flow, fix locales (en and fr, `i18n-tasks`).
- [ ] Add the release step, rake task and its test (lowers once, counts an edition in two decks once, reports a holding at 0).
- [ ] Add the tests: decked last copy requestable in a trade (`ProposeTrade`) and sold to an order, `reserved` unchanged by deck add/remove/delete.

**Acceptance Criteria:**
- Given a decked edition with one copy and reserved 0, when its owner is asked for it in a trade or sells it to an order, then it succeeds and reserved is unchanged.
- Given decks holding an edition with reserved 1, when the step runs, then reserved is 0; a holding at 0 stays 0 and is reported.
- Given the app, then `grep -rn "RemoveFromDecks\|DeckedEditions\|reserve_copy" app test` finds nothing.

## Implementation Notes

## Plan Change Log

## Review Triage Log

### 2026-12-02 - Review pass
- verdicts: 3 findings - high 0, medium 1, low 2, false 0, maybe-false 0
- findings:
  - `[low]` `[patch]` stale "a copy a deck holds is not offered" comment in entrustable_copies.rb - comment reworded.
  - `[medium]` `[patch]` ReleaseDeckReservations read the deck pairs before the per-player lock - now lists players, then reads each player's deck cards inside the transaction after the bank lock.
  - `[low]` `[reject]` no direct test of SellableCopies/EntrustableCopies for a decked last copy - the sale-grid and entrust-grid controller tests assert it; a unit test adds nothing.

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test` -- pass
- `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `npm run test:js`, `npm run format:check`, `bundle exec i18n-tasks health`, `script/check_file_sizes`, `script/check_planning_references` -- pass
- system tests of touched files only (trades, market sales, decks) -- pass

## Auto Run Result

- Summary: decks no longer touch `reserved`; every reader dropped the deck share; RemoveFromDecks, its controller, route, policy, dialogs and locale keys are gone; `Game::ReleaseDeckReservations` and rake `game:release_deck_reservations` lower `reserved` once per decked edition and report skipped rows.
- Review: patches 2 (1 medium, 1 low), deferred 0, rejected 1 (low, covered by controller tests). followup_review_recommended false.
- Verification: full `PARALLEL_WORKERS=4 bin/rails test` 6690 runs 0 failures (before the patch; touched tests rerun after), vitest, format, lint:css, packwerk, zeitwerk, file sizes, planning refs, rubocop, two touched system files pass.
- Residual risks: the step is not idempotent (run once, before alpha decks are deleted); trades and sales still show the "in a deck" tag, to be redone by the Deck tag story.
