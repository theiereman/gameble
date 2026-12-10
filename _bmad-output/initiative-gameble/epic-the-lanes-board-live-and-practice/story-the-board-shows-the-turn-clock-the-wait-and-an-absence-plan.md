---
title: 'The board shows the turn clock, the wait and an absence'
type: 'feature'
ticket: '9'
created: '2026-12-10'
status: built
baseline_revision: 'd1a7b6cb9'
route: 'full'
route_source: 'auto'
review: ''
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

**Problem:** A live lanes board shows no clock, says nothing of an empty turn or a lost connection, and heads a duel ended by absence as if it were any other result.

**Approach:** The board gets the Turn clock, which submits what is laid out at 0, the empty-turn warning, the two connection lines and the two absence headings. UX: `_bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md` (rows Turn clock, Duel result, Own connection lost, Opponent disconnected, copy deck "Duel (lanes") and `DESIGN.md` ("Turn clock", "Duel time and absence", "Duel result").

## Boundaries & Constraints

**Always:** the duel is read through its seat view (`LanesDuelView`); every string in en and fr (French U+202F before : ; ? !); only the listed text; clock hidden from assistive technology, seconds never announced (only the words of a connection line are in a live region, their seconds `aria-hidden`); nothing blinks, pulses or shakes; partials render from `DuelStreamJob` and `DuelPlacementsController` too; no `style` attribute in server HTML; no markup built in script; text >= 10px; the server keeps the clock and the game never plays for a player.

**Never:** server clock rules (`DuelClock` logic, deadline operations, `NoteDuelPresence`) unchanged; no bot or practice-specific work; nothing of the shooting duel changes; no new sheet, sound or notification; no system-event outside `lib/events.ts` for page chrome.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Live turn open | live active duel with a deadline | in the header beside "Tour n / 4": 40px ring, "<s> s" inside (never above 45, also while a reveal is staged), text colour, alert colour from 10 s and under; `aria-hidden`; shown also after RÉVÉLER; hidden while a turn is staged | none |
| No clock | practice, deferred, finished | no clock element | none |
| At 0 s | cards laid out, not confirmed | drag cancelled, selection dropped, the layout submitted once as RÉVÉLER would | none |
| At 0 s | nothing laid out, or already confirmed or sending | drag and selection dropped; nothing sent | none |
| Empty turn | viewer's last revealed turn was empty, duel active | band line "Tour vide : encore un et vous perdez le duel." (alert colour) until they lay a card; not shown for a no-room turn confirmed empty | hidden while an error or connection line shows |
| Send refused/lost | POST fails (network, or an error response that is not a redirect) | layout kept, RÉVÉLER enabled, "Envoi impossible, réessayez." | a redirected business refusal keeps its flash |
| Friend away | view `away_until` set (foe absent, not ready) | "Connexion de <name> perdue… <s> s" counting down to 0; clock keeps running | gone on the next push once back |
| Own connection lost | live active board; window `offline`, or the board's `turbo-cable-stream-source` loses `connected` after having had it | "Connexion perdue… <s> s" counting from 60 down to 0 (replaces the friend line); a drag cancels | on return the line goes and the page is refreshed (Turbo visit, replace) so missed pushes are not lost; the laid-out cards survive |
| Win by absence | finished, ending absence, viewer won | heading carries "VICTOIRE PAR ABANDON" (en "VICTORY BY FORFEIT") above the outcome, no "aux points", scores as they stood | draw by absence: plain draw, no line |
| Loss by absence | ending absence, viewer lost (two empty turns or 60 s) | "Défaite : temps écoulé" (en "Defeat: time ran out"), same layout | none |
| Push after absence | duel ended by `ForfeitByAbsence` or by a second empty turn | the job-rendered board has a higher `data-move-number` than the open one, so it is not dropped as stale | none |

</intent-contract>

## Code Map

- `app/domains/game/app/models/game/lanes_duel_view.rb` -- add one boolean (e.g. `empty_turn_warning`): active and `board.empty_turns.fetch(role).last == board.revealed_turns`. Nothing else of the view changes; `deadline` (nil for practice) and `away_until` (live only, nil when the foe is ready) already exist. Domain view test beside `lanes_duel_view_test.rb`.
- `app/models/lanes_board.rb` -- clock seconds (`(deadline - now).ceil` floored at 0; nil unless live, active, with a deadline; `@duel.deferred?` / mode), cap `Game::DuelClock::TURN`, away seconds, whether the connection line applies (live and active), the warning.
- `app/models/lanes_result.rb` + `app/views/duels/lanes/_result.html.erb` -- absence line when `ending == :absence` and outcome win/loss: a kicker span first inside the `h2` (so it is read first with focus), included in neither "aux points" place. Locale `duels.lanes.result.*` in `config/locales/{en,fr}.yml` (do not reuse `duels.shooting.*`, which will be deleted).
- `app/views/duels/lanes/_board.html.erb` -- header: a `_clock.html.erb` partial beside the turn label (decorative ring: inline SVG with two circles as in `app/views/duels/_clock.html.erb`).
- `app/views/duels/lanes/_score.html.erb` -- the band already holds the `notice` status line (errors, send failed). Add the warning line and the connection line(s) there; CSS so only one reads at a time (error > connection > warning).
- `app/views/duels/play.html.erb` -- the lanes `section` is the place for a controller that must outlive board replacements (own connection state); the stream source element is its child there, the connection line targets live inside `#duel-board` (Stimulus `targetConnected` repaints a replaced line).
- New `app/frontend/controllers/duel_lanes_clock_controller.ts` (ticks on `performance.now()`, text, `data-alert`, ring fill through a custom property, dispatches `expired` once, asynchronously even when already 0) and `duel_lanes_link_controller.ts` (own and friend countdowns, dispatches a `lost` event to window). Controllers are registered however the others are (check `entrypoints`/lazy controllers). Logic worth testing goes in `app/frontend/lib/`.
- `app/frontend/controllers/duel_lanes_controller.ts` -- 390 lines, limit 400: move something out to `lib/` before adding `timeUp()` (cancel drag, deselect, `reveal()` if open, not sending and the layout holds a card) and the lost-connection drag cancel; actions `duel-lanes-clock:expired->duel-lanes#timeUp` on `#duel-board`. `paint` hides the warning once a card is laid out.
- `app/frontend/lib/duel_lanes_stage_runner.ts` `keep()` -- hide the clock with the turn label while staging.
- `app/frontend/lib/duel_lanes_form.ts` `awaitAnswer` -- `failed` also when the response is not a success.
- Styles: `app/frontend/styles/lanes-board.css` / `lanes-board-side.css` (header, score band), result in `lanes-board-result.css`. Tokens only.
- `app/domains/game/app/operations/game/forfeit_by_absence.rb` / `duel_turn_steps.rb` -- read only: both absence paths already pass `move_number: next_move(duel)`; prove it with a test.
- Tests: `test/controllers/lanes_duel_pages_test.rb` (clock present/absent per mode, warning, away line with name and seconds, both absence headings, job-rendered board's move number after a forfeit and after a second empty turn; end duels through the real operations with `travel`), fixtures via `HTML_FIXTURES=write bin/rails test <file>` if a new state is needed, vitest happy-dom for both controllers, expiry submit and the send failure, `test/system/lanes_duel_test.rb` (helpers `rigged_lanes_duel`, `push_streams`, `seat`): see Tasks.

## Tasks & Acceptance

**Execution:**
- [ ] files of the Code Map -- view flag, web objects, partials, controllers, script, styles, locales
- [ ] tests of the Code Map -- every matrix row
- [ ] `test/system/lanes_duel_test.rb` -- (1) with the deadline a few seconds away, one card laid out is submitted when the clock reaches 0 and shows revealed (`perform_enqueued_jobs`/`DuelDeadlineJob` plus time travel for the server side); a player who places nothing reads the warning, and twice reads "Defeat: time ran out"; (2) the friend leaves their page, the player reads the connection line, and after 60 s (time travel, then the sweep) reads "VICTORY BY FORFEIT". Retrying matchers only.

**Acceptance Criteria:**
- Given a live duel, when the clock reaches 0 with one card laid out, then that card is revealed.
- Given a disconnected player back within 60 s, then no empty turn is counted and the clock shows at least 45 s (server behaviour, already built; the board follows the push).

## Implementation Notes

## Plan Change Log

## Review Triage Log

## Verification

Environment for every test command: `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_lanes PARALLEL_WORKERS=3 CHROME_BIN=/usr/bin/chromium`. Postgres is running (no `docker compose up`); never create a database; never two test runs at once; never the whole system suite or `bin/ci`. Stage and commit nothing: the parent session commits.

**Commands:**
- `bin/rails test` and `npm run test:js` -- green
- `bin/rails test test/system/lanes_duel_test.rb` -- green
- `bundle exec rubocop`, `bundle exec packwerk check`, `bin/rails zeitwerk:check`, every `script/check_*` (all pass on this branch; never add to a `package_todo.yml` or grow an allowance file), `npm run format:check`, `npm run lint:css`, `npm run lint:js`, the typecheck script of `package.json` -- clean
- `bundle exec i18n-tasks health` -- no new finding
