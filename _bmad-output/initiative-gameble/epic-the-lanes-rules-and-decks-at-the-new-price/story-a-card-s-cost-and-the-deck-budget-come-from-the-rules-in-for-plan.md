---
title: 'A card''s cost and the deck budget come from the rules in force'
type: 'feature'
ticket: 4
created: '2026-12-09'
status: 'built'
baseline_revision: 'a34384c25'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
review_loop_iteration: 0
followup_review_recommended: true
context: []
warnings: []
deferred: []
---

## Intent

`DuelRules.current` is 3 and `DuelRules.in_force` is the rules a new duel starts under. A card's cost (`cost(attack, defence)`) and the deck budget (`deck_budget`) are read from them everywhere: the deck builder, the bot's deck, the effective deck, the deck save, the deck list and challenge sheets, the editor (budget and the average card's cost handed to the page), the deck stats (the dodge no longer reads a front row, on the server and in the browser). The 90 left the locale strings, which take the budget as a value. Until the start of a lanes duel is built, ChallengeFriend, ChallengeFromTrade, AcceptChallenge and StartPracticeDuel fail with `duel_start_unavailable` and write no duel.

## Notes

- Version 2 answers `cost` and `deck_budget` too (the sum and 90); version 1 has no deck and answers neither.
- Accepting a challenge started under version 2 still fails `superseded` first; `duel_start_unavailable` follows it.
- Shooting duel tests run under version 2 through `ShootingRulesInForce` (set up by `ShootingDuels`, or called by `under_shooting_rules`).
- The shooting challenge preview still orders the foe's faces by attack plus defence: it is a display order of a version-2 duel, not a price.
- A deck's cards are stored in order of edition id, no longer shields first; the editor's formation zones are left to the deck-editor entries.

## Suggested Review Order

1. `app/domains/game/app/models/game/duel_rules.rb`
2. `app/domains/game/app/models/game/deck_builder.rb`
3. `app/domains/game/app/operations/game/duel_shooting.rb`
4. `test/support/shooting_rules_in_force.rb`
