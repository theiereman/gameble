---
title: 'Every rules version is reached through one entry, and a duel keeps the version it started under'
type: 'feature'
ticket: 3
created: '2026-12-09'
status: 'built'
baseline_revision: 'b4f12a4a1'
route: 'oneshot'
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

`Game::DuelRules.for(version)` resolves versions 1, 2 and 3; `DuelRules.current` (2 here) is the version new duels take; each version has a `KIND` (`rounds`, `shooting`, `lanes`), read by `Duel#kind`; the direct names of the shooting rules moved behind `DuelRules.shooting`. A challenge and a practice take `DuelRules.current`; accepting, passing, shooting, the bot's shot, the forfeit, the reminder and the overdue pass refuse a duel of another version with `:superseded`, while the removal, ending and lapse steps still end any version. A test refuses `DuelRules::V<n>` named outside the rules.

## Notes

- Version 1 stays the class `Game::DuelRules` itself; it did not move to a `V1` module.
- Cancelling, refusing and lapsing a challenge stay open to a duel of another version, since they end rather than play it.
- `DuelRules.current` stays 2; turning it to 3 belongs to the next entry.

## Suggested Review Order

1. `app/domains/game/app/models/game/duel_rules.rb`
2. `app/domains/game/app/operations/game/duel_shooting.rb`
3. `test/domains/game/duel_rules_entry_test.rb`
