---
title: 'The switch task ends what the shooting duel left, once, and reports its counts'
type: 'feature'
ticket: '7'
created: '2026-12-10'
status: 'built'
baseline_revision: 'b346f802bbd8d7b3434fede41f9573ffe01732fb'
route: 'oneshot'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred:
  - summary: >-
      The switch runs by hand right after the deploy, not before the new code takes traffic as the architecture says.
    evidence: |-
      Between the deploy and the run, shooting duels, seum gauges, old game decks and stranded trades are still there; the new code refuses to act on those duels. The author confirms this or moves the task into the boot.
    location: >-
      RELEASING.md
    severity: medium
---

<intent-contract>

## Intent

**Problem:** The switch to the lanes duel leaves shooting duels open, seum gauges, game decks built for the old price and stranded trades.

**Approach:** An idempotent `game:switch_to_rules_version_3` task that ends, deletes, rebuilds and closes through operations and reports its counts, and a read-only `game:count_switch_leftovers` task that announces them beforehand.

</intent-contract>

## Implementation Notes

- The task is run by hand right after the deploy, twice, and not from `bin/docker-entrypoint`: it rebuilds every player's game decks inside the 30 s wait for `/up`, and a later boot would rewrite them again. The new code refuses a shooting duel until it has run. RELEASING.md holds the commands and checks.
- The counts before the release are read on a restored copy of production data: production does not run the code yet.
- `Game::RebuildGameDecks` now also answers the recipes it rewrote, for the task's count.
- `Game::RetireSeum` publishes nothing when there is nothing to delete.

## Verification

**Commands:**
- `bin/rails test` -- expected: green
- `bundle exec packwerk check`, `bin/rubocop`, `script/check_*` -- expected: clean

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: 4 findings — high 0, medium 2, low 2, false 0, maybe-false 0
- findings:
  - `[medium]` `[patch]` The switch did not print the counts announced -- it now runs the counting task first.
  - `[medium]` `[defer]` The switch runs after the new code takes traffic -- recorded for the author.
  - `[low]` `[patch]` The task test did not assert the rewritten deck, the untouched deck, a staked duel or the over-budget split -- asserted.
  - `[low]` `[patch]` `strand_trade` defined twice -- moved to one test support module.

## Auto Run Result

Added `game:switch_to_rules_version_3` and the read-only `game:count_switch_leftovers`, with `Game::RetireSeum`, `Game::SeumRetired` and `Game::SwitchLeftovers`; `Game::RebuildGameDecks` also answers the recipes it rewrote. RELEASING.md holds the commands and checks. Three findings patched, one deferred; no follow-up review needed.

Full `bin/rails test` (7568 runs, 0 failures), rubocop, zeitwerk, packwerk and `script/check_*` run clean. A first full run, before the patches, had one failure whose output was not kept; it did not come back. System tests not run: no screen changed. Not rehearsed on production data.
