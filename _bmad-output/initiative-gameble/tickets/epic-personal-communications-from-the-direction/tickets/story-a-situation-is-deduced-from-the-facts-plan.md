---
title: 'A situation is deduced from the facts'
type: feature
ticket: '2'
created: '2026-12-16'
status: built
baseline_revision: 'd49ae245320130a6037e587850af32aabfd0d7d9'
route: full
route_source: pinned
risk: medium
review: quick
review_source: pinned
lenses_ran: [self-review]
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Traces:** R2

**Problem:** Facts alone cannot pick a message; a fixed rule must map them to one of fourteen situations.

**Approach:** A pure game-domain query maps a `Game::PlayerWeekFacts::Facts` value to a situation symbol, or nil, by a fixed precedence over named thresholds.

## Boundaries & Constraints

**Always:** No I/O, no randomness; thresholds are named constants in `Game::PlayerSituation`; nil facts give nil.

**Never:** No templates, selection or UI (later tickets of the epic).

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R2 | Each situation | facts at its threshold | its symbol | none |
| R2 | Just outside | facts one step beyond the threshold | not that symbol | none |
| R2 | Two apply | facts matching several | the first in precedence | none |
| R2 | None applies, nil facts | quiet week, nil | nil | none |

</intent-contract>

## Code Map

- `app/domains/game/app/queries/game/player_week_facts.rb` -- the Facts value; gains `broken_streak_ended_days_ago`
- `app/domains/game/app/queries/game/player_situation.rb` -- the rules and thresholds

## Tasks & Acceptance

**Execution:**
- [x] `app/domains/game/app/queries/game/player_week_facts.rb` -- add the days since the broken streak's last claim
- [x] `app/domains/game/app/queries/game/player_situation.rb` -- constants, precedence, one predicate per situation
- [x] `app/domains/game/test/player_situation_test.rb` -- per situation inside and outside, precedence, nil

**Acceptance Criteria:**
- R2: WHEN facts meet a situation's threshold, the system shall return that situation, and not at one step outside it.
- R2: WHEN several situations apply, the system shall return the first in the precedence; WHEN none applies, nil.

## Implementation Notes

Top of the ranking is rank at most max(1, ranked_count / 10). Middle third is rank*3 > count and rank*3 <= 2*count. A missing index (no capsule this week) never matches an index rule. Implemented directly by the build agent; quick review was a self-review of the rules against the decided thresholds.

## Plan Change Log

## Review Triage Log

### 2026-12-16 - Quick self-review
- verdicts: 0 high, 0 medium, 0 low
- Rules checked against the decided thresholds and precedence; boundary tests cover each.

## Verification

**Commands:**
- `bin/rails test app/domains/game/test/player_situation_test.rb app/domains/game/test/player_week_facts_test.rb` -- expected: pass
- `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `script/check_planning_references`, `script/check_file_sizes`, `script/check_cross_domain_sql` -- expected: pass

## Auto Run Result

Status: built
- Summary: Game::PlayerSituation.call(facts) returns one of fourteen symbols or nil.
- Files: player_situation.rb, player_week_facts.rb (one field added), their tests.
- Follow-up review recommendation: false
- Verification: 34 tests pass; rubocop, packwerk, zeitwerk, size, planning-reference and cross-domain-sql checks clean.
