---
title: 'A turn resolves lane by lane, and worn cards show after the last lane'
type: 'feature'
ticket: '5'
created: '2026-12-10'
status: built
baseline_revision: '6c80f4369'
route: 'full'
route_source: 'auto'
review: 'none'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: false
context: ['{project-root}/AGENTS.md', '{project-root}/docs/design-system.md']
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** When a lanes turn is revealed the board jumps to its end state: the player never sees what happened.

**Approach:** Stage each unseen revealed turn on the board (Reveal, Strike lane by lane, Wear, draw) from the view's turn entry, then record it as seen with `Game::SeeDuelTurns`.

## Boundaries & Constraints

**Always:** AGENTS.md rules; server renders all markup (staged cards, effects and words are server markup cloned by the script; no `style` attribute, no `createElement`/`innerHTML`; `element.animate` and custom properties are fine). Every figure comes from the view; the script decides no rule. Animations snap (short, hard stop, stepped for the bar and figures). No new sentence on the board; "+n" figures only. Reduced motion (`lib/motion.ts#motionReduced`): nothing dashes, shakes, flashes, pulses or loops. At full motion never more than 3 flashes in any second (score segments excepted). No text dimmed by opacity.

**Never:** No journal, opponent's hand, card details, clock, result screen, screen-reader turn sentence or phone layout (later tickets). No change to the engine, `PlaceCards`, the shooting duel or `DuelClock`'s existing constants. The next turn's deadline is not lengthened here (a later ticket does).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Reveal | board with an unseen turn connects (push, POST response or page load) | starts from the board before the reveal (previous scores and bar, older cards at their DEF before, own placed cards, no opponent card of the turn, hand without the drawn cards); own cards settle (180ms), opponent's drop in one after another (260ms, 240ms apart) with white flash and thud; lane figures change then | none |
| Strike | lanes left to right, first 460ms after the last landing | empty lane skipped; frame, wind-up, dash to the strip (a side facing nobody runs through), white flash on the cards hit, board flash and shake (harder at 10+), cards spring back; no blow: dust and shudder; then the two blows, player's first: spark to that end of the bar, "+n", score counts up, segments switch one at a time (12-40ms a point). Flashing lanes start at least 1s apart | none |
| Wear | after the last lane's blows | all worn DEF change at once (arrow, "DEF 3 sur 8"), 0-DEF cards grey their art and frame (250ms), 700ms later leave and the others close up (240ms); then the drawn cards come into the hand and Placing opens | none |
| Reduced motion | any of the above | cards appear in place; each lane's frame still while counted, lanes 500ms apart; bar and scores jump once a lane; figures change then 0-DEF cards disappear | none |
| While staging | hand and RÉVÉLER | inert; the other seat's ready chip hidden; a newer push waits for the staging to end | none |
| Seen | staging ends | one POST with the turn number; `seen_turn` set; reload replays nothing | POST failure ignored (replays on reload) |
| Same turn again | newer board before the POST lands | not replayed in this page | |
| Left mid-staging | navigation, disconnect | timers and animations stop, final board restored, not marked seen | |
| Turn 4 | finished duel pushed | staged the same, ends on the final board | |
| `SeeDuelTurns` | turn n | `seen_turn = max(seen, min(n, revealed_turns))`, no event, `move_number` unchanged | other kind of duel: `:superseded`; no seat: `:duel_not_found` |

</intent-contract>

## Code Map

- `app/domains/game/app/models/game/lanes_duel_view.rb` -- `turns` (latest first): `Turn(number, unseen, mine, theirs, lanes)`; `mine/theirs` are `Placed(card, lane)` (nil if nothing placed); each `Strike(number, mine_dealt, theirs_dealt, mine_cards, theirs_cards, ...)` where `*_cards` is every card of that side in the lane at the strike, in order, as `Wear(card: Face(defence = before), before, after)` -- so it gives the lane's composition during the turn (`after == 0` goes out). Add to `Turn` the viewer's own hand indices drawn after that turn (`draw_order(role)[HAND + cards placed in earlier turns, cards placed this turn]`), own seat only; update `lanes_duel_view_test.rb`.
- `app/domains/game/app/operations/game/see_duel_turns.rb` (new, model `see_duel_shots.rb`, any mode); `app/controllers/duel_seens_controller.rb` + existing route `duels/:token/seen` and `DuelPolicy#see?`: for a lanes duel call `SeeDuelTurns(player:, token:, turn:)` and `head :no_content` (failure: `head :unprocessable_content`); keep the shooting behaviour. A shooting duel reaching `SeeDuelTurns` fails `:superseded` (`duel.current_rules?` / `lanes?`). `errors.game.*` strings if a new code is shown to anyone.
- `app/models/lanes_board.rb`, `app/views/duels/lanes/` -- render, per unseen turn (oldest first), a `<template>` replay: the three lanes as they stood (cards of both sides with their DEF before, own and opponent's cards of this turn marked, a nested after-face template for worn cards, `after == 0` marked out), the two scores before the turn (current minus dealt of this and later turns), per-lane dealt, turn label, drawn hand indices, and the seen URL. Reuse `_face.html.erb` (`card.with(defence:)`; `full_defence` gives the worn display). Partials are also rendered by the stream job: no request helpers, no `current_player`. Effects (flash, frame, ring, dust, spark, "+n" pop) are hidden server elements. Never render `view.board` or `view.theirs.hand`.
- `app/frontend/controllers/duel_lanes_controller.ts` (379 lines; limit 400) -- put the staging in `app/frontend/lib/duel_lanes_stage.ts` (pure timeline: ordered timed steps from the replay's data, full and reduced; unit-testable) and a runner module (DOM, `element.animate`, timers, abortable), or a second controller only if the one-root rule still holds. On connect: if a replay turn is unplayed for this duel token (module-level record, as drafts), set `data-staging` on the board, show the staged lanes in place of the final ones (keep the final nodes, restore them after), play, then restore, POST seen (`lib/request.ts#postForm`), open placing. `beforeStream` must make a newer board wait for the staging (see how `duel_controller.ts` chains `playing`); keep the existing stale and drag rules. `disconnect` aborts and restores. Focus never on `body`.
- `app/frontend/styles/` -- new `lanes-board-impact.css` imported in `entrypoints/application.css`; DESIGN "Reveal", "Strike", "Wear": corner brackets 18px/3px `--color-text-max` outside the struck lane; 28px square ring; flash `--color-text-max` 30% (50% for 10+), shake 6px (10px), 460ms; 0-DEF card: art grey under `--color-panel-sunken` veil, frame `--color-dim`, values at full opacity. Reference `forge-duel-lanes/mockup/Main.dc.html` (`clash`, `revealIn`, `endTurn`) for the feel, not the contract.
- `app/domains/game/app/models/game/duel_clock.rb` -- add `TURN_STAGING` (do not touch `STAGING`, the shooting one): the longest staging the timeline can plan (3 cards a side a lane, big blows, wear), rounded up to whole seconds; a vitest test imports `duel_clock.rb?raw` and asserts the planned worst case fits it.
- Tests: `app/domains/game/test/` for `SeeDuelTurns`; `test/controllers/lanes_duel_pages_test.rb` (replay markup, none once seen, the POST; `assert_html_fixture "lanes_board_reveal"` written with `HTML_FIXTURES=write`; helpers `play_lanes_turn`, `rigged_lanes_duel`); lib + happy-dom controller tests with fake timers from that fixture: order (reveal, lanes 1-3, wear, leave, draw), flash limit (sliding 1s window), reduced motion, seen POST once, push waits, disconnect restores. `test/system/lanes_duel_test.rb`: keep the existing tests passing (they now see a staging: wait with retrying matchers); add: a board already open receives a reveal; a MutationObserver installed in the page records that the last lane struck before the out card left its lane and before worn figures showed; new scores; "DEF n of m" in the card; the same under reduced motion (`data-motion="reduced"`, see how existing system tests set it) ends on the same board with no shake or flash animation (`document.getAnimations()` or the recorded effects); a reload replays nothing.

## Tasks & Acceptance

**Execution:**
- [x] files of the Code Map -- view, operation, controller, markup, lib, styles, constant
- [x] tests of the Code Map -- every matrix row

**Acceptance Criteria:**
- Given a revealed turn, when the board plays it, then new scores, worn DEF and the out card's departure show only after the last lane has struck.
- Given reduced motion, when the same turn plays, then it ends on the same board with nothing shaking or flashing.

## Implementation Notes

- Dash afterimages, impact sparks and the landing dust of the design are not drawn. `TURN_STAGING` (11 s) is not yet used by a deadline.
- Not checked on a phone or in Firefox, nor by eye at real speed. No review pass (level none); owed to the end review.
- Possible older fault, unverified: `Game::SeeDuelShots` returns a Failure early from `call`.
- Verification: 7443 Ruby tests and 1789 vitest tests passing, `lanes_duel_test` system tests passing.

## Plan Change Log

## Review Triage Log

## Verification

**Commands:**
- `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_lanes PARALLEL_WORKERS=4 CHROME_BIN=/usr/bin/chromium bin/rails test <touched and related test files>` -- green (Postgres already runs; never `docker compose up`, never the whole system suite, never `bin/ci`); run `test/system/lanes_duel_test.rb` by name
- `npm run test:js`; `npm run format:check`; `npm run lint:css`; `npm run lint:js`; `npm run typecheck`
- `bundle exec rubocop <touched>`; `bundle exec packwerk check`; `bin/rails zeitwerk:check`; `bundle exec i18n-tasks missing`; each `script/check_*` -- clean (`check_package_todo` already fails on this branch; never add to a `package_todo.yml`, never grow an allowance file)
