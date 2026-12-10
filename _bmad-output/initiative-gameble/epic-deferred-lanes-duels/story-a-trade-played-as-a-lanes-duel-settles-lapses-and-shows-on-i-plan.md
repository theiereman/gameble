---
title: 'A trade played as a lanes duel settles, lapses and shows on its trade'
type: 'feature'
ticket: '2'
created: '2026-12-10'
status: 'built'
baseline_revision: 'faf0d7e265a748cdec033fbf9b7a550bf58d70fa'
route: 'oneshot'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
followup_review_recommended: false
context: ['{project-root}/AGENTS.md']
warnings: []
deferred:
  - summary: >-
      A shooting trade duel that lapsed after its acceptance leaves a trade whose screen has no duel to read.
    evidence: |-
      The shooting lapse clears started_at, so TradeDuels shows nothing while the trade stays duelled and the board reads trade.duel.days_per_move; read in the code, not reproduced. The release story closes the stranded trades.
    location: >-
      app/views/trades/_board.html.erb:25
    severity: medium
---

<intent-contract>

## Intent

**Problem:** A trade duel that lapses after its acceptance keeps its stake reserved and its trade closed for the duel, with a stop-gap on the trade screen showing it as being played; a lanes trade duel shows neither whose turn it is nor its scores there.

**Approach:** Settle the stake and trade of an unplayed lapse as a draw does, in the same transaction; replace the stop-gap with the lapsed duel read as over (nobody played), so its trade cannot be duelled again; show a lanes duel's turn number, whose turn it is and its scores on the trade's screen and list, keeping lives and shots for version-2 duels. Cover win, loss, draw and both lapses with every holding's reserved equal to its live reservations, and one system test.

</intent-contract>

## Implementation Notes

- Oneshot: the proposal, the acceptance, the finish and its pot already work for lanes duels; what is left is one settlement call, one query and one partial.
- A trade duel lapsed after its start stays shown, because a hidden one would offer "Duel" again on a trade that refuses a second duel.
- Whose turn it is reads `Duel#placed?`; the Duels screen's own reading belongs to the next entries.

## Plan Change Log

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: 3 findings — high 0, medium 0, low 3, false 0, maybe-false 0
- findings:
  - `[low]` `[reject]` The trades list shows whose turn it is but no turn number or scores — the ticket asks for them on the trade's screen; the list keeps its one-line row.
  - `[low]` `[patch]` Header comments on the new test files — removed.
  - `[low]` `[patch]` The new test called the sweep job although a helper was added — uses the helper.

## Verification

**Commands:**
- `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_lanes PARALLEL_WORKERS=2 bin/rails test` -- green
- the new system test alone -- green
- `bundle exec rubocop`, `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `script/check_*` -- clean

## Auto Run Result

- A trade duel lapsed unplayed after its acceptance settles as a draw does (stake released, trade reopened at its terms, or cancelled between players no longer friends); the trade shows it as not played and cannot be duelled again. The stop-gap showing it as being played is gone.
- The trade's screen reads a lanes duel's turn number, whose turn it is, the time left and the scores; lives and shots stay for shooting duels.
- Files: `lapse_challenge.rb` (settlement), `trade_duels.rb` (what the trade reads), `_duel.html.erb`, `_duel_score.html.erb`, `_board.html.erb`, `trade_duels_helper.rb` (screen and row), `en.yml`, `fr.yml` (copy, not reviewed by the author), `lanes_trade_duel_test.rb` (new, domain and system), `lanes_duel_pages_test.rb`, `lanes_deferred_duel_test.rb`, `support/lanes_duels.rb`.
- Review: 2 low patched, 1 low rejected, 1 pre-existing item deferred. Follow-up review recommended: false.
- Verification: full `bin/rails test` 7547 runs, 0 failures; after the last template and test changes 79 touched tests and the new system test green; rubocop, packwerk, zeitwerk:check, `script/check_*`, i18n-tasks missing and unused clean.
