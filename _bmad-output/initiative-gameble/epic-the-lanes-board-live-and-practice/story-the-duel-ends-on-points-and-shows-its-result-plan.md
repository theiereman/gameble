---
title: 'The duel ends on points and shows its result'
type: 'feature'
ticket: '7'
created: '2026-12-10'
status: 'built'
baseline_revision: 'adfc1c470'
route: 'full'
route_source: 'auto'
review: 'none'
review_source: 'pinned'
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

**Problem:** A lanes duel that reaches turn 4 sends both players back to the Duels screen: no result, and the history omits lanes duels.

**Approach:** The lanes board becomes the Duel result once its last turn has been played out (or at once when already watched), and `Game::RecentDuels` lists lanes duels. UX: `_bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md` (Duel result, State Patterns "Rematch unavailable", Copy deck "Duel result and record", Accessibility "Result") and `DESIGN.md` ("Duel result").

## Boundaries & Constraints

**Always:** the duel is read through its seat view and public queries; every string in en and fr (French U+202F before : ; ? !, plural zero forms); nothing but what is listed; accessibility floor (summary read first, focus never on `body`, targets 44x44, text >= 10px); reduced motion: no flash, no burst; partials render from `DuelStreamJob` and `DuelPlacementsController` too (no request helpers, no `current_player`, explicit locale in paths); no `style` attribute; no markup built in script.

**Never:** turn clock, presence, absence headings ("VICTOIRE PAR ABANDON", "Défaite : temps écoulé" belong to a later ticket), achievements panel, "Plus gros écart" tag (leave an empty, named place by the scores: an extracted partial), practice-specific lines; changes to `DuelClock`, `DuelDeadlines`, presence or deadline operations (built in parallel elsewhere); changes to the shooting result.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Win / loss on points | finished, turn 4 | "Victoire contre <name>" / "Défaite contre <name>", "aux points : a – b" (own first), both large figures (own first), still score bar, head-to-head line, "Les tours" ordered list turn 1 first, each a journal row with the scores after it, sentence "Tour 1 : vous posez …, +n ; <name> pose …, +n ; score a à b.", feedback button | none |
| Draw | equal scores | "Égalité avec <name>", no capsule, no segment lit | none |
| Capsule | win | granted panel with link (existing `duels/_capsule`), or "Capsule de duel déjà gagnée aujourd'hui."; win by removed opponent: "Pas de capsule : adversaire retiré du jeu."; loser/draw: none | none |
| Trade duel | stakes on the duel | winner "POT GAGNÉ" with the loser's cards at card-s (gold-edged panel); loser "Mise perdue" with the cards given, titles in text; draw "Mises rendues" | none |
| Not by points | ending absence/removed | outcome and scores, no "aux points" line | none |
| Reached live | last turn unwatched (push, own placement, or a page load) | the turn is staged first, then the result appears, focus on its heading; a win flashes once and throws one pixel burst; reload shows it at once with neither | reduced motion: at once, no flash/burst |
| Rematch, live duel | friend online and free, player free | "REJOUER" (primary, accessible name "Rejouer contre <name>") POSTs a live challenge with no stake (`duel_challenges_path`) | refusal: existing flash |
| Rematch busy | friend online, player in another live duel | button `aria-disabled`, "Duel en cours" | none |
| Rematch offline / deferred duel | friend not reachable, or duel deferred | goes to Défier un ami (`duels_path(friend: token)`) on DIFFÉRÉ, with the duel's days per turn when deferred | opponent gone/bot/no friendship: no button |
| History | finished lanes duel | listed in DERNIERS DUELS, opens its result; finished shooting duel unchanged | lapsed/cancelled lanes duel still redirects |

</intent-contract>

## Code Map

- `app/controllers/duels_controller.rb` `show_lanes_duel` -- render the board for `active` and `finished` (others redirect as now). `app/views/duels/play.html.erb` already renders `duels/lanes/board`.
- `app/views/duels/lanes/_board.html.erb` + new `_result.html.erb` (and small partials) -- a finished board holds the result inside `#duel-board`. With replays pending the board is staged first and the result is hidden (server-set attribute on the root, removed by the controller/stage runner at the end of staging or at once if nothing is to play); without them the table, score band and player side are not rendered or are hidden, header h1 kept. `_score.html.erb` has the bar track: extract it so the result shows it still, without `duel-lanes` targets. `_journal.html.erb`/`_journal_card.html.erb` (made by the previous story) give the turn rows; the result list adds the scores after each turn.
- `app/models/lanes_board.rb` -- add `finished?`, outcome (`view.outcome`), ending (`view.ending`), capsule (`@duel.capsule` when win, as `duel_board.rb#capsule`), head-to-head (`Game::DuelRecord.against(viewer, [opponent])`, line by `DuelsHelper#head_to_head_line`), pot cards (`Game::StakeLines.call(duel)` gives `{side => lines}` keyed by "challenger"/"opponent"; cards via `Catalog::CardViews`), rematch state (`Game::ReachableFriends`, live-duel busy: see `queries/game/duel_in_progress.rb`; `Game::FriendsOf`). It is near no limit but extract a `LanesResult` object. Never render `view.board`.
- `app/controllers/duel_challenges_controller.rb`, `duels_controller.rb#show`, `duel_challenge_sheet.rb`, `app/views/duels/_challenge_friend.html.erb` -- how `?friend=` preselects the sheet; add days/DIFFÉRÉ preselection if it is missing, without changing the sheet otherwise.
- `app/frontend/controllers/duel_lanes_controller.ts` (near 400 lines: put new logic in `lib/`), `lib/duel_lanes_stage_runner.ts`, `lib/duel_lanes_stage_effects.ts` -- reveal the result when staging ends, focus its heading (`tabindex="-1"`), win flash and one pixel burst (lime and text-max; the pot's burst gold: reuse the booster burst `lib/booster_blast.ts` if it fits an arbitrary element, otherwise the same server-rendered squares), nothing when `motionReduced()`. An open card-details sheet closes.
- `app/domains/game/app/queries/game/recent_duels.rb` -- add `DuelRules::V3::VERSION`; domain test beside the existing one.
- `app/domains/game/app/models/game/duel_stream.rb` or `app/models/duel_stream.rb` -- check `DuelFinished` reaches lanes seats (it should already).
- Styles: new `app/frontend/styles/lanes-board-result.css` imported in `entrypoints/application.css`; DESIGN "Duel result" (outcome `--font-body-large`-like token text-max, scores count-large in side colours, pot panel 2px gold edge, rows >= 44px on `--color-panel`, wrap on phone); "REJOUER" is the only primary button. Use `PanelComponent`, `ButtonComponent` (rules in `docs/design-system.md`). 500 lines max.
- Locales `config/locales/{en,fr}.yml` `duels.lanes.result.*` ("Win against", "Loss against", "Draw with", "on points: %{mine} – %{theirs}", "The turns", "POT WON", "Stake lost", "Stakes returned", "No capsule: opponent removed from the game.", "REMATCH" / "REJOUER", "Rematch %{name}", "Duel in progress"/"Duel en cours"; spoken summary "Victoire contre %{name} aux points, %{mine} à %{theirs}"). Reuse `duels.board.capsule.*`, `duels.record.head_to_head`, `duels/_feedback_link`.
- Tests: `test/controllers/lanes_duel_pages_test.rb` ("a finished lanes duel sends each seat back" must change; draw, staked win/loss (`trade_challenge` helper), removed, finished version-2 duel's result unchanged, rematch states, job-rendered finished board), `test/support`/`app/domains/game/test/support/lanes_duels.rb` helpers (`play_lanes_turn`; to finish a duel by real rules use `Game::PlaceCards`), vitest happy-dom for the result after staging, `test/system/lanes_duel_test.rb`: add one test: a duel played to turn 4 in two sessions reads "Victoire contre"/"Défaite contre" with the same scores, the capsule panel on the winner's first win of the day, the head-to-head line updated, and REJOUER opens a new challenge to the same friend.

## Tasks & Acceptance

**Execution:**
- [x] files of the Code Map -- controller, web object, partials, script, query, styles, locales
- [x] tests of the Code Map -- every matrix row

**Acceptance Criteria:**
- Given a live duel at its fourth turn in two sessions, when both reveal, then each reads its outcome with the same two scores mirrored, after the turn has played out.
- Given the result, when REJOUER is pressed with the friend online and free, then a new live challenge to that friend is sent.

## Implementation Notes

- A finished board holds the result; with an unwatched turn the server hides it until the staging ends.
- `/duels?friend=&days=` preselects the deferred mode; a live rematch with an offline friend passes one day.
- A push for a duel ended by absence needs a higher `move_number`, or the open board discards it as stale.

## Plan Change Log

## Review Triage Log

## Verification

Environment for every test command: `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_lanes PARALLEL_WORKERS=3 CHROME_BIN=/usr/bin/chromium` (Postgres is running; never the whole system suite or `bin/ci`; stage and commit nothing: the parent session commits).

**Commands:**
- `bin/rails test` and `npm run test:js` -- all green
- `bin/rails test test/system/lanes_duel_test.rb` -- green
- `bundle exec rubocop`, `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `script/check_*` (check_package_todo already fails on this branch; never add to package_todo or grow an allowance), `npm run format:check`, `npm run lint:css`, `npm run lint:js`, the TypeScript typecheck from `package.json`, `bundle exec i18n-tasks health` (it already reports normalization and 7 French interpolation issues; add none) -- clean

## Auto Run Result

- Built: the lanes duel result (outcome, scores, pot, capsule, head-to-head, turns, feedback, rematch) and lanes duels in the history.
- Review: none, no lenses launched.
- Verification: `bin/rails test` 7467 runs 0 failures, `npm run test:js` 1798 passed, `test/system/lanes_duel_test.rb` 6 passed; rubocop, packwerk, zeitwerk, script checks, typecheck, lint and format clean (`check_package_todo` fails as before).
- Not checked: Firefox, a real phone.
