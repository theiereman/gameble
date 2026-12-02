---
title: 'Practice against the thinking bot'
type: 'feature'
ticket: '3'
created: '2026-12-02'
status: 'built'
baseline_revision: '32618832bc95dd9e095316c8c1d5a9fb7e000e46'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: ''
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/docs/design-system.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Version-2 duels have a pure engine and tables, but no way to start, play or see one: no operations, view, bot, board or screen entry.

**Approach:** The tracer: a player starts a practice duel from the Duels screen and plays it to its end against a bot that thinks, aiming by tap (card details VISER, then TIRER SUR), through `Game::StartPracticeDuel`, `Game::Shoot`, `Game::PassTurn`, `Game::PlayBotShot`, `Game::DuelView.for(duel, seat)`, a pure `Game::DuelPlanner` run by a job on the `duel_bots` queue, and the face-to-face board.

## Boundaries & Constraints

**Always:** Architecture AD-54/AD-55/AD-56, spec `duel-rules.md` (A duel, Practice duel), UX Duels sections (EXPERIENCE.md Duels rows, DESIGN.md Duels, mockup key-duel-variants.html A2, B1, L1), `docs/design-system.md`, AGENTS.md rules (operations write, GET never writes, tokens not ids, en+fr strings, server renders HTML, `gameble:*` events, no style attributes, file-size limits, no planning ids in code). One write path: `DuelRules::V2.apply` serves the replay and every shot; the roll is `SecureRandom.random_number(100*(ATQ+DEF))`, stored. A shot token makes a repeat return the recorded shot as success. Operations lock the duel, check state, `move_number` and seat, raise `move_number`, publish one event inside the transaction (the ending move publishes `Game::DuelFinished`); practice must never feed records, history, achievements, stats or capsules: filter `mode = 'practice'` in those readers and handlers. The human has no clock; the bot's shot is due about 1 s after staging (`move_deadline_at`); a job enqueued after commit on `duel_bots` plays it, and the existing sweep and deadline job also re-enqueue a lost bot job (they learn version 2 without changing version 1 behaviour). Bot: one private `Accounts` player per human (`bot_of_id` and `Player#bot?` exist), created lazily inside `StartPracticeDuel`. The planner (32 endings per option) works only from `DuelView.for(duel, bot_seat)` and never sees the human's queue. `DuelView` never exposes the other queue's order, database ids, or anything but the duel token and the seat stream key; every (hand card, target) pair carries chance, damage, riposte, badges from the engine so the browser computes nothing. Seat stream: named by the seat's `stream_key` and locale; a job on `duels` after commit renders the view per seat; each view carries `move_number` and the screen drops older ones; the page reload renders the same view; a channel authorizes the seat key (model on `PlayerStreamChannel`). Bot deck: 8 catalog card-seasons (published, ATQ present, distinct games) within budget 90 (ATQ+DEF per card), shields first, built inside bot-deck code (`Game::DeckBuilder`), independent of the deck-of-8 ticket. Player deck: one seam `Game::EffectiveDeck.for(player)` returning 8 engine cards plus card-season references from the player's most recently updated deck that has at least 8 slots with ATQ (first 8 by slot); otherwise `:deck_incomplete`. Another lane rewrites decks: do not touch deck models, editor or deck operations; read decks only through existing queries. Migrations use timestamps 20261202140000+, expand/contract; regenerate `db/schema.rb` from migrations as AGENTS.md says. The legacy global `seated_player_id` unique index must not block a practice seat next to a live seat or a second practice duel after one ended.

**Never:** Live challenges, a clock for humans, drag aiming, seum, deferred duels, stakes, rewards, deck editor changes, version 1 duel behaviour changes, the game playing for a human, `i18n-tasks normalize`, hand-editing `schema.rb`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Start | player with a usable deck, POST practice | practice duel active, first shooter random, both snapshots, redirect to the duel page; bot job if the bot shoots first | `:deck_incomplete` message on the Duels screen; no deck: button disabled with the reason |
| Human shot | own seat, move matches, card in hand, target in front row | shot row with server roll, lives updated, move_number+1, bot job enqueued | `:not_your_move`, `:card_not_in_hand`, `:target_not_in_front` |
| Repeat | same token again | recorded shot returned as success, nothing written | none |
| Stale | wrong move_number | `:not_your_move` | board reloads |
| Bot shot | bot's move | `PlayBotShot` locks, rechecks move_number, applies the planner choice | stale job is a no-op |
| Exposed | side has no cards | one target at 100 %, no riposte | engine |
| End | life 0 or both queues spent | finished, result, ending; no capsule, record or history entry | none |
| Foreign viewer | player without a seat | policy refuses | as other pages |
| Leak | any page or stream | other queue's order and ids absent | tested |

</intent-contract>

## Code Map

- `app/domains/game/app/models/game/duel_rules/v2.rb` -- pure engine (`start`, `apply`, `figures`, `replay`, `Shot`, `State`, `IllegalShot`); reuse, do not change semantics.
- `app/domains/game/app/models/game/duel.rb`, `duel_seat.rb`, `duel_shot.rb` -- extend (snapshot reader, shots, practice scope).
- `app/domains/game/app/models/game/duel_view.rb`, `app/models/duel_screen.rb` -- version-1 shaped; rewrite the view for version 2, keep version-1 history readable (branch on `rules_version`).
- `app/domains/game/app/operations/game/duel_steps.rb`, `create_deck.rb`, `lapse_challenge.rb`, `end_version_one_duel.rb` -- operation style, `lock_duel`, `duel_published`.
- `app/domains/game/app/models/game/duel_deadlines.rb`, `duel_clock.rb`, `jobs/game/duel_deadline_job.rb`, `sweep_duel_deadlines_job.rb` -- version-1 only today; add version 2 and the bot deadline.
- `app/domains/game/app/queries/game/` (`duel_record`, `recent_duels`, `duels_by_id`, `duel_in_progress`, `duel_achievement_metrics`) and `handlers/game/` -- exclude practice.
- Catalog (`Catalog::CardViews`, `CardSeason.duel_attack/duel_defence`, published-seasons queries), through its public API only (packwerk); `Game::PlayerDecks.listing` for the player's decks.
- `app/controllers/duels_controller.rb`, `app/policies/duel_policy.rb`, `config/routes.rb` -- `POST duels/practice`, `POST duels/:token/shots`, `POST duels/:token/passes`; `play` renders the board; a Pundit policy for each action.
- `app/views/duels/{show,play,_result,_alpha}.html.erb`, `app/frontend/styles/duel*.css`, `app/frontend/controllers/`, `app/frontend/lib/` -- server-rendered board and `<template>`s, root `duel` Stimulus controller with `lib/duel.ts` state, card-details sheet (reuse `bottom_sheet`/`dialog` controllers), aiming, impact staging <= 3 s, reduced motion, events only in `lib/events.ts`.
- `app/channels/player_stream_channel.rb`, `app/jobs/player_stream_job.rb` -- model for the seat channel and broadcast job.
- `config/queue.yml` (and `config/queue_import.yml` if queues are enumerated) -- `duel_bots` worker, one thread.
- `config/locales/{en,fr}.yml` -- v2 duel keys and error messages for new codes.
- `test/support/duels.rb`, `live_duels.rb` -- version-1 builders; add version-2 ones (8-card decks with ATQ/DEF).

## Tasks & Acceptance

**Execution:**
- [ ] migrations and `db/schema.rb` -- only what practice needs (seat index, anything missing) -- expand/contract
- [ ] snapshot reader, `Game::EffectiveDeck`, `Game::DeckBuilder`, `Game::PracticeBot` -- decks and the bot player
- [ ] `Game::StartPracticeDuel`, `Shoot`, `PassTurn`, `PlayBotShot`, `Game::DuelView`, `Game::DuelPlanner`, bot, broadcast and deadline jobs, queue config
- [ ] controller, policy, routes, seat channel, views, CSS, Stimulus, locales en and fr
- [ ] tests: operations, view leak, planner, deck builder, jobs, policy, controller, matrix rows; system tests of a practice duel played to its end on phone (taps) and desktop (keyboard)
- [ ] seeded planner test: over fixed seeds the planner beats a safe-instinct player clearly; measure the planner's cost per shot and record it in Implementation Notes

**Acceptance Criteria:**
- Given a player with a usable deck, when they tap the practice button on the Duels screen, then a board opens against "Bot" with "Deck drawn from the catalog" and no timer.
- Given the player's shot, when they open a hand card's details, tap VISER, a target, then TIRER SUR, then the shot resolves with its figures in the banner and journal and the bot answers within seconds.
- Given a practice duel that ends, then the result reads "Practice: counts for nothing." and nothing enters the record, history, capsules or achievements.
- Given any page, stream message or export of a duel, when read by a seat, then the other queue's order and database ids are absent.
- Given the same shot token twice, then one shot exists.
- Given fixed seeds, when the planner plays a safe-instinct player, then it wins clearly more often.

## Implementation Notes

- Planner cost: 117 to 194 ms per shot on a development machine (12 options x 32 endings, measured by `duel_planner_test.rb`), well inside the 1 s the bot waits before shooting. The plan is Monte Carlo: each option meets the same 32 endings (same draws and rolls), the other queue's hidden cards are drawn from its visible hand, both sides then play a greedy policy; the ending's life margin breaks ties of luck. Against the safest-shot player it won about 64 % of 120 seeded games (both seats) and the test pins 58 % over 80.
- A shot that takes a life below zero is stored at zero (the shot row check refuses a negative life).
- The practice `mode` column carries the filter; a version-2 duel keeps `practice` false (its check demands it), so the readers that filtered `practice` now filter `mode <> 'practice'`.
- The legacy seated-seat unique index is dropped by its own migration; the live and practice partial indexes already hold the rules.
- A second start while a practice duel is seated returns that duel.

## Plan Change Log

## Review Triage Log

## Verification

**Commands:**
- `bin/rails test test/domains/game test/controllers/duels_controller_test.rb test/policies` -- expected: pass
- `bin/rails test test/system/<touched file>.rb` one file at a time -- expected: pass
- `npm run test:js`, `npm run format:check`, `npm run lint:css`, `bin/rails zeitwerk:check`, `bundle exec packwerk check`, `script/check_planning_references`, `script/check_file_sizes`, `bundle exec rubocop` -- expected: pass

## Auto Run Result

Built. Unit, controller, policy, vitest and the four touched system files pass; packwerk, zeitwerk, rubocop, i18n-tasks missing, file sizes, planning references, prettier and stylelint pass.

Quick review: planner ran inside the duel lock (patched: planned before the lock, state re-checked inside); a failing bot job retried forever (patched: discarded and reported). Accepted: practice finish still counts in the metrics counter and sends a player-stream notice; a double-tapped pass shows a not-your-move notice; the bot queue order is slot order and would leak positions if the engine ever shuffles it.
