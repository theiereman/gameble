---
title: 'The deck editor loads the collection page by page'
type: 'feature'
ticket: ''
created: '2026-11-30'
status: 'built'
baseline_revision: '924764c392b6fe2ad550afa2184f77da10186062'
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

**Problem:** The deck editor sends the player's whole collection in one response: at 1,500 cards, 1.35 MB of HTML and ~1 s of server and browser work locally, 2–7 s in production. Nobody reads thousands of cards at once.

**Approach:** The collection renders its first page and loads the next as the player nears the end, through the existing `next-page` controller and a `format.turbo_stream` answer. Sort, trump filter and search move to the server with today's semantics. Recommendations are computed by the server over the whole collection and refreshed after each add or remove.

## Boundaries & Constraints

**Always:** Reuse `next_page_controller.ts` / `lib/next_page.ts` and the `a[rel=next]` links pattern; the next link is a real anchor that also serves HTML. Order is deterministic across pages. Sort, trump and search survive into the next link. The heading count is the full filtered total. Deck slots never depend on the loaded page: each slot carries its card's title, game, moves and face. GET never writes; no database id in URLs, DOM or params; every string in `en.yml` and `fr.yml`; no markup built in script; files under their size limits.

**Never:** No change to which cards the collection holds or to any order. No new pagination controller. No other screen in this plan. No planning ids in code.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| First page | Collection longer than a page | One page plus a `rel=next` link | No error expected |
| Next page | Turbo-stream request for the next link | Cards appended once with their in-deck state, links replaced or removed | No error expected |
| Last page | Fewer cards left than a page | Cards appended, no next link | No error expected |
| Narrowed | Sort, trump or search changed | Collection restarts at page 1; keyboard stop on its first card; no recommendations | No error expected |
| Gap chosen | Player taps a coverage gap | Collection restarts sorted by that call; status announces the sort | No error expected |
| Out-of-page deck card | Deck card not on the loaded page | Slot shows its card; removing it announces its title; a refused removal puts its face back; same-game refusal still works | No error expected |
| Change saved | Card added or removed | Recommendations replaced by the server's, none when the deck is full | No error expected |
| Bad params | Page past the end, unknown sort or trump, overlong query | Last or first page, default sort, all trumps, query capped | No 500 |

</frozen-after-approval>

## Code Map

- `app/frontend/controllers/next_page_controller.ts`, `app/frontend/lib/next_page.ts` -- reuse as is: `data-controller="next-page"` + `focusout->next-page#focusLeft` on the container, a nav with `data-next-page-target="pages"` holding `a[rel=next]`.
- `library_controller.rb#cards`, `library/cards.turbo_stream.erb`, `library/_pages.html.erb`, `concerns/collection_grid_loading.rb:99` -- golden pattern; `brotherhood_sets_controller.rb:13` pages an in-memory Array with pagy `:offset`. `library/_filters.html.erb` + `collection_filters_controller.ts:59-94` -- GET form into a frame, `requestSubmit`, 250 ms search pause. `custom_set_editor_controller.ts:99-109` -- a stateful root controller merging appended items (`*TargetConnected`).
- `app/models/deck_editor.rb` -- builds every entry in Ruby (keep: counts and recommendations need them); add the narrowed, sorted Array. Base order `[-(popularity||-1), title.downcase, season_number]` (:21). Call sort (`"<stat>-<high|low>"`): value desc via `Game::DeckCoverage.percentile_in` (low = 100−p), nulls last, then popularity (null −1) desc, then base. `"title"` keeps the base order (pinned by `deck_collection_order.test.ts:29`). Trump: `trump_stat == trump` unless `"all"`; unranked excluded. Search: `unicode_normalize(:nfd).gsub(/\p{M}/, "").downcase`, every whitespace word a substring of the title, capped at `Catalog::CollectionGrid::MAX_QUERY`. Valid values: `deck_sort_options` / `deck_trump_options` (`deck_editor_helper.rb:84-95`).
- `app/frontend/lib/deck_recommendations.ts` -- port to a Ruby object beside `DeckEditor`: 12 cards, one per game, round-robin over the deck's gap calls (popularity-low only when no other gap), well-known first (popularity ≥ 60), only available cards not in the deck; only on the default sort, all trumps, no query, with a free slot.
- `app/controllers/decks_controller.rb#new/show` -- take `sort`, `trump`, `q`, `page`; `respond_to` html and turbo_stream (append entries, replace links, update count). `deck_cards_controller.rb#change` (:29-31) -- add rendered recommendations to the JSON beside `coverage`; `#index` and route `deck_card_faces` (`routes.rb:113-114`), `DeckPolicy#card_faces?`, `views/deck_cards/index.html.erb` -- delete.
- `app/views/decks/_collection.html.erb` -- GET form (search, trump radios, sort links) targeting a collection frame; list + links nav; heading total. `_entry.html.erb` -- always draws its face; drop `hidden`/`drawn_at_first?`. `_slots.html.erb`, `_filled_slot.html.erb` -- each filled slot `li` carries `deck_entry_data`. `deck_editor_helper.rb:90` -- current sort from the param.
- `app/frontend/lib/deck_editor.ts` -- drop `order`, `sort`/`trump`/`query`, `shown`/`showMore`, `collectionView` hiding and `recommendedRefs`; entries come from slots and loaded list items; `move`/`activateFirst` over loaded DOM order; `choose` same-game (:178), `slotsView` (:311), `noticeText` (:355), `reverted` (:262) work from slot data.
- `deck_collection_controller.ts` -- drop `reorder`, lazy faces (`drawMissingFaces`, `placeFaces`, `requestedFaces`), `more`, `showRecommended` cloning; entries connecting get pressed/tabindex/label; sort/trump/search submit the form; a gap submits `sort=<call>`. `deck_slots_controller.ts:160-166` `cardOf` -- also look in the recommendations and the slot itself. `deck_editor_controller.ts:225-228` -- place recommendations from the change answer; keep the `replaceState` to a new deck's URL (the frame must not advance the URL over it).
- Delete `lib/deck_collection_order.ts` + test; `DeckEditor::FIRST_PAGE`, `entries_for`, `on_first_page?`, `drawn_at_first?`; `decks.editor.more` if unused.
- Tests to rewrite: `test/controllers/decks_controller_test.rb` :35, :61, :112, :169; `test/system/deck_editor_test.rb` :34, :131, :153, :172; `app/frontend/lib/deck_editor.test.ts` sort/filter :271-324, paging :326-342, recommendations :344-400, arrow keys :246, same-game :96. Helpers in `test/support/decks.rb` (`ranked_cards`, `set_percentiles`).

## Tasks & Acceptance

**Execution:**
- [ ] `app/models/deck_editor.rb` + a recommendations object -- narrowing, ordering, recommendations in Ruby -- the server owns the order
- [ ] `app/controllers/decks_controller.rb`, `deck_cards_controller.rb`, `config/routes.rb`, `app/policies/deck_policy.rb` -- params, html + turbo_stream, recommendations in change answers, delete the faces endpoint
- [ ] `app/views/decks/*` (+ `new.turbo_stream.erb`, `show.turbo_stream.erb`), `deck_editor_helper.rb` -- form, frame, links, faces always drawn, slot data
- [ ] `app/frontend/lib/deck_editor.ts`, `deck_{editor,collection,slots}_controller.ts` -- state reduced to slots and loaded entries; dead code removed
- [ ] `config/locales/en.yml`, `fr.yml` -- links label and any new string, both files
- [ ] Tests: rewrite those in the Code Map; Ruby unit tests for sort, trump, search and recommendations (port the vitest cases); controller tests for the matrix rows; a system test scrolling to page 2 and one removing an out-of-page deck card

**Acceptance Criteria:**
- Given a player with 1,500 cards, when they open the deck editor, then the response holds one page of the collection and later pages load on scroll.
- Given a deck of twelve cards none on the first page, when the editor opens, then all twelve slots show their cards.

## Implementation Notes

- Measured at 1,500 cards after the change: HTML 1.35 MB → 201 KB; server ~330–350 ms locally, of which ~135 ms builds every entry in Ruby (counts and recommendations need them) and `Game::DuelProfiles` alone took ~98 ms. `DuelProfiles.call` now plucks its columns instead of instantiating records (64 → 31.5 µs a row, same profiles), so the 150 ms server target is approached but not met: the rest is view rendering and GC.
- Narrowing answers render `<turbo-stream>` elements inside the frame response to update the total and the recommendations above the frame.
- The four review patches were applied by the implementer; suites run here: full Ruby suite 6,875 runs green, deck system tests green, vitest 1,600 green, format, stylelint, zeitwerk, packwerk, planning refs and file sizes clean. A concurrent session's test run against the same test databases caused transient Vite-manifest and deadlock errors, gone on rerun.

## Plan Change Log

## Review Triage Log

Pass 1 (quick): high 0, medium 3, low 1, false 0, maybe-false 0.

| Finding | Verdict | Route | Evidence |
|---|---|---|---|
| "Load more" link inside the `deck-collection-results` frame replaces page 1 with page 2 | medium | patch | Frame has no `target`, link has no `data-turbo-stream`; Turbo's FrameController asks for a stream only when the link carries `data-turbo-stream` (turbo.es2017-esm.js:6519). Keyboard Enter on the link loses page 1. Fix: `data: { turbo_stream: true }` on the link so it appends like the scroll. |
| A new deck's next link still targets `/decks/new`; once its creation used the last slot, `new` builds no editor and the stream is empty, so the collection stops loading | medium | patch | `next_page_controller.ts:18` captures the href at connect; `DecksController#new` loads the editor only when `room_left?`; `new.turbo_stream.erb` renders nothing without `@editor`. Fix: the turbo-stream answer of `new` always loads the collection. |
| IME search: the last composed text is never searched | medium | patch | `search` returns on `isComposing` and nothing listens to `compositionend`; `library/_filters.html.erb:11` binds both. Fix: add `compositionend->deck-collection#search`. |
| Comments describing behaviour in `deck_recommendations.rb:1-2`, `deck_editor.rb` (`# By a call`), `routes.rb` (added line) break the comment rule | low | patch | AGENTS.md allows only one-line comments on external constraints. Fix: delete them. |

## Design Notes

Page the HTML, not the query: every holding is already loaded in Ruby for counts and recommendations, so slice the narrowed Array with pagy `:offset`, 24 per page. Narrowing reloads only the collection frame; the root state (slots, pending changes, name) survives because it no longer lives in the list.

## Verification

**Commands:**
- `bin/rails test` -- expected: green
- `bin/rails test test/system/deck_editor_test.rb test/system/deck_blocked_copies_test.rb` -- expected: green
- `npm run test:js && npm run format:check && npm run lint:css` -- expected: green
- `bin/rails zeitwerk:check && bundle exec packwerk check && script/check_planning_references && script/check_file_sizes` -- expected: clean

**Manual checks:**
- Re-run the 1,500-card measurement (throwaway system test with `ranked_cards(player, 1500)`): HTML under 200 KB, server under 150 ms locally.
