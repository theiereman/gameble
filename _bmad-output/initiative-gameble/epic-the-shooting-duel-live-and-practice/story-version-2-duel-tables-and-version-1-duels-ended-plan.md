---
title: 'Version-2 duel tables, and version-1 duels ended'
type: 'feature'
ticket: '2'
created: '2026-12-02'
status: 'built'
baseline_revision: 'ec277559b15f545604cf65d76c53c97c9b92c932'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: [quick]
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/AGENTS.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Version-2 duels have nowhere to live: `game_duels` has no mode, lives, shooter or ending, there is no shot table, seats carry no mode, and the alpha duels still open at the deploy would keep running (and their deadline jobs with them).

**Approach:** Expand migrations (columns, `game_duel_shots`, seat mode, per-mode partial unique indexes built concurrently, per-version checks `NOT VALID` then validated), a `Game::DuelShot` model, and a deploy step `game:end_version_one_duels` through an operation that ends each open version-1 duel with no result and no capsule while the deadline jobs skip version 1.

## Boundaries & Constraints

**Always:** AD-54 (shots table, columns, `ending` values ko, own_riposte_ko, life, absence, removed; a pass is a row with `passed` true; the game never plays for a player; no surrender), AD-55 (seat `mode`, partial unique indexes per mode), AD-70 (open version-1 duels: `challenged` becomes `lapsed`, `active` becomes `cancelled`, no result, no capsule, seats `left`). Expand/contract: concurrent index in its own migration (`disable_ddl_transaction!`), check added `NOT VALID` then validated in a second migration. Write through an operation; the rake task only loops. Migration timestamps start at 20261202120000.

**Never:** touch decks or reserved-copies code (ticket 49.3); drop the old seat indexes, `practice`, `bot_archetype`, `forfeited_by`, the alpha checks other than the one made per-version (contract is a later release); build the v2 operations, view or clock; hand-edit `db/schema.rb`; planning ids in code.

</intent-contract>

## Code Map

- `db/schema.rb` -- `game_duels` (alpha columns, check `game_duels_started_check` requires draw orders), `game_duel_seats` (old indexes `..._invited_player_id`, `..._seated_player_id` stay), `game_duel_rounds`.
- `app/domains/game/app/models/game/duel.rb`, `duel_seat.rb` -- add `has_many :shots` (`Game::DuelShot`, table `game_duel_shots`, ordered by `number`).
- `app/domains/game/app/models/game/duel_rules.rb` -- `DuelRules.for(1)` already returns the alpha class, `for(2)` returns `V2`; keep.
- `app/domains/game/app/operations/game/duel_steps.rb`, `lapse_challenge.rb`, `release_duel_seats.rb` -- pattern: `lock_duel`, `leave`, `close_seats`, `duel_published`, events `DuelChallengeLapsed`/`DuelChallengeCancelled` already exist and are mapped by `app/models/player_stream.rb`.
- `app/domains/game/app/jobs/game/duel_deadlines.rb`, `duels_due.rb` -- the deadline job and the sweep read the alpha clock only; make both skip `rules_version = 1`.
- `app/domains/game/lib/tasks/game.rake`, `test/support/rake_tasks.rb`, `test/lib/catalog_duel_values_task_test.rb` -- task pattern and its test pattern.
- `test/support/live_duels.rb`, `test/support/duels.rb`, `test/domains/game/duel_deadlines_test.rb`, `duel_pack_schema_test.rb` -- helpers to build alpha duels; existing schema test style.
- `app/models/duel_history.rb`, `app/domains/game/app/queries/game/recent_duels.rb` -- how a finished alpha duel renders in the history (must keep working).

## Tasks & Acceptance

**Execution:**
- [ ] `db/migrate/20261202120000_add_version_2_columns_to_duels.rb` -- `game_duels` gains `mode` (string, default `live`, null false, backfilled `practice` where `practice`), `shot_days` (smallint), `challenger_life`, `opponent_life` (smallint), `shooter`, `ending` (string); `game_duel_seats` gains `mode` (default `live`, backfilled from its duel); creates `game_duel_shots` (duel fk, `number`, `shooter`, `card_index`, `target_index`, `attack`, `defence`, `seum`, `roll` integer, `hit`, `damage`, `riposte`, `challenger_life_after`, `opponent_life_after`, `passed`, `token`, `created_at`; unique (`duel_id`,`number`) and unique (`duel_id`,`token`) where token not null; row checks: a pass has no card, target, figures, roll, hit; a shot has card, attack, hit, damage, riposte; `roll` and `target_index`/`defence` null together (exposed target is hit with no roll); numbers and lives non-negative); per-version and per-mode checks on `game_duels` and `game_duel_seats` added `NOT VALID` (v1 rows: lives, shooter, ending, shot_days null; v2: no `refused`, ending null unless finished and set when finished, lives set when started, shooter set when active, `ending` in the five values, shooter in the roles, shot_days in 1..3 only in deferred mode, mode in live/deferred/practice, practice/bot_archetype/forfeited_by empty); replaces `game_duels_started_check` by a per-version pair (v1 keeps the draw-order condition, v2 drops it) added `NOT VALID`, then removes the old one.
- [ ] `db/migrate/20261202120001_add_seat_mode_index_*.rb` x3 (`disable_ddl_transaction!`, `algorithm: :concurrently`, one migration per index) -- partial unique on `game_duel_seats(player_id)`: `seated_live` (status seated, mode live), `invited_live` (status invited, mode live), `seated_practice` (status seated, mode practice); deferred seats are not limited.
- [ ] `db/migrate/20261202120004_validate_version_2_duel_checks.rb` -- validates every check added above.
- [ ] `db/schema.rb` -- regenerated from the migrations as AGENTS.md says, never by hand; commit the diff.
- [ ] `app/domains/game/app/models/game/duel_shot.rb`, `duel.rb` -- model and association.
- [ ] `app/domains/game/app/operations/game/end_version_one_duel.rb` -- `call(token:)` locks the duel and its seats (`lock_duel`), refuses non open or non version 1 (`Failure(:not_open_version_one)`), sets `lapsed` (challenged) or `cancelled` (active), `ended_at`, `move_number + 1`, no `result`/`capsule`, seats `left`, publishes the existing lapsed or cancelled event, in one transaction.
- [ ] `app/domains/game/lib/tasks/game.rake` -- `game:end_version_one_duels` loops over open version-1 duel tokens (`rules_version = 1`, state challenged or active), one operation each, prints the count, aborts naming failed tokens; idempotent.
- [ ] `app/domains/game/app/jobs/game/duel_deadlines.rb`, `queries/game/duels_due.rb` -- skip version 1.
- [ ] tests: `test/domains/game/duel_version_2_schema_test.rb` (columns, mode backfill SQL logic via `practice`, shot table checks rejecting a bad pass and a bad shot, unique number and token, seat mode indexes allow a live and a practice seat for one player and two deferred seats, one live seated only; checks rejecting v1 rows with lives/ending and v2 finished row with no ending), `test/domains/game/end_version_one_duel_test.rb` and `test/lib/end_version_one_duels_task_test.rb` (challenged and active v1 end with no result or capsule, seats left, event written once, a rerun does nothing, a v2 duel untouched; a finished v1 duel still listed by its history reader), `duel_deadlines_test.rb` (jobs skip v1).

**Acceptance Criteria:**
- Given an open challenged and an open active version-1 duel, when `game:end_version_one_duels` runs, then they are `lapsed` and `cancelled`, `result` and `capsule` null, seats `left`, and a second run changes nothing.
- Given a finished version-1 duel, when the task runs, then it is untouched and still rendered by the history.
- Given the deadline job or sweep, when a version-1 duel is overdue, then nothing happens to it.
- Given the migrations on an empty database, when `schema.rb` is regenerated, then CI's drift check holds; every added check is validated.

## Implementation Notes

## Plan Change Log

## Review Triage Log

## Verification

**Commands:**
- `bin/rails test test/domains/game test/lib` on the touched files -- expected: pass
- `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `bundle exec rubocop` on touched files, `script/check_planning_references`, `script/check_file_sizes` -- expected: clean

**Environment (run every command with these):** `export DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w502 CHROME_BIN=/usr/bin/chromium PARALLEL_WORKERS=4`; the database exists (schema loaded). Use `/usr/bin/git` if the rtk rewrite is refused; never commit, push or run the whole system suite. Schema regeneration: `RAILS_ENV=test SCHEMA=tmp/migrated_schema.rb bin/rails db:drop db:create db:migrate && cp tmp/migrated_schema.rb db/schema.rb` (append `db:schema:dump` if SCHEMA= does not rewrite it), then diff it; afterwards `RAILS_ENV=test bin/rails db:schema:load` again. Ticket 49.3 works in another checkout on deck code: use migration timestamps from 20261202120000 only.

### 2026-12-02 — Review pass
- verdicts: 11 findings — high 0, medium 2, low 6, false 3
- findings:
  - `[medium]` `patch` shot table `seum` integer and `riposte` boolean (found while reading the diff) — seum boolean default false, riposte integer; schema regenerated.
  - `[medium]` `patch` seat of a deleted player kept its player_id — `release_deleted` called after publishing; tested.
  - `[low]` `patch` rules_version checked only on the unlocked read — also checked on the locked duel.
  - `[low]` `reject` duplicated `stream_name`/`duel_published` — `DuelSteps#duel_published` takes a player with `id`, the operation holds seats; not worth a rewrite.
  - `[low]` `reject` v1 started check widened for `cancelled` — required: a cancelled active duel keeps `started_at`.
  - `[low]` `reject` no check tying seat mode to `practice` for v1 — alpha rows are backfilled and the column retires.
  - `[low]` `reject` `down` leaves the restored check unvalidated — rollback path only.
  - `[false]` `reject` backfill in the DDL migration — the duel tables are small and the backfill is a single statement.
  - `[false]` `reject` long line in duel_deadlines.rb — rubocop is clean.
  - `[low]` `reject` practice/deferred seat indexes untestable while the old seat indexes stay — the contract release drops them; definitions tested.
  - `[false]` `reject` history reader not touched — `RecentDuels` test with a finished v1 duel covers the reading path.

## Auto Run Result

Implemented the version-2 duel tables, seat mode with per-mode concurrent partial indexes, per-version checks (NOT VALID then validated), `Game::DuelShot`, `Game::EndVersionOneDuel` with the `game:end_version_one_duels` deploy task, and version-1 skipping in the deadline job and sweep. Review: 3 patches applied, 8 rejected as above. Follow-up review recommended: false. Verification: 44 targeted tests pass (earlier 2494 runs in test/domains/game, test/lib, test/config, 0 failures); packwerk, zeitwerk, planning-reference, file-size and rubocop clean. Residual risks: old status-only seat indexes remain until the contract release; the task was not run on production-like data.
