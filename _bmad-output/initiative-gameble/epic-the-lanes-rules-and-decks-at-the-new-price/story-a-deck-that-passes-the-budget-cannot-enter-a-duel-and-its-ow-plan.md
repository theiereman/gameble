---
title: 'A deck that passes the budget cannot enter a duel, and its owner sees why'
type: 'feature'
ticket: '7'
created: '2026-12-09'
status: 'built'
baseline_revision: '76d5ea930'
route: 'full'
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

**Problem:** A deck saved under an earlier price can cost more than the budget under the rules in force, yet it enters duels and nothing tells its owner.

**Approach:** `FrozenDeck.for` prices the deck under the rules it is given and fails `:deck_over_budget`; the listing, the deck list, both challenge sheets and the editor carry the over-budget state, stored nowhere.

</intent-contract>

## Implementation Notes

- `FrozenDeck.for(player, deck_token:, rules:)` fails `:deck_over_budget` when the chosen deck, or with none chosen every complete deck, costs more than `rules.deck_budget`, and `:deck_incomplete` only when no deck is complete. The four start operations pass the refusal on through `step`; `Game::Operation.failure_message` interpolates the budget.
- `PlayerDecks.listing` holds each deck's cards dearest first and `over_budget`; the deck list shows them (8 covers at least, six columns on a phone) and the row reads "Over budget · n / 85" with the points to remove.
- `DuelChallengeSheet#ready?` is true once any deck is complete, so a player whose decks are all over budget still opens the sheet and sees each deck unavailable; the deck is a disabled radio with "Deck over budget".
- The editor: a swap that lowers the cost is accepted while the deck is over, an addition refused, Save disabled with the points to remove in words.
- The practice duel's button follows `ready?` too: a player with only over-budget decks gets the refusal in words.

## Review Triage Log

Quick review: author-run verification only; a deeper pass is recommended for the editor's over-budget states and the received-challenge sheet in a browser.
