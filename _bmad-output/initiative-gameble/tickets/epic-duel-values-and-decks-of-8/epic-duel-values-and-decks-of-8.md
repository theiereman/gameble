---
tracker_id: ""
key: ""
type: epic
title: "Duel values on every card and decks of 8"
parent: initiative-gameble
status: done
covers: ["CAP-39", "CAP-40", "CAP-49", "CAP-7"]
after: []
assignee: ""
risk: high
estimate: ""
estimate_basis: ""
---

# Duel values on every card and decks of 8

## Description

Every card face shows its ATQ and DEF, computed once when a season is published, and every player has decks of 8 within the budget of 90 that never block a copy: the three game decks built from the collection, edited in a frictionless editor, and incomplete only when a card leaves and nothing of the same game can take its place. It replaces the alpha's duel stats and 12-card decks.

## Outcome

A player opens their decks and finds three playable decks built from their own collection, with ATQ and DEF readable on every card; the signal is the spec's duel beta success line, starting with decks edited per player.

## Requirements

- R1 (CAP-39) — Every card-season with a review count has ATQ 1 to 10 (the decile of its review count) and DEF 1 to 5 (the decile of its % positive, halved and rounded up), equal values sharing the decile of their middle rank, written by `PublishSeason` and never changed; an edition without one has neither. (duel-rules.md, Cards; AD-53)
- R2 (CAP-7, CAP-39) — Every card face shows ATQ left and DEF right over a dark gradient at its foot (A2); the card detail adds the raw figures ("1 644 avis · 86 % positives"); an edition without values shows "—". (DESIGN.md, Duel values on the face; EXPERIENCE.md, Duel values)
- R3 (CAP-40) — A deck is 8 owned cards in queue order, each game once, costing ATQ + DEF within the budget of 90; an edition without ATQ never enters. (duel-rules.md, Decks; AD-52)
- R4 (CAP-40) — Each player has the three game decks Les stars, Les cultes and L'équilibré, built from the collection shields first, the same collection always giving the same deck, until the player edits one; a deleted one never comes back; fewer than 8 eligible games give no deck. (duel-rules.md, Decks; AD-52)
- R5 (CAP-40, CAP-49) — Up to the player's deck limit; a new deck starts from a recipe or a copy, never empty; decks are renamed and deleted. (EXPERIENCE.md, Deck list)
- R6 (CAP-40) — The editor changes one thing at a time with no friction: drag to reorder as in the vitrine, drag from the collection to swap, two taps to swap, ANNULER, each change saved at once. (EXPERIENCE.md, Deck editor; DESIGN.md, Deck editor C1)
- R7 (CAP-40) — A deck never blocks a copy; the trade picker, Confier, Mettre en vente and the player's listings tag a decked copy "DECK", "Dans : <decks>", and "Laisse un trou dans <decks>" when taking it leaves a deck incomplete. (EXPERIENCE.md, Deck tag)
- R8 (CAP-40) — A card that leaves the collection leaves its edited decks: another owned edition of the game takes its place within budget, else the place stays empty, the deck shows "À compléter · <n> / 8" and cannot duel until filled. (duel-rules.md, Decks; EXPERIENCE.md, Incomplete deck)
- R9 (CAP-39) — The alpha's duel stats leave: `game_duel_stats` unread, its job, recurring entries, boot task, Monday feed entry and editor arrows gone; with them the Top Trump play, while version-1 duels stay readable. (AD-53, AD-54)
- R10 (CAP-40) — The deploy step's deck and value parts run in AD-70's order: the alpha deck share released, alpha decks deleted, game deck rows created, every published season's values computed. (AD-70)

## Done when

1. Every published card-season with a review count carries ATQ 1 to 10 and DEF 1 to 5 that match `duel-rules.md`'s deciles, shown on every card face (A2) and the card detail; an edition without a review count shows "—".
2. A player's deck list shows the three game decks built from their collection (or the No deck state with fewer than 8 eligible games), and the same collection always gives the same decks.
3. In the editor a player swaps and reorders by drag or two taps, every change saves at once, ANNULER reverses it, and no edit can pass the budget of 90 or put a game twice.
4. A decked edition's last copy can be traded, sold and entrusted with `reserved` unchanged; afterwards the deck shows "À compléter · 7 / 8" unless another edition of the game fits, and the Deck tag warned "Laisse un trou" before.
5. The deploy step's deck and value parts (alpha deck share released, alpha decks deleted, game deck rows created, every season's values computed) run on a copy of production data with no holding left with a deck reservation.

## Boundaries

Decks and duel values only (`Catalog` card-season columns, `Game` decks, the deck screens, the Deck tag). Not the duel itself (epic 50), not stakes (epic 52). The alpha's `game_duel_stats` stops being read here; its table is dropped by the contract release (epic 53).

## References

- parent — _bmad-output/initiative-gameble/initiative-gameble.md
- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-7, CAP-39, CAP-40, CAP-49
- spec — _bmad-output/initiative-gameble/spec-gameble/duel-rules.md, Cards, Decks
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-52, AD-53, AD-62, AD-70
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Duels (Deck list, Deck editor, Deck tag, Duel values, Incomplete deck, Game deck); DESIGN.md, Duels
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-reality-duel-beta.md, the brownfield readers this epic changes

## Notes

- Decision (2026-12-02, author): the Top Trump play leaves develop in entry 2 rather than being adapted to decks of 8; develop has no playable duel until epic 50.
- Decision (2026-12-02): entry 1 is the tracer bullet (catalog to card face); entry 1 can run beside 2 and 3; entries 3 to 8 are one lane on the deck code.
- Decision (2026-12-02, author): the duel beta is built directly on `develop`; no release leaves `develop` until the five beta epics (49 to 53) are done, and a fix in between ships from a branch cut from the last tag.
- Decision (2026-12-02, author): the beta ships in the 1.4 line (release 1.4.x), in AD-70's order.
- Decision (2026-12-08): the lanes duel (rules version 3) replaces the shooting duel (change-lanes-duel, approved by the author). Entries 4, 5 and 6 are superseded in part by epic 57: entry 4's recipes, "shields first" and the cost ATQ + DEF within 90 by 57.4 (the cost and the budget come from the rules in force) and 57.8 (the three game decks rebuilt under the new price); entry 5's "Coût n / 90" by 57.4, and the deck list gains the over-budget mark in 57.7; entry 6's reorder, its queue order and its budget of 90 by 57.6 (a deck has no order). ATQ and DEF, decks of 8, their storage, `EffectiveDeck`, `SaveDeck`, the Deck tag and decks that reserve nothing stand. R3, R4 and R6 hold as amended there, and Done when 3 (the reorder and the budget of 90) no longer holds as written.
