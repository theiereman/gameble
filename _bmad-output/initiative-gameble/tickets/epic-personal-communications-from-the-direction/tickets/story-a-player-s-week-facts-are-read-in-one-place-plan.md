---
title: 'A player week facts are read in one place'
type: feature
ticket: '1'
created: '2026-12-16'
status: built
baseline_revision: 'f5f0607ff0a32c3bd44cf3cfeb146ae30b2f0792'
route: full
route_source: pinned
risk: high
review: thorough
review_source: pinned
lenses_ran: [blind-hunter, edge-case-hunter, verification-gap, intent-alignment]
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred:
  - summary: >-
      The listing rule is written in Game::PlayerWeekFacts and again in Fortune.listed, so they could drift.
    evidence: |-
      The privacy test covers private, banned, deleted, bot and friends-only players; no test compares the two rules directly.
    location: >-
      app/domains/game/app/queries/game/player_week_facts.rb
    severity: low
---

<intent-contract>

## Intent

**Traces:** R1

**Problem:** The personal Direction message needs one player's facts for the week, and nothing reads them together; reading them wrongly would expose a private player.

**Approach:** A game-domain query returns an immutable value of plain figures for the current player, built from the Chattomètre tallies, packs, daily bonus claims and accounts attributes, and nothing at all for a player the board would not list.

## Boundaries & Constraints

**Always:** A player not listed on the Chattomètre board (private, banned, deleted, bot) yields nil. The query takes the current player and never an id or token. The value holds no player name or id. No write.

**Never:** No UI, situation rules, templates or selection (later tickets of the epic). No raw SQL on another domain's tables.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R1 | Listed player with a tally | capsules this and last UTC week | counts per week, index, rank, ranked count | none |
| R1 | Week boundary | capsule at Sunday 23:59:59 vs Monday 00:00 UTC | counted in last week vs this week | none |
| R1 | No capsule this week | no tally this week | this-week count 0, index, rank, ranked count nil | none |
| R1 | Private, banned, deleted, bot, nil | any state | nil | none |
| R1 | Streak | claims on consecutive days up to today or yesterday | current length; a run of 7 or more ended 2 to 9 days ago gives its length as broken | none |
| R1 | Last seen | last_seen_at nil or set | nil or whole UTC days | none |
| R1 | Very rare card | epic or legendary drawn this week | the latest one's title in the locale, and its tier; nil when none | none |
| R1 | Unlucky weeks | consecutive weeks with negative index | count back from this week, or last week when this week has no tally | none |

</intent-contract>

## Code Map

- `app/domains/game/app/queries/game/fortune_standing.rb` -- index, rank, ranked count of the week; reuse
- `app/domains/game/app/models/game/fortune.rb` -- weekly tallies, `listed` privacy scope
- `app/domains/game/app/models/game/daily_bonus_claim.rb` -- claim days
- `app/domains/catalog/app/queries/catalog/card_season_tiers.rb`, `card_views.rb` -- tiers and titles
- `app/domains/game/app/queries/game/fortune_standing.rb` -- shape to follow for a query module

## Tasks & Acceptance

**Execution:**
- [x] `app/domains/game/app/queries/game/player_week_facts.rb` -- the query and its value
- [x] `app/domains/game/test/player_week_facts_test.rb` -- a test per fact, week boundaries, privacy

**Acceptance Criteria:**
- R1: WHEN a listed player is read, the system shall return one immutable value with each fact, nil where it does not exist.
- R1: WHEN the player is private, banned, deleted, a bot or nil, the system shall return nil.

## Implementation Notes

Very rare means epic or legendary. A broken streak is a run of 7 or more days whose last claim fell 2 to 9 days ago. Implemented directly by the build agent rather than a nested subagent.

## Plan Change Log

## Review Triage Log

### 2026-12-16 - Review pass
- verdicts: 29 findings - high 0, medium 1, low 5, false 6, maybe-false 0 (the rest rejected as negligible)
- findings:
  - `[medium]` `patch` newest very rare card without a title hides the fact - now falls back to the next nameable card, tested
  - `[low]` `patch` future claim days count as a streak - claims after today are ignored, tested
  - `[low]` `patch` negative days since last seen or age - clamped to zero, tested
  - `[low]` `defer` listing rule duplicated with Fortune.listed - recorded in deferred
  - `[low]` `reject` unbounded claim read, tier lookup over every card, capsules and standing read apart, 52-week cap - bounded by one player and one week, fix adds complexity
  - `[false]` `reject` week_of mid-week time, Date/Time key mismatch, missing locale keys, no consumer - week_of normalises to Monday and tests pass at a mid-week now; the ticket has no UI

## Verification

**Commands:**
- `bin/rails test app/domains/game/test/player_week_facts_test.rb` -- expected: pass
- `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `script/check_planning_references`, `script/check_file_sizes`, `script/check_cross_domain_sql` -- expected: pass

## Auto Run Result

Status: built
- Summary: Game::PlayerWeekFacts.call(player, locale:, now:) returns a frozen Facts value, or nil for a player the Chattomètre does not list.
- Files: app/domains/game/app/queries/game/player_week_facts.rb (query and value); app/domains/game/test/player_week_facts_test.rb (18 tests).
- Review: 3 patches applied (1 medium, 2 low), 1 deferred, the rest rejected as logged.
- Follow-up review recommendation: false
- Verification: player_week_facts_test 18 runs pass; rubocop, packwerk check, zeitwerk, check_file_sizes, check_planning_references, check_cross_domain_sql, check_package_todo clean.
- Residual risks: very rare is epic or above and broken-streak windows are choices to confirm.
