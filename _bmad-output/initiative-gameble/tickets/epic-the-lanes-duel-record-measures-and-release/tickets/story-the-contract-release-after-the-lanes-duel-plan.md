---
title: 'The contract release after the lanes duel'
type: refactor
ticket: '12'
created: '2026-12-22'
status: in-review
baseline_revision: '6ce2ee045fe2dc522eeb2faa1fb3929df4c9021f'
route: full
route_source: auto
risk: high
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context:
  - _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md
  - docs/design-system.md
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** R8

**Problem:** The shooting duel (rules version 2) has not been playable since the lanes duel shipped, but its tables, columns, engine, views and switch task remain.

**Approach:** Two releases (author, 2026-12-22). Release A removes every reader and writer, ignores the columns, and replaces the checks that name them. Release B, once A is in production, drops the tables and columns. A finished version-2 duel keeps its row: date, opponent, result, ending.

## Boundaries & Constraints

**Always:** Records, achievements, history and back-office counts keep counting finished version-2 duels. Release A deletes no data. Release B stays on its own unpushed branch until A is in production, and needs a rehearsal on a copy of production data.

**Never:** Touch version-1 duels (`game_duel_rounds`, draw orders, scores, `forfeited_by`) or the lanes duel's rules. Drop `first_caller`, `ending` or `move_number`. Push, deploy or query production without the author.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R8 | Finished version-2 duel opened | live, deferred or practice | Result, opponent, ending, date; no lives, shots or cards | None |
| R8 | Opponent deleted | seat without player | The page opens with the deleted-player name | None |
| R8 | Finished version-2 trade duel | trade screen | Verdict and settlement text, no tally | None |
| R8 | Data export | finished version-2 duel | Its row and stakes; no `shots` key on any duel | None |
| R8 | Back office, version 2 | finished duels | Figures read from the row; no shots per duel, passed turns or long shots | None |
| R8 | Open version-2 duel left in production | count above 0 | Release A does not ship | Author runs the switch task first |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/models/game/duel.rb` -- `shots`, `engine_*`, `shot_of`, `days_per_move` to strip; `ignored_columns` already used here. `duel_seat.rb` likewise for `seum_ready`, `seen_move_number`.
- `app/domains/game/app/models/game/duel_rules.rb`, `duel_rules/v2.rb` -- `V2` keeps only `VERSION` and `KIND`: `duel_record`, `duel_achievement_metrics`, `recent_duels`, `brotherhood_week` and `duel_balance` read `DuelRules.shooting::VERSION`.
- Delete: `duel_shot.rb`, `duel_seum.rb`, `duel_view.rb`, `shooting_seat_view.rb`, `switch_leftovers.rb`, `end_superseded_duel.rb`, `retire_seum.rb`, the two switch tasks in `lib/tasks/game.rake`, `app/models/duel_life_chart.rb`, `app/views/duels/shooting/_thread` and `_tally`. Check first for other callers of `RebuildGameDecks`, `CloseStrandedTrade` and the events; keep stored event classes readable.
- `lose_by_removal.rb` (`when :shooting`), `release_player.rb` (`DuelSeum`) -- callers of deleted code.
- `trade_duels.rb`, `trades/_duel.html.erb`, `_duel_score.html.erb` -- shot count and lives.
- `duel_balance.rb`, `back_office/duels/_shooting_figures.html.erb` -- shot figures.
- `export_of.rb`, `app/models/player_export.rb` -- exported shots.
- `shooting_result.rb`, `duels/shooting/_result.html.erb`, `duel_result_helper.rb` -- become the row page; `duel-result-board.css` rules with no user left go.
- `config/locales/{en,fr}.yml`, `config/i18n-tasks.yml` -- `duels.shooting.*`, `duel_your_shot`, `not_open_version_two`, the seum gauges in the deletion note (its fixture is regenerated).
- `db/schema.rb` -- `game_duels_version_1_check` and `game_duels_version_2_shape_check` name columns to drop; `game_duel_notices_kind_v3_check` names the two notice kinds.
- `app/domains/game/test/support/shooting_duels.rb` -- builds version-2 duels for many tests; it must write rows only.

## Tasks & Acceptance

**Execution, release A (on `develop`):**
- [x] `db/migrate/` -- add checks without the retired columns `NOT VALID`, validate in a second migration, drop the old ones -- version-2 rows stay writable once the columns are ignored
- [x] `app/domains/game/` -- remove the readers, writers, models, operations and tasks above; ignore the retired columns
- [x] `app/`, `config/` -- row page, trade screen, export, back office, strings, styles
- [x] tests -- rewrite the support module, delete tests of removed code, cover the matrix

**Execution, release B (local branch `feature/drop-shooting-duel`, cut from A):**
- [ ] `db/migrate/` -- abort if a `your_shot` or `to_launch` notice or an open version-2 duel exists; narrow the notice kind check; drop `game_duel_shots`, `game_duel_seum`, `game_duel_seats.seum_ready` and `seen_move_number`, `game_duels.shot_days`, `challenger_life`, `opponent_life`, `shooter`, `clock_restarted_move`
- [ ] models -- remove the matching `ignored_columns`

**Acceptance Criteria:**
- R8: WHEN release A runs, the system shall read and write none of the retired tables and columns.
- R8: WHEN both releases are migrated from empty, the system shall produce the committed schema with no drift.
- R8: WHEN a player holds version-2 wins, the system shall show the same record and achievements as before.

## Implementation Notes

- First pass: release A only, left uncommitted on `develop`. Release B is built after A is reviewed and committed.
- Follow `AGENTS.md`. Never the full system suite; `PARALLEL_WORKERS=4` at most, one Rails run at a time, long batches split by file.
- Regenerate `db/schema.rb` through the test database only, as `AGENTS.md` says. The development database holds four migrations of a parked branch (custom sets): do not migrate, reset or dump it.
- Release A built and reviewed on 2026-12-22. Its first migration stops when an open version-2 duel, a seum gauge or a `your_shot` or `to_launch` notice is left. In release B, also drop the `game_duel_seum` line of `accounts_controller_test.rb`.
- Leave alone the untracked files already in the tree (`forge-ai-brotherhood-communications/`, a mockup, `public/dev-demo-cover.png`). No commit, no push, no stash.

## Plan Change Log

## Review Triage Log

Release A, quick review, 2026-12-22: 0 high, 4 medium, 4 low, 0 false.

| Finding | Verdict | Route and evidence |
|---|---|---|
| `bell_items.rb` selects `game_duel_seats.*` | medium | patch: a raw `*` bypasses `ignored_columns`; the four columns are named |
| Bell string gone while old notices are allowed | medium | patch: release A's first migration refuses leftover notices |
| Open version-2 duel falls through to the lanes removal | medium | patch: same migration refuses open version-2 duels |
| Seum rows kept at an account deletion | medium | patch: same migration refuses leftover gauges; the table goes in B |
| Result date read in UTC | low | patch: `local_time_tag` |
| Architecture still names `DuelView` | low | patch: amended at the view rule, AD-82 and Deferred |
| Explanatory comments | low | patch: removed |
| Stale stylesheet header | low | patch: reworded |

## Design Notes

The old container serves while the new one migrates, so dropping columns in the release that stops reading them would break it: hence two releases. Release A only loosens checks, which the old code satisfies.

Before release A ships, the author runs `game:count_switch_leftovers` in production with the version now deployed: it must report no open version-2 duel and no seum gauge, since A removes the task.

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test <touched files>` -- expected: green; wide batches on GitHub CI
- `bin/rails zeitwerk:check`, `bundle exec packwerk check`, `bundle exec i18n-tasks missing`, `bundle exec i18n-tasks unused`, `bin/brakeman` -- expected: clean
- schema regenerated from the migrations on Postgres 18 -- expected: no diff
- `grep` for the retired names in `app lib config` -- expected: only `ignored_columns` in A, none in B
