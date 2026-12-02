---
title: 'The trade picker draws its stash from a compact index'
type: 'feature'
ticket: ''
created: '2026-11-30'
status: 'done'
baseline_revision: 'b7e8d08c22a9e7eed44b51736702a5c06ab31d9a'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/docs/design-system.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Every trade board where the player edits a trade sends both players' whole collections as a hidden stash of full HTML items (~1 KB each), even when the player is not editing: ~3,000 items at 1,500 cards a side.

**Approach:** Each side's stash ships as a compact index instead of HTML items. The picker keeps its whole catalogue in the browser — search, chips, paging, keyboard, lines and drafts stay local and instant — and draws an item by cloning a server-rendered template only when it is first shown. Faces keep coming in batches, asked ahead of the scroll.

## Boundaries & Constraints

**Always:** No request on search, chips, paging or placing a card. Today's order, filter rules, chips, empty reasons, maxima and labels, byte for byte where the text is the same. Lines (placed, counter, prefill, stored draft) read the index, so a card off screen never drops a line. Faces of the next items are asked before the player reaches them; an item without its face keeps its size. The index holds no database id and stays compact (measure gzipped size at 1,500 cards a side). Decked-removal dialogs stay server-rendered. GET never writes; every string in `en.yml` and `fr.yml`; no markup built in script — clone templates, fill text and attributes only; files under their size limits.

**Never:** No change to trade rules, to which cards a side offers, or to the proposal submit. No server-side paging or filtering. No other screen. No planning ids in code.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Open | 1,500 cards a side | Index per side, items drawn only as shown | No error expected |
| Filter | Search or chip on one side | Redrawn at once, no request | No error expected |
| Scroll | Player nears the end of a side | Next items drawn at once, faces already asked | Failed faces keep their placeholder |
| Lines | Counter, prefill or stored draft off screen | Every line kept with title, maximum and price | Unknown or no-longer-held key dropped as today |
| Live refresh | Board morphed by a live update | Index replaced, filters and lines kept | No error expected |
| Not editing | `/trades/:token` read-only state | No index sent | No error expected |

</frozen-after-approval>

## Code Map

- `app/views/trades/_pick.html.erb` -- the item today: `data-*` (key, title, rarity, genre, goals, owned, reserved, max, copies, other-copies), face placeholder, owned count, reserved or deck tag, check, toggle with aria-label, price, available text, `decks/_holding` with a removal button. Becomes a `<template>` rendered once per side with blank values plus an index row per item.
- `app/helpers/trades_helper.rb` -- `BoardPick` :14, picks :245-256 (sort :249), `trade_pick_label` :202-210, `trade_pick_goals` :212, `trade_pick_reserved` :217, `trade_pick_available` :222, `trade_picker_extra_offers` :227 (chips from the full set, unchanged), `trade_board_initial_lines` :258, `trade_card_faces` :139, `trade_card_price`. Index rows carry the values plus the texts that need i18n (label, reserved, available, price text, deck names), as arrays.
- `app/views/trades/_picker.html.erb` :77-81 (stash loop → index + template), `_board.html.erb` :83-86 (render the picker index only in the editing state's markup that already needs it; a read-only board sends none), `_draft_board.html.erb` :31-38.
- Client -- `lib/trade_board_markup.ts` (`cardFrom` → from an index row), `trade_board_controller.ts` (`startFromMarkup` :269-277 reads the index; `priceFor` :105-108 clones a price template filled from the row instead of a stash `<li>`; live-refresh restart :114-121), `trade_board_picker_controller.ts` (`reflectPicks` :247-264 instantiates items from the template when first shown; morph swap :97-105; own IntersectionObserver :109-114,303-314 also asks the next items' faces ahead), `lib/trade_board_faces.ts` (batching, 36 keys), `lib/trade_board.ts` and `lib/trade_board_filter.ts` unchanged in behaviour.
- `trades_controller.rb#faces` :41-46 -- unchanged (JSON by keys, ≤36, rate-limited).
- Tests: `test/system/trades_test.rb` :94, :155, :202, :244, :339; `trade_board_test.rb` :26, :56, :94; `deck_blocked_copies_test.rb:34`; `card_trade_test.rb:23`; `trade_suggestion_boards_test.rb`; `trade_suggestions_journey_test.rb:64`; `trades_controller_test.rb` (stash assertions :456, :733, :754, :765, :1073, :1257, :1279); `trade_prices_test.rb` :107-170; `deck_blocked_copies_test.rb` controller :36, :60, :88; `trade_board*.test.ts`. Update assertions from stash `<li>`s to index rows; add the matrix rows.

## Tasks & Acceptance

**Execution:**
- [ ] `trades_helper.rb`, `views/trades/_picker`, `_pick`, `_board`, `_draft_board` -- index per side, item and price templates
- [ ] `lib/trade_board_markup.ts`, `trade_board_controller.ts`, `trade_board_picker_controller.ts`, `lib/trade_board_faces.ts` -- catalogue from the index, items instantiated when shown, faces ahead of scroll
- [ ] `config/locales/en.yml`, `fr.yml` -- only if a string moves, both files
- [ ] Tests listed in the Code Map, plus the matrix rows

**Acceptance Criteria:**
- Given 1,500 cards a side, when the board opens to edit, then no stash `<li>` is sent beyond those shown and filtering makes no request.
- Given a counter-proposal whose cards are far down the stash, when the board opens, then every line keeps its title, maximum and price.

## Review Triage Log

Pass 1 (quick): high 1, medium 1, low 2, false 0, maybe-false 0.

| Finding | Verdict | Route | Evidence |
|---|---|---|---|
| A board the player can counter no longer sends the index, so Counter became a page load instead of opening in place | high | intent_gap → patch | The matrix row "no index on the read-only board" collided with the author's rule that every click feels local. Author asked for the most consistent solution (2026-11-30): boards the player can counter send the index again (~12 KB gzipped a side at 1,500 cards); boards awaiting the friend send none. `_board.html.erb` back to `if editor`, the in-place test restored. |
| The read-only GET computes the whole editor without rendering it | medium | bad_plan → resolved | Moot once the counterable board renders the index again. |
| Matrix rows without a test: live refresh with an index, stored draft or prefill line off screen, failed faces keep their placeholder | low | defer → resolved | Covered by 1f32f894 (live refresh, stored draft and prefill off screen, failed faces keep their placeholder). |
| Acceptance 2's line card sits on the first picker page | low | defer → resolved | Covered by 1f32f894: the counter, draft and prefill tests place their line card far down a large collection. |

## Implementation Notes

Integrated as 5ff56ea1, review patch 8e72a488. Measured at 1,500 cards a side: new-trade HTML 376 KB (38 KB gzipped), each side's index 156 KB (12 KB gzipped), down from ~3 MB of stash HTML. `trade_suggestion_boards_test.rb:88` failed the same way on the commit before this lot; it passes since 64d98ecc.

## Verification

**Commands:**
- `bin/rails test` -- expected: green
- `bin/rails test test/system/trades_test.rb test/system/trade_board_test.rb test/system/deck_blocked_copies_test.rb test/system/card_trade_test.rb test/system/trade_suggestion_boards_test.rb test/system/trade_suggestions_journey_test.rb` -- expected: green
- `npm run test:js && npm run format:check && npm run lint:css` -- expected: green
- `bin/rails zeitwerk:check && bundle exec packwerk check && script/check_planning_references && script/check_file_sizes` -- expected: clean

**Manual checks:**
- Throwaway 1,500-cards-a-side system test: HTML size and gzipped index size before and after.

**Closed 2026-12-02:** the six trade system test files (22 runs), `trade_suggestion_boards_test.rb` (5 runs) and the trade board vitest files (93 tests) pass on `develop` at d9876fbf.
