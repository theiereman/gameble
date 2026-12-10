---
title: 'A player lays out a turn by drag, two taps or the keyboard, and confirms with RÉVÉLER'
type: 'feature'
ticket: '4'
created: '2026-12-10'
status: 'built'
baseline_revision: 'c1ca641e5'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
followup_review_recommended: true
context: ['{project-root}/AGENTS.md', '{project-root}/docs/design-system.md']
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** The lanes board is at rest: a player cannot lay out or confirm a turn, and a late push can overwrite a newer board.

**Approach:** Add Placing to the board (drag, two taps, keyboard, take back, previews, RÉVÉLER posting to the existing `duel_placements` route), as a Stimulus screen with its state in `lib/duel_lanes.ts`.

## Boundaries & Constraints

**Always:** AGENTS.md rules. Server renders all markup (controller clones server `<template>`s, no `style` attribute, no `createElement`/`innerHTML`); every string in en.yml and fr.yml, handed to the script by data attributes or templates. Refusals and previews use only figures the view carries (caps, budget, cost, ATQ, DEF left). No on-board text beyond what is listed here: the two error sentences, "PLEINE", "RÉVÉLER", "Envoi…", "PRÊT", the send-failure sentence. Targets 44×44px, 8px apart; no text under 10px; no text dimmed by opacity; colour never the only signal; focus never on `body`; reduced motion: nothing moves, pulses or marches. Nothing of the other seat's turn is read or shown.

**Never:** No reveal/strike/wear animation, journal, opponent's hand, card details sheet, clock, phone layout, screen-reader turn sentence (later tickets). No change to `PlaceCards`, the engine or the shooting duel. No new dependency (no Sortable for this).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Two taps / click | select hand card, then click anywhere in a lane | card lands in that lane after its cards, dashed accent outline, hand place becomes a dashed frame, budget "BUDGET spent / n", lane figure, lane group name and score stretch follow; focus to next hand card, else RÉVÉLER | none |
| Drag | pointer drags a hand card over a lane | dashed line + reticle, open lanes outlined, aimed lane previews figure and stretch; release places | release elsewhere, Esc, pointercancel, window `offline`, new turn or end pushed: cancelled, nothing placed |
| Keyboard | Enter/Space on hand card; Left/Right; Enter | focus to first lane with room in the "Colonnes" toolbar, preview follows focus; Enter places | Esc deselects, focus back on the card |
| Take back | click or Enter on a card placed this turn | returns to its hand place, figures follow, focus on it | impossible once RÉVÉLER pressed |
| Fourth card | 3 laid out, place another | not placed, band: "Trois cartes par tour : reprenez une carte posée." until next action | no request |
| Over budget | cost > budget − spent | badge hollow, name ends "hors budget" (still selectable); placing refused with "Budget dépassé : il reste <n> points ce tour." | no request |
| Full lane | 3 of own cards (revealed + laid) | not open, button `aria-disabled`, name ends "pleine", "PLEINE" while a card is held; drop returns the card | no request |
| Confirm | RÉVÉLER with ≥1 card, pressed twice | one POST with cards in the order laid; "Envoi…", cards lose the mark, then PRÊT board; focus to the hand | send failure (no response): back to placing, "Envoi impossible, réessayez." |
| Nothing laid | room exists | RÉVÉLER `aria-disabled`, description "Posez au moins une carte", press does nothing | |
| No room | lanes full or no hand card fits (empty hand included) | RÉVÉLER enabled, description "Aucune carte ne peut être posée ce tour", posts no card | |
| Stale push | pushed `data-move-number` <= shown | stream render dropped | |
| Newer push, same turn | opponent readies while cards are laid | new board (PRÊT chip) with the same cards still laid, selection cleared or kept, focus kept; an ongoing drag finishes first | |
| Reload after commit / ready board | committed cards | figures count the own committed cards; hand inert (`aria-disabled`) | |

</intent-contract>

## Code Map

- `app/models/lanes_board.rb` -- the view holder. `lanes` (`Lane(number, mine, theirs, mine_dealt, theirs_dealt, figure)`, each Face has `index, attack, defence` (DEF left, play units), `cost, card`), `own_cards`, `committed`, `budget`, `move_number`, `turn`. Needs to expose what the markup needs (e.g. `most_cards_a_turn`, `lane_places`, duel `token`). Never render `view.board`/`theirs.hand`. Rendered also by `DuelStreamJob` and `DuelPlacementsController`: partials must not use request helpers or `current_player`.
- `app/views/duels/lanes/{_board,_lane,_face,_player,_score}.html.erb` -- add here. Facts to carry: board root `data-move-number`, turn, duel token; each lane totals (own revealed ATQ/DEF, opponent ATQ/DEF); each own card ATQ/DEF/cost/index; strings. Hand cards become `<button type="button">` in a `role="toolbar"` "Votre main" with one roving tab stop, `aria-pressed`, `aria-label` "<title>, ATQ n, DEF n, coût n"; per hand card a `<template>` holding the lane-card button (face without cost, name "..., posée ce tour, Entrée pour la reprendre"). Keep the list semantics inside the toolbar as needed. Lane cards laid/committed are one tab stop a lane, arrows inside. A "Colonnes" `role="toolbar"` of 3 buttons, laid over the table's three columns (pointer events only while a card is held; hidden when none), roving tab stop; cards laid this turn stay above it so they can be taken back. Names: "Poser <title> colonne gauche : vous +n, <name> +n ce tour, avant les cartes de <name>", full: "Colonne gauche, pleine". Hidden `<form action=duel_placements_path method=post>` with `turn`, filled by cloning a template of hidden inputs `cards[][card]`, `cards[][lane]` (no input at all for an empty turn). A pushed board renders without CSRF token; Turbo sends the meta token. Error line: an empty `role="status"` element in the score band.
- `app/frontend/lib/duel_lanes.ts` -- pure state: layout (placements in order), refusals (3 a turn first, then full lane, then budget; caps from data), no-room, lane figure `max(0, myATQ − theirDEF) − max(0, theirATQ − myDEF)` (this is `DuelRules::V3.strike`), lane dealt both ways (for the group name), projected lead = score gap + sum of figures with the laid/held cards; stretch = segments differing between the current lead and projected one (clamp ±30), shown only while at least one card is laid or held. Keep the existing `laneCardPlaces`. Draft kept at module level by duel token + turn so a replaced board restores it (and clears once committed or the turn moves). Split into two lib files if size demands (400 lines max).
- `app/frontend/controllers/duel_lanes_controller.ts` -- the one root (screen group `duel` loads `duel_*` lazily). `turbo:before-stream-render@document`: read the incoming `template.content` `#duel-board[data-move-number]`; `preventDefault` when <= current (see `duel_controller.ts#beforeStream`, `lib/duel.ts#incomingMoveNumber` for the pattern; do not import them). While dragging and incoming turn is the same, delay `detail.render` until the drag ends; if the turn differs or is gone, cancel the drag and render. `disconnect` removes window listeners. Keep focus across a replace (remember a key of the focused element, restore on connect). Enter/Space vs pointer: `event.detail === 0`. Suppress the click that follows a drag. `turbo:submit-end` without a response = send failure. A reticle/line element of its own (server-rendered, `aria-hidden`, positioned with custom properties; see `duel_reticle_controller.ts` for the maths).
- `app/frontend/styles/lanes-board.css`, `lanes-board-cards.css`, new `lanes-board-placing.css` imported in `entrypoints/application.css`; tokens in `tokens.css` if needed. Looks (DESIGN, Placing): selected card raised 12px, 2px `--color-accent` outline 4px out, halo 12px out stepping once a second; open lane 2px accent inset; aimed lane `--color-panel` ground + 3px `--color-text-max` inset; laid card 3px dashed accent outline 5px out; over-budget badge hollow (`--color-panel-sunken`, 2px `--color-alert` inset, alert figure) and veiled art, text at full contrast; stretch told apart by a pattern, pulsing at most once a second; reticle 40px with 4px dot, 3px dashed line (28px, `--color-text-max` on a lane). RÉVÉLER disabled look until allowed (`.button[aria-disabled]` already). `touch-action: none` on hand cards. Thud on landing optional; nothing with reduced motion. 300 lines max per ERB, 500 per CSS.
- `config/locales/{en,fr}.yml` `duels.lanes.*` -- copy: "Three cards a turn: take a placed card back.", "Over budget: %{n} points left this turn." (French plural needs zero/one/other; render the three variants as data attributes), "Sending…"/"Envoi…", "Could not send, try again."/"Envoi impossible, réessayez.", "Lanes"/"Colonnes", "full"/"pleine", "FULL"/"PLEINE", "over budget"/"hors budget", "Place at least one card"/"Posez au moins une carte", "No card can be placed this turn"/"Aucune carte ne peut être posée ce tour", "Cards placed, waiting for %{name}"/"Cartes posées, en attente de %{name}".
- Tests: `test/controllers/lanes_duel_pages_test.rb` writes fixture `test/frontend_fixtures/lanes_board.html` (`HTML_FIXTURES=write`); add the markup assertions, and any second fixture needed (e.g. ready board). `app/frontend/lib/duel_lanes.test.ts`: previews checked against every turn of `test/fixtures/files/lanes_duel_cases.json` (board before each reveal, DEF in play units = 2 × cataloged minus wear; read `app/domains/game/test/duel_rules_v3_test.rb` for the format) -- the figure the script computes with a side's placements must equal that side's dealt minus taken when the other side places nothing there. `controllers/duel_lanes_controller.test.ts` (happy-dom, `test/mount.ts`): taps, keyboard, refusals, take back, RÉVÉLER once (fake form submit), stale/newer stream, draft restore. `test/system/lanes_duel_test.rb`: two sessions (helpers `rigged_lanes_duel`; set `cost:` in the snapshot too in `support/lanes_duels.rb` if needed): one places by drag (real pointer drag), takes a card back; the other by keyboard; a fourth card and an over-budget card refused with their sentences (hand of 4; pick costs against budget 20); both read PRÊT then the same revealed turn (needs the Cable broadcast: see how `test/system/live_duel_test.rb` makes jobs run). Keep it to what needs a browser.

## Tasks & Acceptance

**Execution:**
- [x] files of the Code Map -- markup, locales, lib, controller, styles
- [x] tests of the Code Map -- every matrix row

**Acceptance Criteria:**
- Given two seats on one live duel, when one places by drag and the other by keyboard and both press RÉVÉLER, then each reads PRÊT and then the same revealed turn.
- Given a laid-out turn, when RÉVÉLER is pressed twice, then the server receives one placement.

## Implementation Notes

- The script is split into `lib/duel_lanes.ts` (rules and draft), `lib/duel_lanes_board.ts` (painting the server markup) and `lib/duel_lanes_drag.ts` (pointer drag and reticle).
- The "Colonnes" buttons lie under the table, which stops taking pointer events while a card is held, rather than over it: no stacking context can then hide a laid card from its click.
- The server's lane figures count revealed cards only; the script adds the committed ones on connect.
- A refused placement (fourth card, over budget, full lane) is not previewed in the aimed lane.
- The score stretch also shows on a ready board, whose committed cards count as laid.

## Plan Change Log

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: 7 findings — high 0, medium 3, low 4, false 0, maybe-false 0
- findings:
  - `[medium]` `[patch]` "Envoi…" stuck when a push detaches the form during the POST — `turbo:submit-end` heard on the document, matched on the form element.
  - `[medium]` `[patch]` No visible focus on a full lane's button — its ring drawn above the table.
  - `[low]` `[patch]` Empty error line pushed the score row off centre — `align-content: center`.
  - `[low]` `[patch]` A second pointer could move or drop a drag — other `pointerId`s ignored.
  - `[medium]` `[patch]` The click after a cancelled drag selected the card — swallowed.
  - `[low]` `[patch]` Escape left the refusal sentence — cleared.
  - `[low]` `[patch]` Design comments added in script and tests — removed.

Found while reading the diff and patched with the same pass: the reticle was a circle where the design has four corner ticks and a text-max line.

## Design Notes

The ticket text says "a third card"; the rules locked on 2026-12-09 allow 3 a turn, so the refusal is at the fourth (`most_cards_a_turn`). Dropping stale pushes closes the finding the previous story deferred.

## Verification

**Commands:**
- `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_lanes PARALLEL_WORKERS=4 CHROME_BIN=/usr/bin/chromium bin/rails test <touched and related test files>` -- green (Postgres already runs; never `docker compose up`, never the whole system suite, never `bin/ci`); run `test/system/lanes_duel_test.rb` by name
- `npm run test:js`; `npm run format:check`; `npm run lint:css`; `npm run lint:js`; `npm run typecheck` if the script exists
- `bundle exec rubocop <touched>`; `bundle exec packwerk check`; `bin/rails zeitwerk:check`; `bundle exec i18n-tasks missing`; each `script/check_*` -- clean (`check_package_todo` already fails on this branch; never add to a `package_todo.yml`, never grow an allowance file)

## Auto Run Result

- Placing on the lanes board: drag, two taps or keyboard, take back, refusals before any request, previews, RÉVÉLER to PRÊT, stale pushes dropped and laid cards kept across a push. Closes the finding the previous story deferred.
- Files: `duel_lanes_controller.ts`, `lib/duel_lanes{,_board,_drag}.ts`, `lanes-board-placing.css`, the `views/duels/lanes/` partials (`_targets`, `_form` new), `lanes_board.rb`, locales, tests and two new fixtures.
- Review: quick; 7 patched (3 medium, 4 low), none deferred or rejected.
- Follow-up review recommended: the full-lane focus ring, the reticle and the score row were not checked by eye, and no test covers the focus ring.
- Verification: touched domain, controller, integration, job and system tests (56 runs, 0 failures), `npm run test:js` (1775), format, CSS and TS lint, typecheck, i18n-tasks, rubocop, packwerk, zeitwerk and `script/check_*` clean except `check_package_todo`, which already failed on the branch.
- Residual risks: Chromium only (no Firefox, no touch device); the send failure is only simulated; the column buttons only roughly line up with the stacked lanes under 720px.
