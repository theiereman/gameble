---
title: 'Streak situations fire for more players'
type: feature
ticket: '7'
created: '2026-12-16'
status: done
baseline_revision: '3929b14c070e44f6a5ebafda3ec6f13f09d2dc4c'
route: full
route_source: pinned
risk: low
review: quick
review_source: pinned
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** A broken streak fired only when the run ended exactly 2 days ago and a long streak only from 30 days, so few players got these messages.

**Approach:** Widen the broken streak to runs of at least 7 days that ended 2 to 4 days ago, and the long streak to 14 days, leaving precedence unchanged.

## Boundaries & Constraints

**Never:** change the precedence order, the facts, or message texts.

</intent-contract>

## Code Map

- `app/domains/game/app/queries/game/player_situation.rb` -- named bounds and predicates
- `app/domains/game/app/queries/game/player_week_facts.rb` -- already reports a broken streak up to 9 days ago; unchanged

## Tasks & Acceptance

**Execution:**
- [x] `app/domains/game/app/queries/game/player_situation.rb` -- range of 2..4 days for the end, long streak at 14
- [x] `app/domains/game/test/player_situation_test.rb` -- each bound one day below and at it

**Acceptance Criteria:**
- WHEN a run of 7 days or more ended 2, 3 or 4 days ago, the situation shall be broken_streak, and not at 1 or 5 days or with a run of 6.
- WHEN the daily bonus streak is 14 or more, the situation shall be long_streak, and not at 13.

## Verification

**Commands:**
- `bin/rails test app/domains/game/test/player_situation_test.rb` -- expected: pass

## Auto Run Result

Status: done
