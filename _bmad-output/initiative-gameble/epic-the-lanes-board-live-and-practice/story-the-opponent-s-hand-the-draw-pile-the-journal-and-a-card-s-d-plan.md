---
title: 'The opponent''s hand, the draw pile, the journal and a card''s details'
type: 'feature'
ticket: '6'
created: '2026-12-10'
status: 'built'
baseline_revision: '63c7e6582'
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

**Problem:** The lanes board shows neither the opponent's hand, nor what is left in the player's draw pile, nor what happened in past turns, nor a card's details.

**Approach:** Add the Opponent's hand and Duel journal in a column beside the desktop board, the Draw pile's cards under the hand, and a Duel card details sheet, all server-rendered from the seat's view.

## Boundaries & Constraints

**Always:** `DuelView` is the only source; the opponent's draw pile and both draw orders are never shown; the own pile is sorted by title on the server; the opponent's hand is unchanged from the opening of a turn to its reveal (including while the reveal is staged: refill and the new journal line and points appear only once the staging ends or reaches its draw step); nothing is told by a tooltip alone (no `title` attributes); the accessibility floor (keyboard, names, focus never on `body`, targets 44x44, text >= 10px); every string in en and fr (French: U+202F before : ; ? !); no on-board text beyond what is listed here.

**Never:** Phone layout compaction (a later ticket: below desktop width it is enough to stack: opponent's hand above the lanes, journal under the player's side, nothing overflowing horizontally); turn clock, presence, result screen; changes to `DuelClock`, `DuelDeadlines`, presence files (built in parallel elsewhere); a sheet that places or takes back a card.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Opp hand | open turn, other seat commits | "MAIN DE <NAME>"/"<NAME>'S HAND" same up to 4 entries (thumbnail, title, ATQ, DEF, COÛT) before and after until reveal | none |
| Pile | any draw order | "PIOCHE n" + thumbnails and titles in alphabetical order; empty: "Pioche vide"; opponent pile absent from view and page | none |
| Journal at turn 1 | no reveal | panel holds its heading only (VOUS / JOURNAL / name) | none |
| Journal | 2 revealed turns | 2 rows newest first in an `<ol>`; thumbnails decorative; "+n", "T2", "+n"; row sentence "Tour 2 : vous posez A, B et C, +7 ; Léa pose D, +3." ; empty side "ne posez rien"/"ne pose rien" | none |
| Details | tap or Enter on a lane card of either side (revealed or own committed) or an opponent hand entry | sheet: card (size m), game title, ATQ, DEF as it stands and as started when worn, cost, Steam review count and % positive; Escape/close returns focus to the card | missing review figures: omit those rows |
| Details while holding | a hand card selected, lane tapped | places the card, no sheet | none |
| Card leaves | sheet open, its card goes out / leaves the board by a pushed board | sheet closes, focus lands on a board control | a pushed board that still holds the card keeps the sheet open |

</intent-contract>

## Code Map

- `app/domains/game/app/models/game/lanes_duel_view.rb` -- `Side` gains `pile` (own side: faces of deck cards neither placed nor in hand, i.e. `board.cards[role].size` indices minus `board.placed(role)` minus hand, sorted by `[card.title, index]`, by index without locale; other side: `[]`; never `draw_order` order). The pile ids must be included in `faces`' `shown`. `Turn` gains `their_hand` (the other seat's hand faces as it stood when that turn opened: `rules.hand` on the board replayed up to the turn before; see `standing_before`, which already replays it). `Face` gains `reviews` (count, positive percent) from a new catalog query when a locale is given (for hand/lane faces). Keep the file within limits.
- `app/domains/catalog/app/queries/catalog/review_figures.rb` (new) -- `call(card_season_ids)` -> `{ id => CardDetail::Reviews-like }` from `catalog_card_seasons.review_count, rating` (see `card_detail.rb`). Public query, catalog tests beside the others.
- `app/domains/game/test/lanes_duel_view_test.rb` -- pile sorted by title whatever the draw order, own side only, narrow the "pile is a count" assertions to order and to the opponent; `their_hand`.
- `app/models/lanes_board.rb`, `lanes_replay.rb` -- expose opponent hand, pile, journal rows (points of a turn = sum of its lanes' `mine_dealt`/`theirs_dealt`; `view.turns` is newest first), detail entries keyed `mine:<index>` / `theirs:<index>`. Never render `view.board`.
- `app/views/duels/lanes/` -- new partials: opponent hand (each entry a `<button>` in a list named "Main de <name>", accessible name "<title>, ATQ n, DEF n, coût n"), draw pile (count `<p class="lanes-player__pile">` stays, list is a SIBLING because `lib/duel_lanes_stage_runner.ts` writes that p's textContent; thumbnails 28x42 `<img alt="" loading="lazy" decoding="async">` as `market_row_component.html.erb`, with titles as text beside), journal, details templates (`<template data-duel-lanes-target="details" data-key=...>`). Lane cards (`_lane.html.erb`, both sides, committed ones) become `<button type="button">` with accessible name (worn: "DEF n sur n"), one tab stop a side with arrow keys (`laneStops`/`rove` in `lib/duel_lanes_board.ts`), `data-focus-key="card:mine|theirs:<index>"` (`committed:` keys exist already; laid cards keep taking back). Rendered also by `DuelStreamJob` and `DuelPlacementsController`: no request helpers, no `current_player`. 300 lines max per ERB.
- Sheet: one `BottomSheetComponent` (`app/components/bottom_sheet_component.*`, `bottom_sheet_controller.ts`) in `app/views/duels/play.html.erb`, OUTSIDE `#duel-board` so a pushed board does not close it. The root `duel_lanes_controller.ts` fills its body by cloning the card's template and opens it through an outlet (add a public open(opener) method to the sheet controller; `lib/dialog.ts`); after a replaced board connects, or when a staging removes the card, close it if its key has no template, and restore focus by focus key when the opener is detached (`lib/duel_lanes_focus.ts`). The controller file is 390 lines near its 400 limit: put the new logic in a `lib/duel_lanes_details.ts` module.
- Staging: `app/views/duels/lanes/_replay.html.erb` also carries the opponent hand list as it stood; `lib/duel_lanes_stage_runner.ts` swaps it in (restoring through `undo`), hides the journal rows of pending turns and the pile list until the end/draw. Close/ignore the details sheet for cards that go out.
- Layout: at >= 1180px (check `docs/design-system.md` page widths) board column capped at 960px, right column 280px (hand panel then journal panel, compact padding 12px 16px, kicker headings), gap `--space` wide column token, pair centred. Hand rows >= 44px, 4px apart: thumbnail, title one line with ellipsis, ATQ/DEF (`--color-text-max`) and COÛT (`--color-gold`) labelled figures. Journal rows >= 36px, 8px apart, mirrored: up to 3 thumbnails 20x30 per side (first placed next to the points, empty places blank at the outer edge), points lime/danger-text, "T<n>" muted in a 28px middle column. Styles: new `app/frontend/styles/lanes-board-side.css` imported in `entrypoints/application.css`; tokens only; 500 lines max.
- Locales `config/locales/{en,fr}.yml` under `duels.lanes.*`: "MAIN DE %{name}"/"%{name}'S HAND", "ATQ"/"DEF"/"COÛT" ("COST") (reuse `cards.face.*`), "JOURNAL"/"LOG", "VOUS"/"YOU", "T%{n}" (read "Tour n"), "+n" read "plus n", row sentences, connectors for three titles ("a, b et c" / "a, b and c"), "%{count} avis Steam" (zero form for French), "%{percent} % positives".
- Tests: `test/controllers/lanes_duel_pages_test.rb` (helpers `rigged_lanes_duel`, `play_lanes_turn` in `app/domains/game/test/support/lanes_duels.rb`; markup assertions for every matrix row, no `style=`, no opponent pile; regenerate fixtures with `HTML_FIXTURES=write`), vitest happy-dom `duel_lanes_controller.test.ts` / `_stage.test.ts` (open by click and Enter, holding places instead, sheet closes when card leaves, staging keeps old opp hand and hides new journal row), `test/system/lanes_duel_test.rb`: add one test only: opponent's four cards same before and after the other seat commits until the reveal; pile titles alphabetical; one journal line per revealed turn; a worn card's details by tap and by Enter. The 10px text check there must still pass.

## Tasks & Acceptance

**Execution:**
- [x] files of the Code Map -- view, catalog query, web objects, partials, sheet, controller/lib, staging, styles, locales
- [x] tests of the Code Map -- every matrix row

**Acceptance Criteria:**
- Given an open turn, when the other seat commits, then this seat's opponent hand is unchanged until the reveal.
- Given any draw order, when a seat reads its pile, then the titles are in alphabetical order and no draw order is derivable.
- Given a worn card in a lane, when tapped or Enter is pressed on it, then the sheet shows its DEF as it stands and as it started.

## Implementation Notes

- The sheet logic is in `lib/duel_lanes_details.ts`, the form filling in `lib/duel_lanes_form.ts`; `PanelComponent` gained `padding: :compact`; the lanes page is `page--wide`.
- No sheet opens while a reveal is staged, so a worn DEF is not shown before its animation.
- Words added beyond the listed ones: the sheet title "Card", "DEF at the start", a screen-reader name for the draw pile.
- The pile sorts titles transliterated and downcased.

## Plan Change Log

## Review Triage Log

## Design Notes

The owner's decision of 2026-12-09 and the UX documents list the own pile by title although the spec says count only.

## Verification

Environment for every test command: `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_lanes PARALLEL_WORKERS=3 CHROME_BIN=/usr/bin/chromium` (Postgres is already running; never run the whole system suite or `bin/ci`; stage nothing and commit nothing: the parent session commits).

**Commands:**
- `bin/rails test` and `npm run test:js` -- all green
- `bin/rails test test/system/lanes_duel_test.rb` -- green
- `bundle exec rubocop`, `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `script/check_*` (check_package_todo already fails on this branch, expected; never add to package_todo or grow an allowance), `npm run format:check`, `npm run lint:css`, `npm run lint:js`, the TypeScript typecheck in `package.json` -- clean
- `bundle exec i18n-tasks health` -- clean

## Auto Run Result

- Built: opponent's hand, draw pile by title, journal and card details sheet on the lanes board.
- Review: none, no lenses launched.
- Verification: `bin/rails test` 7452 runs 0 failures, `npm run test:js` 1795 passed, `test/system/lanes_duel_test.rb` 5 passed; rubocop, packwerk, zeitwerk, script checks, typecheck, lint and format clean (`check_package_todo` fails as before).
- Not checked: Firefox, a real phone, the French screen by eye.
