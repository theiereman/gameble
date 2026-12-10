---
title: 'The Duels screen and the tab count say whose turn it is'
type: 'feature'
ticket: '4'
created: '2026-12-10'
status: 'built'
baseline_revision: 'faf0d7e26'
route: 'oneshot'
route_source: 'auto'
review: 'none'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: false
context: ['{project-root}/AGENTS.md']
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** The Duels screen and the DUELS tab skip a deferred lanes duel, because they read the shooter to know whose move it is.

**Approach:** Read placements: a deferred lanes duel is under YOUR MOVE for each seat that has not placed in the awaited turn, under WAITING once it has. One WAITING panel holds those duels and the challenge sent. The tab count is one query over the live duel, the challenges received and those duels.

</intent-contract>

## Implementation Notes

- Oneshot: one reading of the awaited seats (`Game::DeferredDuels.awaited_roles`), its SQL twin in the badge query, and the two agenda partials.
- A lanes duel's row reads "<name> · a – b", the player's score first (EXPERIENCE.md, Deferred duels).
- The count now includes a live challenge received, which the list already did.

## Plan Change Log

## Review Triage Log

## Verification

**Commands:**
- `bin/rails test` on the duel query, controller and system tests -- green

## Auto Run Result

- Summary: deferred lanes duels now show under YOUR MOVE or WAITING from the placements, in one WAITING panel with the challenge sent, and the DUELS tab count includes them and the live challenges received.
- Files: `Game::DeferredDuels` and `Game::DuelInProgress` (awaited seats, badge SQL), `DuelsAgenda` and the two agenda partials (scores, one WAITING panel), en/fr strings, query, controller and system tests; the duel kinds test now expects deferred lanes duels listed and counted.
- Review: none, no lenses launched.
- Verification: full `bin/rails test` (7550 runs, one failure from the outdated duel kinds test, fixed and rerun green with the duel query and controller tests); `test/system/lanes_deferred_duel_test.rb` 2 runs green; zeitwerk, rubocop, packwerk, `script/check_*`, i18n missing and unused keys clean.
- Residual risk: the badge SQL and `DeferredDuels.awaited_roles` state the same rule twice.
