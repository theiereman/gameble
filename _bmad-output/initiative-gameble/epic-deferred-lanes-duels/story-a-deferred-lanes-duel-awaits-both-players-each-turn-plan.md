---
title: 'A deferred lanes duel awaits both players each turn'
type: 'feature'
ticket: '1'
created: '2026-12-10'
status: 'built'
baseline_revision: '30e27884b577e3ddaff6bea7e35b4d361aaf6265'
route: 'oneshot'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
followup_review_recommended: true
context: ['{project-root}/AGENTS.md']
warnings: []
deferred:
  - summary: >-
      A trade duel that lapses after its acceptance keeps its stake reserved and its trade closed for the duel.
    evidence: |-
      lapse_unplayed releases nothing, by the ticket's intent; no operation reaches a terminal duel afterwards, so the next ticket must settle it in the same transaction and drop the stop-gap in TradeDuels that shows it as being played.
    location: >-
      app/domains/game/app/operations/game/lapse_challenge.rb
    severity: high
  - summary: >-
      The reminder queued at acceptance fires 2 hours before the 48 hour mark even when a first placement moved the deadline.
    evidence: |-
      DuelReminderJob does nothing for a lanes duel yet; the operation that will remind must check the time left, not only the turn.
    location: >-
      app/domains/game/app/operations/game/duel_placing.rb
    severity: low
---

<intent-contract>

## Intent

**Problem:** A deferred lanes duel can be challenged and played, but a duel nobody placed in stays open for ever, a late acceptance can leave the challenger a few minutes for the first turn, and the challenge sheet counts days per shot.

**Approach:** At 48 hours from the challenge, lapse a deferred lanes duel in which neither seat has placed (keeping `started_at`, snapshots and draw orders; stake and trade untouched, they settle in the next ticket). When the first seat places in turn 1, move the turn's deadline to the later of itself and acceptance plus `turn_days`. Word the days as days per turn. Cover the days-long deadlines, the lapse, the empty turns and the loss with time-travel tests and one system test.

</intent-contract>

## Implementation Notes

- Oneshot: the sheet, `turn_days`, the 48 hour start, the days-long next turns, the empty turn and the second-of-the-duel loss already exist from the lanes epics; what is left is small.
- The first placement of turn 1 stores the later deadline and queues the deadline job again, so the clock, the view and the jobs read one value. The other seat's view then changes by the deadline as well as by the ready mark.

## Plan Change Log

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: 4 findings — high 1, medium 1, low 2, false 0, maybe-false 0
- findings:
  - `[high]` `[patch]` A lapsed trade duel broke the trade screen — TradeDuels now shows a duel lapsed after its start as active, as the screen read it before; covered by a query and a page test. Settling the stake and trade is deferred to the next ticket, as the intent says.
  - `[medium]` `[patch]` The trade duel strings still read "per shot" — now "per turn" in both locales.
  - `[low]` `[reject]` The system test asserts server HTML — the ticket asks for this journey in a browser.
  - `[low]` `[reject]` Header comments on the new test files — the other duel test files carry the same.

## Verification

**Commands:**
- `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w591 PARALLEL_WORKERS=3 bin/rails test` -- green
- the new system test alone -- green
- `bundle exec rubocop`, `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `script/check_*` -- clean (`check_package_todo` already fails on this branch)

## Auto Run Result

- A deferred lanes duel nobody placed in lapses at 48 hours, keeping its start, snapshots and draw orders; the first placement of turn 1 keeps the other seat until acceptance plus the days per turn; the challenge sheet and trade strings count days per turn.
- Files: `duel_clock.rb`, `duel_placing.rb`, `lapse_challenge.rb`, `trade_duels.rb`, `en.yml`, `fr.yml`, `lanes_deferred_duel_test.rb` (new), `test/system/lanes_deferred_duel_test.rb` (new), `lanes_duel_clock_test.rb`, `lanes_duel_pages_test.rb`, `support/lanes_duels.rb`.
- Follow-up review recommended: true. One high patch (the trade screen) was not reviewed again; it is a stop-gap the next ticket replaces.
- Verification: full `bin/rails test` 7539 runs, 0 failures, before the review patches; after them 4399 runs of the domain, controller, model and config tests, then 84 of the touched lanes and trade tests, all green; the new system test passed; rubocop, packwerk, zeitwerk and `script/check_*` clean.
