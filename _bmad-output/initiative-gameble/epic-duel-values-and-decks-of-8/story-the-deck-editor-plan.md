---
title: 'The deck editor'
type: 'feature'
ticket: '49.6'
created: '2026-12-02'
status: 'in-review'
baseline_revision: '6c4af46948fd91e6ccc6ece47b1de7a3a874e426'
route: 'oneshot'
route_source: 'pinned'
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

**Problem:** The deck editor is still the 12-slot alpha editor (tap to add or remove, client state with queued creates); decks of 8 need swaps within the budget of 90 and moves in the queue, one change at a time.

**Approach:** Rebuild it as the queue-of-8 editor: the budget bar and status line with ANNULER, drag to reorder, drag from the collection to swap, two-tap swap, a bar of AVANCER and RECULER, each change saved at once through `Game::SwapDeckCard` and `Game::MoveDeckCard`; the first change to a game deck stores its cards and sets `edited_at`; the first-change JSON create leaves.

</intent-contract>

## Implementation Notes

Oneshot, pinned by the caller. The server is authoritative: each change answers the eight places and the client re-renders from faces it already holds. ANNULER sends the inverse change (swap back, move back, blank to empty). The collection is a turbo-frame paged by `DeckCollectionsController`; sort lives in the frame. `AddCardToDeck` and `RemoveCardFromDeck` stay for test setup but no longer have a route.

## Plan Change Log

## Review Triage Log

### 2026-12-02 - Review pass
- verdicts: 6 findings - high 0, medium 2, low 3, false 0, maybe-false 0 (1 no-defect note)
- findings:
  - `[medium]` `patch` entry holding the roving tab stop can be hidden by the narrowing - `restyleEntries` re-roves to a visible entry.
  - `[medium]` `patch` stale places after a server refusal - a refusal now reloads the editor.
  - `[low]` `patch` ANNULER lost when the inverse change fails - the undo is restored on failure.
  - `[low]` `reject` busy flag set inside save - nothing yields before it, no reachable defect.
  - `[low]` `reject` 403 versus 404 tells a deck token exists - same as the existing show and update behaviour, tokens are 24 random characters.
  - `[low]` `reject` params coercion - the reviewer found it safe (place_not_found, card_not_owned).

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test test/domains/game test/controllers test/policies test/models test/helpers`, `bin/rails test test/system/deck_editor_test.rb` (one worker), `npm run test:js`, `npm run format:check`, `npm run lint:css`, `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `script/check_file_sizes`, `script/check_planning_references`
