---
title: 'A player places cards and both placements are revealed together'
type: 'feature'
ticket: '3'
created: '2026-12-10'
status: 'built'
baseline_revision: '9925ea29a'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
followup_review_recommended: false
context: ['{project-root}/AGENTS.md', '{project-root}/docs/design-system.md']
warnings: ['oversized']
deferred:
  - summary: >-
      A board pushed late can replace a newer one: nothing drops a view whose move_number is not greater than the one shown.
    evidence: |-
      The duels queue runs several threads, so the stream job of a first commit can broadcast after the reveal's. The board carries data-move-number; the screen's guard is the placing story's.
    location: >-
      app/frontend/controllers/duel_lanes_controller.ts
    severity: medium
---

<intent-contract>

## Intent

**Problem:** A lanes duel cannot be played: nothing records a placement or reveals a turn, and the seats' stream skips lanes duels.

**Approach:** Add `Game::PlaceCards`, the reveal step run by the second placement, its POST, and a push of each human seat's own board after commit. Secrecy: nothing of the other seat's placement reaches a page, stream, event or JSON before the reveal.

## Boundaries & Constraints

**Always:** AGENTS.md rules. `PlaceCards(player:, token:, turn:, cards:)` under the duel lock first returns the seat's stored rows of that turn as success whatever the payload; then requires a duel of the current rules version (`:superseded`), `active` and awaiting that turn (`:turn_over`); then writes what the engine's refusal lets through (`:no_card, :too_many_cards, :card_not_in_hand, :lane_full, :over_turn_budget`). Rows are written in the order the cards join (`position`); a seat with no room confirming none is one row with no card. Each commit and each reveal increments `move_number`. The first placement of a turn publishes `Game::DuelCardsPlaced` with duel id, seat role and turn only, never a card or lane. The completing one reveals in the same transaction and publishes `Game::DuelTurnRevealed`, or, when turn 4 ends the duel, finishes through `DuelTurnSteps.finish` (capsule, stake, `DuelFinished`). One event per operation. Nothing is enqueued or broadcast inside the transaction. Every figure comes from the engine. Both locales. No planning ids.

**Never:** No placing UI (drag, taps, keyboard, forms on the board: a later story), no animation, no clock, no overdue reveal, no presence change for lanes, no bot, no result screen, no export change (it already leaves active lanes duels out; keep it so), no schema change, no change to engine rules.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| First placement | 1-3 hand cards, active, awaited turn | rows stored in order, `move_number`+1, `DuelCardsPlaced`, other seat's view differs by ready mark and `move_number` only | none |
| Second placement | other seat commits | one reveal: scores, cards out, `revealed_turns`, next deadline (live: now + `DuelClock::TURN`; deferred: now + `turn_days` days; practice: none), deadline job (and bot job for practice) enqueued after commit, `DuelTurnRevealed` | none |
| No room | lanes full or no card within budget, `cards: []` | one row without card | none |
| Repeat | same seat, same turn, any payload, before or after the reveal or the end | stored rows, nothing written, nothing published | success |
| Empty with room | `cards: []` | refused | `:no_card` |
| Bad cards | 4 cards / not in hand, repeated or not an integer / lane full or not 1-3 / over budget | refused, nothing written | the matching code |
| Wrong turn or ended | turn not awaited, or duel finished/not started | refused | `:turn_over` |
| Old duel | shooting or rounds duel | refused | `:superseded` |
| Not seated | other player, unknown token, banned | refused | `:duel_not_found` or the existing player failure; the POST answers 403 as `shoot?` does |
| Two at once | both seats commit concurrently | exactly one reveal | none |
| Turn 4 | second placement | finished on points (or draw), capsule per `DuelCapsule`, trade stake settled, `DuelFinished` only | none |
| Stream | after commit | each human seat gets its own board in each locale; the bot's seat nothing | none |
| Page after own commit | reload | own committed cards in their lanes, their hand places empty, BUDGET spent, button reads PRÊT / READY | none |
| Other ready | | a "PRÊT" mark by the opponent's name, nothing else | none |

</intent-contract>

## Code Map

Paths under `app/domains/game/app/` unless they start with another folder.

- `operations/game/place_cards.rb` (new) -- model on `shoot.rb`: `class PlaceCards < Operation`, `include DuelTurnSteps`; `require_player`, `seated_duel`, then `transaction { duel, seats = lock_duel(duel) ... }` (`duel_steps.rb`). `cards` is an array of `{ card:, lane: }` (integers or nil). Hand: `rules = DuelRules.for(duel.rules_version)`, `rules.hand(duel.revealed_board, role, duel.draw_order(role))`, `rules.refusal(board, hand, role, [rules::Placement])` returns a code or nil (raises `DuelOver`; guard state first). "Current version" is `duel.current_rules?` (see `accept_challenge.rb`); a shooting/rounds duel must fail `:superseded`, not crash. Stored rows are `Game::DuelPlacement` (`duel_id, turn, role, position, card_index, lane`; `Duel#placements` is a loaded-once ordered association: reload after writing).
- `operations/game/duel_turn_steps.rb` -- add `reveal(duel, seats)`: replay including the new turn (`Duel#revealed_board` reads `revealed_turns` and `placements`), store `challenger_score/opponent_score`, `challenger_cards_out/opponent_cards_out` (check the column names in `db/schema.rb`), `revealed_turns`, `move_number`, `move_deadline_at`; if `board.over?` call `finish(duel, seats, ending: board.ending, winner: board.result, attributes:)` (result is `:challenger/:opponent/:draw`) else `turn_published(DuelTurnRevealed, duel, seats)` and `enqueue_deadline` / `enqueue_bot` (existing helpers; the jobs themselves skip lanes duels until later stories — check `enqueue_deadline` for a deferred lanes duel does not enqueue a reminder that crashes on a nil shooter: `jobs/game/duel_reminder_job.rb` and its operation). Do not hold or settle seum for lanes turns.
- `events/game/duel_cards_placed.rb`, `duel_turn_revealed.rb` (new, as `duel_shot_played.rb`). Publish `DuelCardsPlaced` with `publish(..., stream_name: Operation.stream_name(...))` as `duel_turn_steps.rb` does. Check `config/initializers/event_store.rb` subscribers; only `DuelStream` needs the two new events. `PlayerStream`/push must not receive them.
- `app/controllers/duel_placements_controller.rb` (new) + route `post "duels/:token/placements" => "duel_placements#create", as: :duel_placements` beside the shots route in `config/routes.rb`; `DuelPolicy#place? = seated?`. Params `turn`, `cards[][card]`, `cards[][lane]` (`params.permit(cards: %i[card lane])`, `Integer(x, exception: false)`; hostile shapes must not 500). Mirror `duel_shots_controller.rb`: failure redirects to the duel with `Game::PlaceCards.failure_message`; success `turbo_stream.replace("duel-board", partial: "duels/lanes/board", locals: { board: })` reloading the duel, or a 303 redirect for html. A finished duel's html redirect lands on the duels screen as today.
- `errors.game.<code>` in `config/locales/en.yml` and `fr.yml` for `turn_over, no_card, too_many_cards` ("Trois cartes par tour" / "Three cards a turn"), `card_not_in_hand, lane_full, over_turn_budget` (and `superseded`, `duel_not_found` if absent); `i18n-tasks` cannot see them. See `Operation.failure_message`.
- `app/models/duel_stream.rb` -- add `DuelCardsPlaced`, `DuelTurnRevealed` to `EVENTS`.
- `app/jobs/duel_stream_job.rb` -- dispatch by kind: lanes started duels broadcast `duels/lanes/board` with `LanesBoard.new(duel, seat, locale:)` to `seat`'s own `DuelStream.streamables(seat.stream_key)` in each locale; bot seats excluded; shooting unchanged; no presence push for lanes. `queries/game/duel_for_board.rb` may preload `:placements`.
- `app/controllers/duels_controller.rb` / `app/views/duels/play.html.erb` -- the lanes page subscribes with `turbo_stream_from(*DuelStream.streamables(key), channel: DuelSeatChannel)` (LanesBoard exposes the stream key). A pushed board of a finished duel must render (no turn, no budget, no button; scores stand): handle `turn`/`budget` nil in `app/views/duels/lanes/*` and `LanesBoard`.
- `app/models/lanes_board.rb` + `app/views/duels/lanes/` -- the view (`game/lanes_duel_view.rb`) gives `committed` (nil, or `Placed(card: Face, lane)`; `[]` for no card), `other_ready`, `move_number`. Own committed cards are appended to own side of their lanes (no cost badge), their hand places become the empty frame, `spent` is their cost sum, the button reads "PRÊT"/"READY" with the pixel check (`check.svg`), lime on sunken with a 2px lime inset, not the disabled grey. `other_ready`: a "PRÊT" chip with the check, framed in `--color-lanes-theirs`, beside the opponent's name in the header; nothing there otherwise. Board root carries `data-move-number`. Lane figures stay the view's (preview is a later story). No other new text. Never render `view.board` or `view.theirs.hand`.
- Tests: domain `app/domains/game/test/place_cards_test.rb` (helpers in `test/support/lanes_duels.rb`; set draw orders and card values explicitly, `rigged_lanes_duel`), including each refusal, retry after reveal, concurrent commits giving one reveal (look for existing threaded tests in the repo for the pattern; if transactional tests prevent real threads, use `self.use_transactional_tests = false` with cleanup, or the repo's helper), a four-turn duel replayed to stored scores, a staked trade duel settled at turn 4 (see `trade_duel_test.rb`). Update `test/models/lanes_duel_notices_test.rb` (the stream job now broadcasts lanes). Controller test for the POST and policy. Two-session secrecy test (integration or job level) in `test/`: after the first seat commits, its cards show in its own stream only; the other seat's pushed HTML (both locales) and page are the same before and after but for the ready mark and move number (normalise exactly those two, plus CSRF tokens); then both see the same revealed cards. Also assert event data and the export (`PlayerExport`) carry no card or lane of the unrevealed turn. Regenerate `test/frontend_fixtures/lanes_board.html` if markup changes (`HTML_FIXTURES=write`).

## Tasks & Acceptance

**Execution:**
- [x] files of the Code Map -- operation, reveal, events, controller, route, policy, stream, board states, locales
- [x] tests of the Code Map -- every matrix row

**Acceptance Criteria:**
- Given one seat has committed, when every page, stream message, event and JSON the other seat can read is read, then none names the committed cards or lanes.
- Given both have committed, then both seats' boards show the same lanes, mirrored.
- Given a duel played to turn 4, when its stored placements are replayed, then the scores and cards out equal the stored ones.

## Implementation Notes

- `move_number` goes up once per placement: a completed turn adds 2.
- The lanes page subscribes through `DuelSeatChannel`, which renews the seat's presence lease in live mode.
- Deadline, reminder and bot jobs are enqueued but do nothing for a lanes duel yet.

### Review record: every broadcast, page and JSON of a lanes duel, as read

Placement rows are read only by `PlaceCards`, `Duel#revealed_board` (turns up to `revealed_turns`) and `LanesDuelView` (own rows, and a boolean for the other seat), as a search of `app/`, `lib/` and `config/` for the table, model and association shows.

| Output | What it holds of an unrevealed turn |
|--------|-------------------------------------|
| Stream: `DuelStreamJob`, one lanes board per human seat and locale | the seat's own cards; of the other seat the ready mark |
| Stream: `PlayerStreamJob` and push notices | subscribed to neither new event; nothing of a placement |
| Page: `duels#play` and the `duel_placements#create` response | the same board as the stream |
| Page: `duels#show`, challenge sheets (`ChallengeView`, before the start), trade pages, bell, profiles, back-office | no placement is read |
| JSON: `PlayerExport` | lanes duels are left out |
| Events: `DuelCardsPlaced` (duel id, role, turn), `DuelTurnRevealed` (duel id, players, trade) | no card or lane |
| Job arguments | duel id, token, move number |
| Server request log | records the posted cards and lanes; no player can read it |

`view.board` (both decks) and `view.theirs.hand` are rendered nowhere.

## Plan Change Log

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: 2 findings — high 0, medium 1, low 1, false 0, maybe-false 0
- findings:
  - `[medium]` `[defer]` A late push can overwrite a newer board — real narrow race; dropping stale views belongs to the placing story.
  - `[low]` `[patch]` A design-intent comment above `.button--ready` — removed.

## Verification

**Commands:**
- `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_lanes PARALLEL_WORKERS=4 CHROME_BIN=/usr/bin/chromium bin/rails test <touched and related test files>` -- green (Postgres already runs; never `docker compose up`, never the whole system suite, never `bin/ci`; `test/system/lanes_duel_test.rb` still passes)
- `npm run test:js`; `npm run format:check`; `npm run lint:css`; `npm run lint:js`
- `bundle exec rubocop <touched>`; `bundle exec packwerk check`; `bin/rails zeitwerk:check`; `bundle exec i18n-tasks missing`; each `script/check_*` -- clean (`check_package_todo` already fails on this branch; never add to a `package_todo.yml`)

## Auto Run Result

- `Game::PlaceCards` takes a turn's cards, the second placement reveals it in the same transaction, turn 4 finishes the duel, and each human seat is pushed its own board.
- Files: `place_cards.rb`, `duel_turn_steps.rb` (`reveal`), two events, `duel_placements_controller.rb` with route and policy, `duel_stream_job.rb`, `duel_stream.rb`, `lanes_board.rb` and its partials, the `ready` button variant, locales, tests.
- Review: 1 patched (low), 1 deferred (medium), none rejected. Follow-up review recommended: false.
- Verification: game domain, duel controllers, integration, jobs, models, channels, components, policies and the lanes system test (2417 runs, 0 failures), `npm run test:js` (1742), format, CSS and TS lint, rubocop, packwerk, zeitwerk, i18n-tasks, brakeman clean; `script/check_*` clean except `check_package_todo`, which already failed on the branch.
- Residual risks: the ready button and chip not seen in a real browser; a practice duel waits for the bot, and an overdue turn stays open, until later stories.
