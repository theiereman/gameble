---
title: 'Live challenges between friends'
type: 'feature'
ticket: '5'
created: '2026-12-02'
status: 'built'
baseline_revision: '65d5b9f493cea76e5df40c0ea76b63d29597b88a'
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

**Problem:** A player can duel the bot but not a friend: there is no way to send, receive, accept, refuse, cancel or lapse a live challenge under rules version 2, nor to know which friends can receive one.

**Approach:** Live `Game::ChallengeFriend`, `AcceptChallenge`, `RefuseChallenge` (silent), `CancelChallenge` and `LapseChallenge` (already present, extend to version 2) on friends reachable now (`Game::ReachableFriends`), each seat's snapshot written by the operation that commits it through `Game::FrozenDeck.for(player)`, the first shooter drawn with `SecureRandom` at acceptance, one stream per seat, the "Défier un ami" sheet on the Duels screen and the "Challenge received" dialog showing the challenger's 8 cards sorted by cost.

## Boundaries & Constraints

**Always:** Architecture AD-54 to AD-56, spec `spec-gameble/duel-rules.md` (Starting a duel, Live), UX Duels rows (Duels screen, Défier un ami, Challenge received) and DESIGN.md Duels, `docs/design-system.md`, AGENTS.md rules (operations write and return Success/Failure(:code), GET never writes, Pundit policy per action, tokens never ids, en and fr strings plus dynamic `errors.<domain>.<code>` keys by hand, server-rendered HTML with `<template>`s, `gameble:*` events only from `lib/events.ts`, no style attributes, file-size limits, no planning ids or explanatory comments in code, jobs after commit, broadcasts through a job). Challenge: `ChallengeFriend` checks friendship, `Visibility.open_to_friends?`, friend reachable (`accounts_players.reachable_until`, set by `PlayerStreamChannel` via `Accounts::NoteReachable`), neither player busy in a live seat (partial unique indexes per mode hold one seated and one invited live seat), the challenger's deck complete (`:deck_incomplete`); it writes duel state `challenged`, mode `live`, rules version 2, the challenger's snapshot only, the challenger seat `seated`, the opponent seat `invited`, `move_deadline_at` now plus 60 s (`DuelClock::ACCEPT`), publishes `DuelChallengeSent`, and enqueues after commit the lapse deadline job (deadline plus 2 s) and the broadcasts. `AcceptChallenge` (the invited friend only) locks, rechecks state, `move_number` and deadline, freezes the friend's deck via `FrozenDeck.for` (`:deck_incomplete`), writes the opponent snapshot, draws the first shooter with `SecureRandom`, sets lives as `StartPracticeDuel` does, state `active`, both seats `seated`, publishes `DuelChallengeAccepted`, broadcasts both seat streams. `RefuseChallenge` ends it silently: the challenger's seat can observe nothing (no broadcast, no notice, no visible `move_number` change); the friend's invitation disappears. `CancelChallenge` (challenger only, while challenged) ends it `cancelled`, publishes `DuelChallengeCancelled`; both players' streams learn. `LapseChallenge` past 60 s handles version 2 and live mode (`lapsed`, no result). A deck edited after send or accept never changes the duel (read only the snapshot afterwards). The recipient's dialog and the challenger's 8 cards come through `DuelView.for` (before the start it gives the other seat's snapshot only, sorted by cost then title then card-season token, never its order, deck name or recipe). Reuse `DuelSteps` (`lock_duel`, `due`, `lapse`, `end_challenge`, `duel_published`), `DuelShooting` helpers, `StartPracticeDuel`'s snapshot shape. Do not touch deck code (`CreateGameDecks`, `EffectiveDeck`, `DeckBuilder`, deck list): another lane edits it; call `Game::FrozenDeck.for(player)` only. Migrations, if any, use 20261202170000+, expand/contract; regenerate `db/schema.rb` as AGENTS.md says.

**Never:** The live clock, passed turns, the presence lease, absence (ticket 6), deferred or staked challenges, challenges from trades, ranked duels, `EndDuelsOfRemovedPlayer`, rewards and records, the game playing for a player, `i18n-tasks normalize`, hand-editing `schema.rb`, version 1 duel changes.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Send | reachable friend, both decks complete, nobody busy | duel `challenged`, challenger snapshot, friend sees the dialog on any screen | none |
| Not reachable | friend with no page open or past `reachable_until` | no DÉFIER for them; operation refuses | `:friend_unreachable` |
| Not a friend / private | stranger or friend not open to friends | refuses | `:not_friends` |
| Busy | either player seated or invited in a live seat | refuses | `:already_in_duel`, `:friend_busy` |
| Incomplete deck | fewer than 8 usable cards | refuses at send, or at accept | `:deck_incomplete` |
| Accept | invited friend within 60 s, `move_number` matches | duel `active`, first shooter random, both snapshots, both boards open, shots playable | none |
| Late accept | past the deadline | refuses; lapse ends it | `:challenge_over` |
| Refuse | invited friend | gone for the friend; nothing changes for the challenger | none |
| Cancel | challenger while challenged | `cancelled`, the friend's dialog closes | `:not_your_move` for others |
| Lapse | 60 s passed, no answer | `lapsed`, no result, no reward, seats left | stale `move_number` is a no-op |
| Deck edited after send | edit the deck | the duel plays the frozen cards | none |
| Foreign viewer | non seat viewer | policy refuses | as other pages |
| Leak | any page, stream or dialog | other queue's order and database ids absent | tested |

</intent-contract>

## Code Map

- `app/domains/game/app/operations/game/{lapse_challenge,duel_steps,duel_shooting,start_practice_duel,shoot}.rb` -- operation style, lock, `due`, `lapse`, snapshot shape; extend `LapseChallenge` to version 2; keep files under 400 lines (a `DuelChallenging` concern if needed).
- `app/domains/game/app/models/game/{duel,duel_seat,duel_clock,frozen_deck,duel_view,duel_rules/v2}.rb`, `queries/game/{duels_due,duel_in_progress,friends_presence,duel_seat_by_key,duel_by_token}.rb` -- `DuelClock::ACCEPT`, `Game::Visibility.open_to_friends?`, `FriendsOf`, `Friendship`; add `Game::ReachableFriends` (reachable now, open to friends, not busy) and a query for a player's pending challenge.
- `app/domains/game/app/events/game/duel_challenge_{sent,accepted,refused,cancelled,lapsed}.rb`, `handlers/game/` -- events exist; handlers enqueue broadcasts after commit and never publish.
- `app/domains/game/app/jobs/game/{duel_deadline_job,sweep_duel_deadlines_job,duel_deadlines}.rb`, `app/jobs/{duel_stream_job,player_stream_job}.rb` -- the lapse job after commit; stream jobs render per seat and per player.
- `app/domains/accounts/app/operations/accounts/note_reachable.rb`, `app/channels/{player_stream_channel,duel_seat_channel}.rb`, `app/models/duel_stream.rb` -- reachability and seat streams.
- `app/controllers/{duels,duel_practices,duel_shots,duel_passes}_controller.rb`, `app/policies/duel_policy.rb`, `config/routes.rb` (duel routes near line 108) -- a challenges controller with a Pundit policy per action: send, accept, refuse, cancel; the page of a `challenged` duel shows the challenger's waiting state.
- `app/models/{duel_board,duel_history,duel_screen}.rb`, `app/views/duels/*`, `app/components/bottom_sheet_component.*`, the layout (the dialog over any signed-in screen, fed by the player stream), `app/frontend/controllers/{dialog,dialog_opener,bottom_sheet,duel}_controller.ts`, `app/frontend/lib/{events,duel}.ts`, `app/frontend/styles/duel*.css` -- "DÉFIER UN AMI" sheet on the Duels screen listing reachable friends, a waiting state with cancel, the "Challenge received" dialog with accept and refuse and the challenger's 8 cards sorted by cost; on acceptance both browsers go to the board.
- `config/locales/{en,fr}.yml` -- new keys and `errors.game.<code>` for every new Failure code.
- `test/support/{duels,live_duels}.rb`, `test/domains/game/*`, `test/controllers`, `test/policies`, a new `test/system/live_duel_test.rb` -- two-browser system test.

## Tasks & Acceptance

**Execution:**
- [ ] `Game::ReachableFriends` (and a migration only if a column or index is missing) -- feeds every live DÉFIER and `ChallengeFriend`
- [ ] `Game::ChallengeFriend`, `AcceptChallenge`, `RefuseChallenge`, `CancelChallenge`, `LapseChallenge` (version 2, live) -- operations, events, after-commit jobs, per-seat broadcasts
- [ ] controller, policy, routes, handlers, stream jobs, dialog and sheet views, Stimulus, CSS, en and fr locales
- [ ] tests: operations for every matrix row, ReachableFriends, snapshot unchanged after a deck edit, silent refusal, leak, policy, controller, jobs after commit; the two-browser system test (challenge, accept, a few shots, refusal, deck edit)

**Acceptance Criteria:**
- Given two reachable friends with complete decks, when one taps DÉFIER UN AMI then DÉFIER on the other, then the friend sees "Challenge received" over any screen with the challenger's 8 cards sorted by cost and no queue order.
- Given the dialog, when they accept within 60 s, then both browsers open the board, the first shooter is random, and shots play.
- Given a refusal, then nothing the challenger sees changes.
- Given a challenge unanswered for 60 s, then it lapses with no result and both players are free.
- Given a deck edited after sending or accepting, then the duel's cards are unchanged.
- Given any page, stream message or dialog, then the other queue's order and database ids are absent.

## Implementation Notes

## Plan Change Log

## Review Triage Log

## Verification

**Commands:**
- `bin/rails test test/domains/game test/controllers test/policies` -- expected: pass
- `bin/rails test test/system/<touched file>.rb` one file at a time -- expected: pass
- `npm run test:js`, `npm run format:check`, `npm run lint:css`, `npx tsc --noEmit`, `bin/rails zeitwerk:check`, `bundle exec packwerk check`, `script/check_planning_references`, `script/check_file_sizes`, `bundle exec rubocop`, `bundle exec i18n-tasks missing` -- expected: pass

## Auto Run Result

Built. Operations, queries, controller, policy, stream jobs, dialog and sheet, locales and tests are in; LapseChallenge already served version 2, and DuelDeadlines now settles version-2 challenges; no migration. Unit, controller, policy and job tests, the two-browser system file live_duel_test.rb (repeatedly green), vitest, format, css lint, tsc, packwerk, zeitwerk, rubocop, i18n-tasks missing, file sizes and planning references pass.

Quick review (own reviewer subagent): patched the wrong error text for a non-friend (now :not_a_friend), a system-test race on the challenger stream (waits for it to connect), comments removed from new files, and a refused friend visiting the duel page is redirected to the Duels screen. Accepted: the dialog has no countdown; the challenger Duels screen shows no sent-challenge state (waiting lives on the duel page); one extra layout query per signed-in page (eleven query pins raised by one); a refusal is invisible to the challenger until the 60 s lapse.
