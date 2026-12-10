---
title: 'The board fits a phone without scrolling'
type: 'feature'
ticket: '11'
created: '2026-12-10'
status: built
baseline_revision: 'ab1d6e19c'
route: 'oneshot'
route_source: 'pinned'
review: 'none'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/AGENTS.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** The lanes board is a desktop layout: on a phone its lanes stack in one column and a turn needs scrolling.

**Approach:** Below 720px the board takes its phone arrangement (opponent pinned on top, the player's side at the bottom, three lanes taking the height left with cascading cards and one tap target a side, journal and draw pile in the card sheet, the top bar gone while a turn is played); from 720 to 1179px the opponent's hand is a row above the table. From 360x640 the document does not scroll; below it scrolls.

</intent-contract>

## Implementation Notes

- Oneshot (pinned): the caller asked for the work to be done in this session, without an implementing subagent.
- The phone and tablet rules live in `app/frontend/styles/lanes-board-fit.css`; no script lays the board out. The lanes take the height left through flex and a three-row grid, and cards are sized from their side with container units.
- At 360x640 the board fits with about a pixel to spare: a side of a lane is 104px at least, which also makes the board scroll below that size.
- The draw pile reads as its count on the phone's bottom row and opens its thumbnails and titles in the card sheet: six titles do not fit beside the budget and RÉVÉLER.
- The journal opens in the card sheet. The sheet's title follows what it shows.
- A tap on a side takes back the last card laid there, else opens that side's cards; lane card buttons keep the keyboard and screen reader and ignore the pointer on a phone.
- Per the UX, a live or practice duel has no back button on a phone while a turn is played; the top bar returns with the result.
- Per the UX, an error, a warning or a lost connection takes the score's band for as long as it shows.
- Found and fixed: the shooting duel's phone rule (`duel-phone.css`) also matched the lanes board, hiding the top bar on its result.

## Auto Run Result

Status: built. Phone and tablet arrangements of the lanes board.

Files: `lanes-board-fit.css` (new), the lanes templates (JOURNAL button, side tap targets, ready chip, sheet templates), `duel_lanes_controller.ts`, `duel_lanes_details.ts`, `duel_lanes_board.ts`, `duel-phone.css`, the lanes HTML fixtures, `lanes_phone_duel_test.rb` (new).

Review: none, no lenses launched.

Verification: `bin/rails test` 7529 runs, 0 failures; `npm run test:js` 1821 passed; lanes, live and practice duel system tests 32 runs, 0 failures; rubocop, packwerk, zeitwerk, format, stylelint, eslint, typecheck and `script/check_*` clean except `check_package_todo`, which counts against `origin/develop` and no package todo changed here.

Residual risks: not tried on a real phone; an announcement or release-note reminder above the board makes a 640px screen scroll.

## Plan Change Log

## Review Triage Log

## Verification

**Commands:**
- lanes system tests, `bin/rails test`, `npm run test:js` on `gameble_test_lanes` -- green
- rubocop, packwerk, `zeitwerk:check`, every `script/check_*`, npm format and lint -- clean
