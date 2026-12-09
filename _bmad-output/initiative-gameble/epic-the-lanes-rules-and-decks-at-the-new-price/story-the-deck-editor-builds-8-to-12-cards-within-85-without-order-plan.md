---
title: 'The deck editor builds 8 to 12 cards within 85, without order'
type: 'feature'
ticket: '6'
created: '2026-12-09'
status: 'built'
baseline_revision: '42cf51f49'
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

**Problem:** The editor still builds an ordered line-up of eight with a front row, move controls and the shooting duel's figures, and shows no card cost.

**Approach:** A deck is up to 12 places (8 required) held dearest first, changed by add, swap and removal only, each refused in words past 85 or on a repeated game; the collection and the places carry a cost badge from `CardComponent`'s `cost` option; one line says what turn 1's budget lets the deck do.

</intent-contract>

## Implementation Notes

- `Game::Deck::SLOTS` is 1 to 12 and `Game::Deck::REQUIRED` 8: a deck is complete with its first 8 places filled (`EffectiveDeck.complete?`), `FrozenDeck` freezes the cards held, `DeckBuilder` still builds 8 until its own ticket. The deck list covers pad to 8.
- Editor state is a formation of cards sorted dearest first, packed from place 1; `lib/deck_editor.ts` holds `refusal`, `previewed`, `replaced`, `removed`, `mayRemove`. Rules (budget, places, required, turn 1 budget) come from the server as one Stimulus value.
- Selecting a place then a collection card (or the reverse, or a drag of a collection card onto a place) swaps; an empty place adds. `RETIRER` is offered only above 8 cards. The collection and each place show the cost the deck would have, or "Too expensive" / "Already in the deck".
- `lib/turn_fit.ts` counts pairs, trios and cards that fit alone; its Vitest reads `test/fixtures/files/lanes_duel_cases.json`.
- The sheet loses the radar and the hit, damage, dodge and riposte figures, the zones and their keys; the spread stays. Save stays as built (no autosave, no ANNULER).
- The editor shows a card's DEF as stored, not doubled (the assumption of the source text is not built).

## Review Triage Log

Quick review: author-run verification only; a deeper pass is recommended for the editor's interaction states and the drag on touch.
