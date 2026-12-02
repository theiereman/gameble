---
title: 'The version-2 rules engine'
type: 'feature'
ticket: '1'
created: '2026-12-02'
status: 'built'
baseline_revision: ''
route: 'oneshot'
route_source: 'auto'
review: ''
review_source: ''
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** The shooting duel has no rules object: every later ticket (shots, view, bot, clock) needs one pure contract for values, hit roll, damage, riposte, exposed, skipped and passed turns, and the end.

**Approach:** A pure `Game::DuelRules::V2` (new file) with immutable state, one `apply(state, shot)`, a `replay`, and `figures` for every hand-and-target pair; `Game::DuelRules.for(version)` resolves it.

</intent-contract>

## Implementation Notes

Oneshot: one pure module of about 100 lines plus its test; a handoff would cost more than the code. The only edit to the alpha `duel_rules.rb` is the three-line `.for`.

## Verification

**Commands:**
- `bin/rails test test/domains/game/duel_rules_v2_test.rb` -- expected: pass

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 5 findings — high 0, medium 2, low 2, false 1
- findings:
  - `[low]` `patch` comments explaining internal rules — removed.
  - `[medium]` `patch` `lose` rewrote a finished duel — now raises `duel_over`; tested.
  - `[medium]` `patch` a non-integer roll passed `bad_roll` — now requires an Integer; tested.
  - `[low]` `reject` missing tests for seum on an exposed target and a double skip — the engine ignores seum without a roll; covered by the random duels' replay.
  - `[false]` `reject` `BUDGET` dead code — the deck stories read it as the only budget (the architecture's rule).
