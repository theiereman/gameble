---
title: 'A lanes duel is told apart wherever the code asked shooting?, and a removed player loses one'
type: 'feature'
ticket: '10'
created: '2026-12-10'
status: 'built'
baseline_revision: 'bb9d01ed52d7e8fce36aa5ba7c9ce4af4dbaf530'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
followup_review_recommended: false
context: ['{project-root}/AGENTS.md']
warnings: ['oversized']
deferred:
  - summary: >-
      An unanswered lanes challenge never lapses, so both players stay held by it until it is refused or cancelled.
    evidence: |-
      DuelDeadlines.settle skips every duel that is not a shooting one and LapseChallenge has no other timed caller; the intent leaves the lanes clock to story 58.8.
    location: >-
      app/domains/game/app/jobs/game/duel_deadlines.rb
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Rules version 3 (lanes) duels can now be started, but code written when a duel was either rounds (v1) or shooting (v2) reads a lanes duel as a version-1 duel or crashes on its missing columns (`shooter`, `shot_days`, lives).

**Approach:** Every site that asked `shooting?` (outside the shooting operations `PlayBotShot` and `DuelShooting`) chooses by `Duel#kind` (`:rounds`, `:shooting`, `:lanes`). A removed player loses an active lanes duel at once; sites whose lanes behaviour belongs to a later story skip a lanes duel without failing.

## Boundaries & Constraints

**Always:** AGENTS.md rules (packwerk privacy, domain tests in `app/domains/game/test/`, web tests in `test/`, no planning ids in code or tests, no comments narrating plans, English). Nothing outside `DuelRules` names a rules version class (`DuelRules.of_kind(:lanes)::VERSION`, `DuelRules.other(role)`). No page, stream or JSON of a seat ever holds a draw order. Finished version-1 and version-2 duels render as before. The shooting duel behaves as before.

**Never:** No lanes board, view, placing, reveal, clock or bot (later stories). No schema or migration change. No new locale strings unless unavoidable (both `en.yml` and `fr.yml`). Do not change `PlayBotShot`, `DuelShooting` logic or `DuelRules` engines. Do not grow any `package_todo.yml` or allowance file.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Ban or delete, active lanes duel (live or deferred, with reserved stakes) | `PlayerBanned` handler or `ReleasePlayer` | duel `finished`, ending `removed`, result = opponent, stakes settled, no capsule, deleted player's seat has no player_id, `move_deadline_at` nil | none |
| Removal, challenged lanes duel | same | `lapsed` | none |
| Bell line of a finished live lanes duel | scores set | both scores, own first | none |
| Duel page of a started or finished lanes duel | GET by a seat | redirect to the duels screen | none |
| Duel page / challenge sheet of a challenged lanes duel | GET by a seat | renders like a shooting challenge, no draw order | none |
| Deferred lanes duel, bell notice / push / turn stream / deferred list / tab badge / export | any state | skipped (no notice, no push, not listed, not counted, not exported) | none |
| Trade whose duel is lanes | challenged, active or finished | trade list and board render; days come from `turn_days`; no lives, shot number or score block | none |

</intent-contract>

## Code Map

All paths under the repo root. `Duel#kind`, `#shooting?`, `#lanes?` already exist in `app/domains/game/app/models/game/duel.rb`; add there one reader of the days per move of a deferred duel (`turn_days` for lanes, `shot_days` otherwise).

- `app/domains/game/app/models/game/duel_view.rb` -- `DuelView.for` sends every non-shooting duel to `VersionOneDuelView`. Choose by kind: rounds -> `VersionOneDuelView`; shooting -> as now; lanes -> `ChallengeView.for(duel, seat, locale:)` whatever the state (it carries no draw order; `theirs` is empty once active). `app/models/duel_challenge.rb` calls this for a lanes challenge and for an accepted one in the challenge sheet.
- `app/domains/game/app/operations/game/lose_by_removal.rb` -- `end_duel`: an active non-shooting duel goes to `EndVersionOneDuel`. By kind: lanes -> `finish(duel, seats, ending: :removed, winner: DuelRules.other(removed role), attributes: { move_number: next_move(duel), move_deadline_at: nil })` from `DuelTurnSteps` (already included through `DuelShooting`); it settles stakes, grants no capsule for `:removed`, publishes `DuelFinished`, releases a deleted seat. Not-started challenges already lapse before this branch. `Handlers::PlayerBanned` and `ReleasePlayer` need no change.
- `app/controllers/duels_controller.rb` `play` -- by kind: shooting as now; rounds -> `DuelScreen`; lanes -> the challenge branch (same as shooting, including the redirect when the seat left) while challenged/accepted, else `redirect_to duels_path` (there is no lanes board yet). `app/views/duels/play.html.erb` already renders `@challenge`.
- `app/domains/game/app/queries/game/pending_challenge.rb` -- `rules_version:` takes shooting and lanes.
- `app/domains/game/app/queries/game/bell_items.rb` `duel_line` -- scores by kind: shooting none; rounds and lanes the two score columns.
- `app/models/duel_challenge.rb` `shot_days`, `app/views/duels/_challenge_offer.html.erb`, `_challenge_sent.html.erb`, `app/domains/game/app/queries/game/trade_duels.rb` (`Duelled#shot_days`), `app/views/trades/_board.html.erb`, `_duel.html.erb` -- read the days through the new Duel reader (rename `shot_days` on `DuelChallenge` and `Duelled` to a kind-neutral name). `Duelled` also needs to say it is lanes: in `_duel.html.erb` leave out for a lanes duel the your/their turn line, the shot number, the lives line, the `trades/duel_score` render and the phone "play" button (their lanes behaviour is a later story). `TradeDuels` keeps returning lanes duels, because accept/refuse/withdraw and the `:in_duel` board need them. `DuelRules.shooting.other` there may become `DuelRules.other`.
- `app/domains/game/app/models/game/duel_notice.rb` `follow` -- returns early for a lanes duel (`wanted_kinds` reads `shooter`).
- `app/models/duel_push_notice.rb` `notices` and `ending_notices` -- no push for a lanes duel (a `lanes?` on the duel from `Game::DuelsById` is available).
- `app/models/player_stream.rb` `turn_notices` -- only a shooting duel (reads `shooter`). Challenge and finished notices stay for lanes: the live challenge sheet depends on them.
- `app/domains/game/app/queries/game/deferred_duels.rb` -- leave lanes duels out.
- `app/domains/game/app/queries/game/duel_in_progress.rb` `BADGE_SQL` -- the deferred branch leaves lanes duels out (live lanes still counts).
- `app/domains/game/app/queries/game/export_of.rb` `duels` -- leave lanes duels out (`ongoing_duels` already takes version 2 only; `app/models/player_export.rb` maps what it returns).
- Already skip a lanes duel through `shooting?` and need no change, only a test: `app/jobs/duel_stream_job.rb`, `app/domains/game/app/jobs/game/duel_deadlines.rb` (reached by `SweepDuelDeadlinesJob`, `DuelDeadlineJob`), `operations/game/note_duel_presence.rb` (both sites), `remind_duel_shot.rb`, `play_bot_shot.rb` (via `DuelBotJob`).
- Test helpers: `test/support/live_duels.rb`, `test/support/shooting_duels.rb`, `test/support/decks.rb`, `app/domains/game/test/lanes_duel_start_test.rb` (how to build and start a lanes duel; current rules are lanes), `app/domains/game/test/support/shooting_rules_in_force.rb`, `app/domains/game/test/duel_view_test.rb` (version-1 duels), `lose_by_removal_test.rb`, `duel_stake_operations_test.rb` (stakes), `test/controllers/trade_duels_controller_test.rb`.

## Tasks & Acceptance

**Execution:**
- [x] the production files of the Code Map -- the changes listed there
- [x] `app/domains/game/test/lanes_duel_removal_test.rb` -- ban (handler) and delete (`ReleasePlayer`) in an active lanes duel with reserved stakes; challenged lapses
- [x] `app/domains/game/test/duel_kinds_test.rb` (split if large) -- each domain call site run on a duel of each kind (rounds, shooting, lanes) without error, with the lanes skip asserted
- [x] `test/` (controller, job and model tests beside the existing ones) -- duel page of a lanes duel per state and per seat, finished version-1 and version-2 pages still render, challenge partials and trade board/trade duel for a lanes duel, `DuelStreamJob`, `DuelPushNotice`, `PlayerStream` on each kind; no response, broadcast or export JSON holds a draw order

**Acceptance Criteria:**
- Given an active lanes duel, when a player is banned or deleted, then it is finished `removed`, the opponent wins, stakes are settled, no capsule is granted and the removed player's history is anonymous.
- Given a started lanes duel, when either seat opens its page, then it answers without an error and no page, stream or JSON holds a draw order.
- Given a duel of any kind, when each former `shooting?` site runs, then it does not raise.

## Implementation Notes

- `DuelsDue` now selects shooting duels only: an overdue live lanes duel raised in the sweep (nil `shooter`) and stopped it for every duel.
- Removal from a lanes duel also calls `settle_seum`, so a gauge held by the duel is freed.
- `PlayerStream` keeps the challenge and finished notices of a lanes duel; only turn notices are skipped.
- `TradeDuels` keeps returning lanes duels (accept, refuse and the in-duel board need them); lanes lives, turn, shot and score are left out.

## Plan Change Log

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: 4 findings — high 0, medium 2, low 2, false 0, maybe-false 0
- findings:
  - `[medium]` `[patch]` Trade list row told both players of a lanes duel it was the other's turn — the row now reads the neutral running line.
  - `[low]` `[reject]` Board and replay links of a lanes trade duel redirect to the duels screen — no error, and the lanes board that answers them is the next epic; hiding them adds branches.
  - `[medium]` `[defer]` An unanswered lanes challenge never lapses — the intent gives the lanes deadlines to a later story.
  - `[low]` `[patch]` Header comments added to four test files — deleted.

## Verification

**Commands:**
- `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_lanes PARALLEL_WORKERS=4 CHROME_BIN=/usr/bin/chromium bin/rails test <touched and related test files>` -- expected: green (Postgres already runs; never `docker compose up`, never the whole system suite, never `bin/ci`)
- `bundle exec rubocop <touched files>`; `bundle exec packwerk check`; `bin/rails zeitwerk:check`; `for s in script/check_*; do $s; done` -- expected: clean

## Auto Run Result

- Every former `shooting?` site now chooses by the duel's kind or skips a lanes duel; a banned or deleted player loses an active lanes duel as `removed`.
- Files: duel controller, `Duel`, `DuelView`, `LoseByRemoval`, the pending, deferred, in-progress, due, export and trade-duel queries, push and stream notices, the challenge and trade views, and four new test files.
- Review: 2 patched (1 medium, 1 low), 1 deferred (unanswered lanes challenge), 1 rejected (board and replay links redirect until the lanes board exists). Follow-up review recommended: false.
- Verification: domain, controller, model, job and helper tests, 4106 runs, 0 failures; rubocop, packwerk, zeitwerk and `script/check_*` clean except `check_package_todo`, which already failed on the branch (1345 to 1357 against origin/develop, no todo file touched). No system test run.
- Residual risk: the bell resume line, board and replay links of a lanes duel lead to a redirect until the lanes board exists.
