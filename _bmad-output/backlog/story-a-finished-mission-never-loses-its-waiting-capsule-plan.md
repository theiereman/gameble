---
title: 'A finished mission never loses its waiting capsule'
type: feature
ticket: 'story-a-finished-mission-never-loses-its-waiting-capsule'
created: '2026-12-27'
status: built
baseline_revision: '0639e50e92e4bdf8cfaadc2fd0c368386068aea2'
route: 'full'
route_source: 'auto'
risk: 'medium'
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context: [_bmad-output/initiative-gameble/spec-gameble/personal-missions.md, _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md]
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** REQ-01, REQ-02, REQ-03, REQ-04, REQ-05, REQ-06, REQ-07, REQ-08, REQ-09

**Problem:** A finished mission is recorded by a background job. If that job fails and the player does not collect before the change, no record exists and the capsule is lost instead of waiting 14 days.

**Approach:** A job records, in silence, the finished missions of the last ended day and week that have no record. It runs every hour at minute 5, so a run missed during a release or failed for one player is made up an hour later. The existing recording job also retries on every passing database error, and stops before the lock when the mission is already recorded.

## Boundaries & Constraints

**Always:**
- One capsule per mission at most: rows are inserted with `ON CONFLICT DO NOTHING` on the existing unique index; the catch-up never creates a pack.
- What each mission counts is read through `Progress`, ties and duels ended by absence included, as they stand when the catch-up runs.
- Only the last ended day and the last ended week are read, never an older period or the one in progress.
- One operation call per player; the job holds the loop.

**Never:**
- Change `Calendar`, `FIRST_FRIENDS_WEEK`, `CollectCapsule`, `CollectWaiting` or the Missions panel.
- Publish `MissionCompleted`, or any other event, from the catch-up.
- Add the missing capsule tests of `story-the-mission-capsules-are-held-by-tests`.
- Migrate, or write a planning id in code or tests.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| REQ-01, REQ-03 | Day over | Daily mission finished, recording job never run, catch-up at 00:05 UTC | One record on that day; 1 capsule waiting; one daily capsule once collected | None |
| REQ-02, REQ-03 | Week over | Weekly mission finished, catch-up after Monday 00:00 UTC | One record on that week's Monday; the capsule waits | None |
| REQ-01 | Nothing to record | Mission unfinished, or finished in the period in progress | No record, no lock taken | None |
| REQ-04 | Silence | First row | No `MissionCompleted` event, no job enqueued | None |
| REQ-05 | Second run | Catch-up run twice; or mission already collected | Same single record, its `pack_id` and `completed_at` unchanged, nothing waiting twice | None |
| REQ-06 | Player left out | Banned; deleted; deleted between the read and the write | No record | `:player_required`, not reported |
| REQ-07 | One player fails | Recording raises for one player | The other player is recorded | Error reported with the player id |
| REQ-08 | Passing database error | Connection lost, statement cancelled, deadlock or lock timeout on the first try | The job runs again and records the mission | Five attempts, wait growing |
| REQ-09 | Already recorded | 21st capsule of a day at 20 / 20 | `false`, no advisory lock, no second record or event | None |

</frozen-after-approval>

## Code Map

All under `app/domains/game/app/` unless a path says otherwise.

- `operations/game/missions/complete.rb` -- records one mission under the bank lock and announces it; early exit goes before `transaction`.
- `operations/game/missions/record_finished.rb` -- the release's one-off recording over all players; its private `finished_by` builds the rows the catch-up needs too.
- `jobs/game/missions/complete_job.rb` -- `retry_on ActiveRecord::Deadlocked` only.
- `models/game/mission_completion.rb` -- `record_all(rows)` inserts with `unique_by` and returns the count, 0 when empty; `of_period(player_id, period_start)`.
- `models/game/missions/period.rb`, `periods.rb` -- `Period#previous`, `Periods.at(time)`: `Periods.at(now).map(&:previous)` is the last ended day and week.
- `queries/game/missions/progress.rb` -- `reached?(player, mission, period)`.
- `operations/game/operation.rb` -- `require_player` refuses banned and deleted; `lock_bank` refuses a player deleted meanwhile, which matters because `release_player.rb` deletes the rows.
- `jobs/game/heal_banks_job.rb` -- the pattern for the loop: per-player rescue, `Rails.error.report(error, context: { player_id: })`, `:player_required` ignored.
- `app/domains/accounts/app/**/players_in_batches.rb` -- already leaves out banned and deleted players.
- `config/recurring.yml` -- anchor at the top, then an alias under `development` and `production`; `test/config/recurring_sweep_squads_test.rb` shows its test.
- `app/domains/game/test/support/mission_records.rb` -- `mission_day`, `mission_week`, `mission_completions`, `record_mission`, `mission_completion!`; `GamePacks#open_capsules!`, `game_events`. `mark_collection_seen_test.rb:34` shows how SQL is captured to find `pg_advisory_xact_lock`.

## Tasks & Acceptance

**Execution:**
- [x] `queries/game/missions/finished.rb` -- new `Game::Missions::Finished.rows(player, periods, at:)`, moved out of `RecordFinished#finished_by` -- one reading for both recordings.
- [x] `operations/game/missions/record_finished.rb` -- use it, behaviour unchanged.
- [x] `operations/game/missions/catch_up.rb` -- new `CatchUp < Operation`, `call(player:, now: Time.current)`: rows of the ended periods; when there are none return 0 with no transaction; else `lock_bank` then `record_all`, returning the count; no event.
- [x] `jobs/game/missions/catch_up_job.rb` -- new job looping over `PlayersInBatches`, one `CatchUp` per player, on the `HealBanksJob` pattern; same retries as `CompleteJob` for an error outside the per-player rescue.
- [x] `jobs/game/missions/complete_job.rb` and a small shared module in `jobs/game/missions/` -- `retry_on` `TransactionRollbackError`, `LockWaitTimeout`, `QueryAborted` and `ConnectionNotEstablished`, `wait: :polynomially_longer, attempts: 5`.
- [x] `operations/game/missions/complete.rb` -- return `false` before the transaction when the record exists.
- [x] `config/recurring.yml` -- `catch_up_missions`, queue `default`, `every hour at minute 5`, in development and production.
- [x] `app/domains/game/test/catch_up_missions_test.rb`, `app/domains/game/test/mission_progress_test.rb`, `test/config/recurring_catch_up_missions_test.rb` -- every row of the matrix; the error classes of REQ-08 are one table-driven test.
- [x] `docs/operations.md` and AD-87 in the architecture -- the hourly catch-up in one line each; the architecture gets a dated `Amended` line.

**Acceptance Criteria:**
- REQ-03: WHEN the catch-up records a mission, the capsule shall stop waiting 14 days after the period's end, not after the run.
- REQ-05: WHEN a mission was collected before the change, the catch-up shall leave the player with that one capsule.

## Implementation Notes

- `CatchUp` also drops the missions already recorded before deciding to lock; otherwise a player who finished a mission would be locked at every hourly run.
- Release date: the first run must fall on or after Monday 2026-12-28 00:00 UTC. Before it, the last ended week is 14 December and the last ended day is 26 December, both older than the missions, and the catch-up would give capsules for them.
- Decision (author, 2026-12-27): no release date is imposed; players may receive the capsules of those earlier periods.

## Plan Change Log

## Review Triage Log

**Pass 1, 2026-12-27, quick lens: 1 medium, 2 low, 1 false.**

| Finding | Verdict | Route | Evidence |
| --- | --- | --- | --- |
| A first run before Monday 2026-12-28 00:00 UTC records periods older than the missions | medium | patch | Confirmed on the calendar: on 27 December the last ended week is 14 December, still waiting until 4 January. The window closes by itself that Monday, so `docs/operations.md` states the date rather than a guard that would be dead code the next day. |
| A connection ended by the server escapes the retries | false | reject | Reproduced locally with `pg_terminate_backend`, between two queries and during one: Rails raises `ConnectionFailed` both times, which is retried. |
| A player banned after their batch was loaded still gets a record | low | reject | Real for the seconds a batch lasts, but a banned player cannot collect it and had finished the mission before the ban; the fix would add a read or widen `lock_bank` for every operation. |
| The amended architecture line does not match the locking | low | patch | Reworded: the missions are read before the lock, and `Complete` ends before it when the row exists. |

## Design Notes

- Hourly rather than nightly: Solid Queue does not make up a scheduled run missed while the server restarts. The pass costs about five short reads per player and writes nothing in the usual case. `WeeklyWarsJob` works the same way.
- The rows are read before the lock, so players with nothing to record are never locked. A past period no longer moves, and the unique index settles a race with a late `CompleteJob`; if the catch-up wins that race, the player gets the capsule without the notice.
- `completed_at` of a caught-up row is the run's time, as in `RecordFinished`: the true time is not known without a second reading, and the 14 days count from the period.

## Verification

**Commands:**
- `bin/rails test app/domains/game/test/catch_up_missions_test.rb app/domains/game/test/mission_progress_test.rb app/domains/game/test/record_finished_missions_test.rb app/domains/game/test/waiting_mission_capsules_test.rb app/domains/game/test/collect_mission_capsule_test.rb test/config` -- expected: all pass
- `bundle exec packwerk check && bin/rails zeitwerk:check && bin/rubocop app/domains/game test/config && script/check_operation_steps && script/check_planning_references && script/check_file_sizes && script/check_test_placement` -- expected: clean
