---
title: 'The board shows three lanes, the two sides and the score bar'
type: 'feature'
ticket: '2'
created: '2026-12-10'
status: 'built'
baseline_revision: 'fcac7a54e'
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

**Problem:** A started lanes duel has a view (`Game::LanesDuelView`) but no screen: its page sends the player back to the duels screen.

**Approach:** Render the desktop lanes board at rest from server templates and that view: header, three lanes with both sides' cards and a lane figure, score bar, the player's hand, turn budget, RÉVÉLER and the draw pile count.

## Boundaries & Constraints

**Always:** AGENTS.md rules. Server renders all markup; no `style` attribute, no markup built in script; classes and custom properties (set by the controller) place cards; colours only from tokens; both locales; targets of 44 px, no text under 10 px; no database id in the page. No on-board text that does not help understanding (no hints, labels, banners or sentences beyond those listed here). Never render or serialize `view.board` (it holds both decks' values). Nothing of the opponent's hand, pile or unrevealed turn is in the page.

**Never:** No placing (drag, taps, keyboard), no `PlaceCards`, no stream or job change, no reveal animation, no opponent's hand panel, journal, card details, draw pile titles, result screen, turn clock or phone layout (later tickets; a narrow screen must merely not break). No change to the shooting board or the view-1/2 screens. No new domain rule.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Active lanes duel, turn 1 | either seat opens `duel_path` | board with opponent's name at the top, "Tour 1 / 4", BÊTA tag, 3 empty lanes with figure 0, scores 0 and 0, no segment lit, 4 hand cards with ATQ, DEF (play units) and cost, BUDGET 0 / 20, RÉVÉLER aria-disabled, PIOCHE with the count (or "Pioche vide") | none |
| Revealed turns | either seat | lane cards in placed order, own side at the foot, opponent's at the top; signed lane figures (U+2212 minus, "0" neutral); scores; segments lit from the centre toward the leader, full from a lead of 30 | none |
| Worn card | DEF left below its starting DEF | shows the left DEF with a down-arrow sign in the alert colour, accessible text "DEF 3 sur 8" | none |
| Card out | DEF 0 at a past turn | not in its lane | none |
| Finished lanes duel | either seat | redirected to duels screen as today (result screen is a later ticket) | none |
| Challenged lanes duel | | unchanged challenge screen | none |
| No seat | | refused as today | 403 |

</intent-contract>

## Code Map

- `app/controllers/duels_controller.rb` `show_lanes_duel` -- active lanes duel: build the board object; keep the redirect for finished/other and the challenge branch.
- `app/views/duels/play.html.erb` -- add a lanes-board branch (own partial dir `app/views/duels/lanes/`). It already hides tab bar and back button and sets `phone_back`. For lanes the board's header carries the h1 "Duel contre <name>" (do not also emit the generic hidden h1).
- `app/models/duel_board.rb`, `duel_challenge.rb` -- pattern for the web object. Add `app/models/lanes_board.rb` (view via `Game::DuelView.for(duel, seat, locale:)`, opponent via `Accounts::PlayersById`/`PlayerById`; `duel_plain_name` in `DuelsHelper`). Do not give templates access to `view.board`. A later ticket renders this same partial from a stream job, outside a request, so partials must not depend on `current_player`, request or controller helpers; give the board root `id="duel-board"`.
- `app/domains/game/app/models/game/lanes_duel_view.rb` -- members: `turn, budget, most_cards_a_turn, lane_places, mine/theirs` (`Side(role, hand, pile_count, score, cards_out)`; do not render `theirs.hand`), `lanes` (`Lane(number, mine, theirs, mine_dealt, theirs_dealt, figure)`), `committed`, `other_ready`. `Face(index, attack, defence, cost, card)`: `defence` is DEF left in play units (double the cataloged DEF, less wear); `card` is a `Catalog` CardView with cataloged attack/defence, so build the shown card with `card.with(attack:, defence: face.defence)`. For worn detection the Face needs its starting DEF: add a member (e.g. `full_defence`) in the view, from the engine card's `play_defence`. Add the number of turns of the duel (`DuelRules.for(version)::TURNS`) to the view too, so nothing outside `DuelRules` hardcodes 4. Update `app/domains/game/test/lanes_duel_view_test.rb` for the new members.
- `app/components/card_component.rb` + `.html.erb` -- `size: :grid, tilt: false, duel: true, cost:` already draws the duel face and the cost badge (`card__cost`); wrap lane and hand cards in `<span class="duel-face">` as `app/views/duels/_face.html.erb` does (see `styles/duel-card-face.css`). Add an option for a worn DEF (the starting figure): arrow + digit in `--color-alert`, visually hidden "DEF 3 sur 8" (`cards.face.*` locale keys). The arrow is a pixel icon: reuse an existing down arrow in `app/frontend/images/pixel/` if there is one, else add it through `script/pixel_art/export.mjs` (never by hand). Lane cards pass no cost. `card__duel-label` is 0.5rem there: raise it to at least 0.625rem on this board, and check no other card text on the board falls under 10px.
- Board layout (UX, desktop): column capped at 960px centred. Header row (>= 40px): "Duel contre <name>", BÊTA tag (`t("duels.beta")`, class `beta-tag`, without the banner line); at right "Tour n / 4". Table: panel box (2px `--color-line-soft` inset, 8px padding) with three lanes 16px apart, equal thirds; lane = `--color-panel-sunken`, three bands: opponent's cards, figure strip (56px), player's cards; a side's cards in one row 8px apart, each a third of the lane's width, first placed at the left. Lane is a `role="group"` named in words "Colonne gauche : vous +8, Léa +3 ce tour" (gauche, centre, droite; amounts are `mine_dealt`, `theirs_dealt`). Figure: large (`--font-count-large-phone` or the nearest token), lime when the player leads, `--color-danger-text` when the opponent does, muted at 0; no label, no ATQ/DEF sums.
- Score bar band (48px, panel-sunken, 1px `--color-line` top and foot, centred, max 720px): opponent name (ellipsis) + score in danger-text at left, bar, player's score in lime + "Vous" at right. Bar `aria-hidden`: 10px tall track `--color-panel-raised` with 1px `--color-line-deep` inset, 60 segments 8px tall, 2px apart, 30 each side of a 2px `--color-text` centre mark; one segment a point of lead, lime to the right, danger-text to the left.
- Player side: panel box; Draw pile at left under the hand ("PIOCHE <n>" count only, "Pioche vide" at 0); Duel hand centred (up to 4 cards, ~140x210, 16px apart; an empty place keeps a dashed `--color-dim` frame so there are always 4 places); at right "BUDGET <spent> / <budget>" in gold over RÉVÉLER (`ButtonComponent` primary, 144px, large height, `aria-disabled="true"`, focusable). Hand is a list named "Votre main". At rest spent is 0.
- Frontend: `app/frontend/controllers/duel_lanes_controller.ts` (root of the lanes board, identifier `duel-lanes`; the `duel` heavy-screen group in `entrypoints/application.ts` already loads `duel_*` controllers lazily) holding the state module `app/frontend/lib/duel_lanes.ts`. At rest it places each lane card with custom properties (rank in lane, count on its side) via `element.style.setProperty` -- check `lib/dom_writes.ts` and `script/check_screen_boundaries` / `check_markup_apis` for the sanctioned way. Keep it minimal; CSS must still read correctly before it connects. Do not import from the shooting `lib/duel*.ts`.
- Styles: new files `app/frontend/styles/lanes-board.css` and `lanes-board-cards.css`, imported in `entrypoints/application.css` beside the duel ones (those leave later; do not reuse their classes except `duel-face`/`beta-tag`). Add tokens in `tokens.css` for lane and bar colours (`--color-lanes-mine`, `--color-lanes-theirs`, `--color-lanes-track`, ... aliasing existing colours). Size limits `script/check_file_sizes`.
- Locales: `config/locales/en.yml`, `fr.yml`, new `duels.lanes.*` (Turn n / 4, "Duel against %{name}"/"Duel contre %{name}", "You"/"Vous", BUDGET, REVEAL/RÉVÉLER, DRAW PILE/PIOCHE, "Draw pile empty"/"Pioche vide", lane names, lane group name, "Your hand"/"Votre main").
- Tests: `test/controllers/lanes_duel_pages_test.rb` (replace the redirect expectation for an active duel; keep it for finished), `app/domains/game/test/support/lanes_duels.rb` (`duel_of(:lanes)`); turns are seeded by creating `Game::DuelPlacement` rows and setting `revealed_turns`, scores, `move_number` (see `lanes_duel_view_test.rb`). `test/support/html_fixtures.rb` `assert_html_fixture` writes `test/frontend_fixtures/`; `app/frontend/test/mount.ts` mounts it. System tests in `test/system/` (look at `practice_duel_test.rb` / `live_duel_test.rb` for sign-in).

## Tasks & Acceptance

**Execution:**
- [x] files of the Code Map -- web object, controller branch, partials, card worn option, controller + lib, stylesheets, tokens, locales
- [x] `test/controllers/lanes_duel_pages_test.rb` -- every matrix row for the page; a seeded duel with worn cards and cards out; no `style=` attribute in the response; no opponent hand card in the page; write fixture `lanes_board.html`
- [x] `app/frontend/lib/duel_lanes.test.ts` and a happy-dom test of the controller on the fixture
- [x] `test/system/lanes_duel_test.rb` -- on a 1440px-wide desktop, open a started lanes duel as each seat: opponent's name at the top, three lanes, both scores 0, four hand cards with costs; measure that no text on the board is under 10px; restore any window change

**Acceptance Criteria:**
- Given a started lanes duel, when a seat opens it on desktop, then it reads the board of the matrix's first row and the response has no `style` attribute.
- Given a duel with revealed turns, when either seat opens it, then each sees its own cards at the foot of the lanes and the other's at the top.

## Implementation Notes

- `Game::LanesSeatView` is the public door to the view for the web layer (`DuelView` is private to the domain).
- The view gained `turn_count`, `hand_size` and `Face#full_defence`.

## Plan Change Log

## Review Triage Log

## Verification

**Commands:**
- `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_lanes PARALLEL_WORKERS=4 CHROME_BIN=/usr/bin/chromium bin/rails test <touched and related test files>` -- green (Postgres already runs; never `docker compose up`, never the whole system suite, never `bin/ci`); the new system file run by name
- `npm run test:js`; `npm run format:check`; `npm run lint:css`; `npm run lint:js`
- `bundle exec rubocop <touched>`; `bundle exec packwerk check`; `bin/rails zeitwerk:check`; each `script/check_*` -- clean (`check_package_todo` may already fail on this branch; add nothing to it)

## Auto Run Result

- The page of an active lanes duel renders the board at rest; finished and challenged duels behave as before.
- Files: `lanes_board.rb`, `views/duels/lanes/`, `duel_lanes_controller.ts` + `lib/duel_lanes.ts`, `lanes-board*.css`, lane tokens, the card's worn DEF, `arrow-down.svg`, locales, tests and `lanes_board.html`.
- Review: none, no lenses launched.
- Verification: touched domain, controller and system tests (55 runs, 0 failures), a wider related run (608, 0 failures), `npm run test:js` (1742), format, CSS and TS lint, packwerk, zeitwerk and `script/check_*` clean except `check_package_todo`, which already failed on the branch.
- Residual risk: not seen with real covers; below 720px the lanes stack until the phone layout is built.
