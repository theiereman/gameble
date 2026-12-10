---
title: 'The server reveals an overdue turn and ends a live duel by absence'
type: 'feature'
ticket: '8'
created: '2026-12-10'
status: 'built'
baseline_revision: '63c7e6582'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
followup_review_recommended: false
context: ['{project-root}/AGENTS.md']
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Nothing closes a lanes turn: an overdue turn stays open, an absent live player is never ruled against, an unanswered lanes challenge never lapses, and a lost bot job is not caught.

**Approach:** Give `Game::DuelClock`, the deadline jobs, `DuelsDue`, `DuelDeadlines` and `NoteDuelPresence` a lanes form chosen by the duel's kind, with `Game::RevealOverdueTurn` and a lanes `ForfeitByAbsence`, under the duel lock, reusing `Game::DuelTurnSteps`.

## Boundaries & Constraints

**Always:** AGENTS.md rules. Server code only. A placement that commits while its turn is awaited is in, whatever the clock. The server acts 2 s (`JOB_DELAY`) after a lanes turn's deadline and places nothing for a player. A live seat whose lease has lapsed is never given an empty turn. Shooting duels behave exactly as before. No planning ids.

**Never:** No board views, stylesheets, front-end files or `LanesBoard` (another build works on them). No deferred-lanes extras (48 h first-turn lapse of an active duel, late-acceptor extension, reminders, notices): a later epic. No bot planner or `PlaceBotCards`. No migration (`clock_restarted_turn` exists). No change to the engine.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected | Error |
|----------|--------------|----------|-------|
| Next live deadline | reveal in a live duel | now + `TURN` + `TURN_STAGING`; turn 1 stays acceptance + `TURN` | |
| Overdue live turn | both unplaced seats present (or none unplaced absent), now >= deadline + 2 s | `RevealOverdueTurn` reveals with what is committed; a seat with no row has an empty turn; `DuelTurnRevealed` | before: `:not_due` |
| Second empty turn in a row | as above | engine finishes, ending `absence` (draw when both) via `finish` | |
| Placement races deadline | placed after deadline, before job | included, revealed once; the job is a no-op | |
| Absent unplaced seat | lease lapsed | no reveal before max(deadline, present_until + 60 s) + 2 s; then `ForfeitByAbsence` against every unplaced absent seat whose time has passed; ending `absence`, scores stand, `DuelFinished`, stake and capsule as `finish` does | both: draw |
| Absent but placed | seat placed then left | no lease read for it | |
| Seat returns | live, active, unplaced, lease had lapsed (not a first connection) | deadline = max(deadline, now + `TURN`), `clock_restarted_turn` = turn, job enqueued, `move_number`+1, `DuelPresenceChanged` | second return same turn: deadline unchanged |
| Presence change | lanes seat leaves or returns | `DuelPresenceChanged` and `move_number`+1 (the screen drops a view whose number is not greater); lease renewals write no event | |
| Challenge unanswered | lanes `challenged`, live or deferred, past its deadline | lapses (job and sweep), as a shooting one | |
| Practice past deadline | bot has no row for the turn | only `DuelBotJob` enqueued again; the human never closed; bot has its row: nothing | `RevealOverdueTurn`/`ForfeitByAbsence` refuse `:not_due` |
| Deferred active lanes | past deadline | reveal (empty turns count per the engine); except turn 1 with no placement at all: left alone (its lapse is a later story) | |
| Lost job | | `SweepDuelDeadlinesJob` finds it via `DuelsDue` | |
| Other version | `RevealOverdueTurn` or lanes `ForfeitByAbsence` on a shooting/rounds or superseded duel | `:superseded` | unknown token `:duel_not_found`; wrong turn `:turn_over`; not active `:duel_over` |
| Staked duel ended by clock | tier reached by the pot | no crash | |

</intent-contract>

## Code Map

Paths under `app/domains/game/app/`.

- `models/game/duel_clock.rb` -- `deadline`, `due?`, `action`, `mover*` are shooting-shaped (one shooter). Add the lanes form for state `active` and `@duel.lanes?` (challenge states stay as they are; `mover` is `:opponent` there). Unplaced seats = seats with no row in `@duel.placements` for turn `revealed_turns + 1`; absent = unplaced and not `present?`; expiry(seat) = max(deadline, `absence_deadline(seat)`). Live: `deadline` = stored when no absent seat, else the minimum expiry; `due?` = deadline + `JOB_DELAY` <= now (lanes active only; shooting and challenges unchanged); `action` = `:forfeit` when an unplaced seat is absent, else `:reveal`; add a reader for the forfeiting roles (absent with expiry <= now). Deferred: `:reveal`, except `revealed_turns == 0` with no placement -> nil. Practice: nil. `away_until` stays (the view uses it).
- `models/game/duel.rb` -- add `awaited_turn` (`revealed_turns + 1` when active, 0 otherwise): the argument of lanes deadline and bot jobs, since `move_number` moves with each placement.
- `operations/game/duel_turn_steps.rb` -- `next_turn_deadline`: live `TURN + TURN_STAGING`; practice now + `BOT_TURN` (the bot's deadline, so a lost job is caught; the view already hides it). `reveal`: no deadline job for practice. `enqueue_deadline`, `enqueue_reminder`, `enqueue_bot`: pass `awaited_turn` for lanes, `move_number` for shooting (shared with the shooting code and challenge steps).
- `jobs/game/duel_deadlines.rb` -- `settle(token, awaited = nil)`: lanes branch (current rules only; skip when `awaited` is given and differs from `duel.awaited_turn`; challenge -> `LapseChallenge` with the duel's `move_number`; practice -> re-enqueue `DuelBotJob(token, turn)` only when past deadline, active, and role `opponent` has no row; else act). `act`: `:reveal` -> `RevealOverdueTurn(token:, turn:)`, `:forfeit` -> `turn:` for lanes, `move_number:` for shooting. `requeue` must work for lanes (job at `clock.deadline + JOB_DELAY`, argument per kind; requeue an absent seat's job at its expiry).
- `operations/game/reveal_overdue_turn.rb` (new) -- `ApplicationOperation`, `include DuelTurnSteps`, model on `pass_overdue_turn.rb`: `call(token:, turn:)`, `lock_duel`, refusals of the matrix, `step reveal(duel, seats)`, returns the duel.
- `operations/game/forfeit_by_absence.rb` -- becomes `call(token:, move_number: nil, turn: nil)`, lanes duels take `turn:`; keep the shooting path. Lanes: `DuelRules.for(duel.rules_version).lose(duel.revealed_board, roles, :absence)` then `finish(duel, seats, ending: :absence, winner: board.result, attributes: { move_number: next_move(duel), move_deadline_at: nil })` (see `lose_by_removal.rb#end_lanes_duel`).
- `operations/game/operation.rb` / `duel_pot.rb` -- `publish_tiers` lives only in `Game::Operation`, so a staked duel finished by an `ApplicationOperation` would raise: extract it into a small module both include.
- `operations/game/note_duel_presence.rb` -- lanes: restart as in the matrix (`seat.present_until` not nil, `clock_restarted_turn != turn`, seat unplaced, live, current rules); publish for lanes too, raising `move_number` with it; a first connection (`present_until` nil) is no return for lanes.
- `queries/game/duels_due.rb` -- also lanes (`DuelRules.of_kind(:lanes)::VERSION`): non-practice challenged/active overdue by `clock.due?`; practice active lanes with `move_deadline_at <= now - BOT_GRACE` and no `opponent` row for the awaited turn. Practice lanes bot role is `:opponent`.
- `app/jobs/duel_stream_job.rb`, `app/models/duel_stream.rb` -- already push lanes boards on `DuelPresenceChanged`; read only.
- Tests: new `app/domains/game/test/lanes_duel_clock_test.rb` (helpers `test/support/lanes_duels.rb`: `befriended_with_decks`, `rigged_lanes_duel`, `duel_of`; set `present_until` on seats as `live_duel_clock_test.rb` does) covering every matrix row. Update on purpose: `place_cards_test.rb` (live next deadline, practice deadline, job arguments), `lanes_duel_start_test.rb` (job arguments), `duel_kinds_test.rb` (its "leave a lanes duel alone" test is no longer true for deadlines; keep reminder/bot/presence coverage). `duel_lanes_schema_test.rb` shows `clock_restarted_turn`.

## Tasks & Acceptance

**Execution:**
- [x] files of the Code Map -- clock, jobs, query, operations, presence
- [x] tests of the Code Map -- every matrix row

**Acceptance Criteria:**
- Given a live lanes duel, when a player lets two turns in a row pass while connected, then they lose with ending `absence`.
- Given a player who closes the page without placing, when 60 s pass, then they lose with no empty turn recorded for them.

## Implementation Notes

- Jobs carry `Duel#job_stamp`: the awaited turn for a lanes duel (0 for a challenge), the move number for a shooting one.
- The lanes forfeit settles seum before finishing, as a removal does.
- A first connection is published like a return (it ends the away time shown to the other seat) and restarts no clock; this replaces the Code Map's "no return for lanes".

## Plan Change Log

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: 3 findings — high 0, medium 1, low 2, false 0, maybe-false 0
- findings:
  - `[low]` `[patch]` Explanatory comments added in three code files — removed; the test file header follows the convention of the other duel tests and stays.
  - `[low]` `[patch]` Job arguments still named `move_number` while lanes duels pass the turn — renamed to `stamp`.
  - `[medium]` `[patch]` A first connection published nothing, leaving the other seat an away time for a player who is there — it publishes again, without restarting the clock.

## Verification

**Commands:**
- `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w588 PARALLEL_WORKERS=3 CHROME_BIN=/usr/bin/chromium bin/rails test <files>` -- green (create it with `bin/rails db:prepare` under `RAILS_ENV=test` and the same `DATABASE_URL`; Postgres runs already, no `docker compose up`; then the full `bin/rails test` once; never the system suite, never `bin/ci`)
- `bundle exec rubocop <touched>`; `bundle exec packwerk check`; `bin/rails zeitwerk:check`; each `script/check_*` -- clean (`check_package_todo` already fails on this branch; never add to a `package_todo.yml`)

## Auto Run Result

- The server reveals an overdue lanes turn (`Game::RevealOverdueTurn`), ends a live duel by absence (`Game::ForfeitByAbsence`, a draw when both seats are away), restarts the clock once for a returning seat, lapses an unanswered lanes challenge and queues a lost bot job again.
- Files: `duel_clock.rb` (lanes form), `duel.rb`, `reveal_overdue_turn.rb`, `forfeit_by_absence.rb`, `duel_turn_steps.rb` (next deadline with the staging), `note_duel_presence.rb`, `duel_deadlines.rb`, `duels_due.rb`, the three duel jobs, `tier_publishing.rb` (so a staked duel ended by the clock does not raise), tests.
- Review: 3 patched (1 medium, 2 low), none deferred or rejected. Follow-up review recommended: false.
- Verification: full `bin/rails test` (7461 runs) had 3 failures, all in the two test files touched here; those files then passed (29 runs). rubocop, packwerk, zeitwerk and `script/check_*` clean except `check_package_todo`, which already fails on this branch.
- Left for later stories: the 48 h lapse of a deferred duel nobody placed in (such a duel is left alone), the late acceptor's extension, deferred reminders, the lanes bot (a practice duel past its deadline queues a job that does nothing until then).
