---
title: 'The deck editor narrows its collection locally, from a compact index'
type: 'feature'
ticket: ''
created: '2026-11-30'
status: 'built'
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

**Problem:** Since the collection became server-paged, each sort, trump filter or search in the deck editor waits for a server round-trip (~300 ms locally at 1,500 cards, more in production). The app must feel local: no click may lag. Before that, the page sent every card as HTML (1.35 MB at 1,500 cards).

**Approach:** The page sends its first page of cards as HTML plus the whole collection as a compact index. Sort, trump filter, search, paging and recommendations run in the browser over the index, with no request. Cards past the first page are drawn by cloning a server-rendered template; their faces come in batches, fetched ahead of the scroll.

## Boundaries & Constraints

**Always:** No request on sort, filter, search, "more" paging or recommendations. Today's orders and semantics (as in `lib/deck_collection_order.ts` and `lib/deck_recommendations.ts` at 924764c3). Faces of the next page are asked before the player reaches it; a card whose face has not arrived keeps the size of a drawn card (no layout jump). Slots keep carrying their own data. The index holds no database id and stays compact (≤ 60 KB gzipped at 1,500 cards; measure it). GET never writes; every string in `en.yml` and `fr.yml`; no markup built in script — clone the template, fill text and attributes only; files under their size limits.

**Decision (author, 2026-11-30):** recommendations are computed in the browser from the index, at once after each add or remove; `DeckRecommendations` and the change answer's recommendations HTML go.

**Never:** No change to deck rules, to which cards the collection holds or to the change requests. No server-side sort, filter or search left behind. No other screen. No planning ids in code.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Open | 1,500 cards | First page drawn with faces, index for all, HTML ≲ 250 KB | No error expected |
| Narrow | Sort, trump or search changed | List redrawn at once from the index, no request | No error expected |
| Scroll | Player nears the end of the shown cards | Next page drawn at once; its faces already asked | Faces that fail keep their placeholder and are asked again when shown again |
| Recommendations | Card added or removed | Recommendations recomputed at once, no request | No error expected |
| Out-of-page deck card | Deck card not drawn | Slot shows its card; same-game refusal and notices work | No error expected |
| Faces endpoint | Refs of cards not held, or too many | Only the player's own cards, capped | No 500 |

</frozen-after-approval>

## Code Map

- Baseline 924764c3 holds the pre-paging client to restore (`/usr/bin/git show 924764c3:<path>`): `app/frontend/lib/deck_collection_order.ts` + test, `lib/deck_recommendations.ts`, `lib/deck_editor.ts` (sort, trump, query, `shown`/`showMore`, `collectionView`) + test, `controllers/deck_collection_controller.ts` (`reorder`, lazy faces `drawMissingFaces`/`placeFaces`/`requestedFaces`, `showRecommended`), `controllers/deck_editor_controller.ts` (`entryFrom`, `percentilesFrom`), the faces endpoint (`DeckCardsController#index`, route `deck_card_faces`, `DeckPolicy#card_faces?`, `views/deck_cards/index.html.erb`, `DeckEditor#entries_for`).
- Change from that baseline: entries come from the index, not from one hidden `<li>` per card; an `<li>` is instantiated from a `<template>` (the `_entry` partial rendered blank) only when its card is first shown, then kept and reordered like before. The entry's aria-label: compose it in the browser from strings shipped with `deck_editor_strings` (title, season mark label, trump or availability detail), or ship it in the index if smaller to get right.
- Current code (3863df66) to unwind: `DeckEditor` `sort`/`trump`/`query`/`shown`/`narrowed?`/`recommendations` and `app/models/deck_recommendations.rb` (+ `test/models/deck_collection_test.rb` cases move back to vitest), `DecksController#load_editor` pagy + `respond_to` turbo_stream, `views/decks/_pages.html.erb`, `_next_page.turbo_stream.erb`, `new/show.turbo_stream.erb`, `_recommendations.html.erb` (or keep as the server-drawn empty block), the GET form/frame in `_collection.html.erb`, `DeckCardsController#change` `recommendations` key, `decks.editor.pages.*` strings. Keep: slots carrying `deck_entry_data`, `DuelProfiles` pluck, `deck_slots_controller.ts` `cardOf`/`keepFace`.
- Index: built by a `DeckEditorHelper` method from `DeckEditor#entries` (ref, game, title, season number, availability, trump, the five percentiles, moves text and sentence), as arrays rather than objects, in a Stimulus value or a `<script type="application/json">` target.
- Faces ahead of scroll: ask the next page's faces when the current page's last row nears the viewport (reuse `NEAR_END_MARGIN` from `lib/next_page.ts` with an IntersectionObserver), batch size `FIRST_PAGE * 2` as the endpoint caps.
- Tests: restore the vitest suites from 924764c3 (`deck_collection_order.test.ts`, sort/filter/paging/recommendations in `deck_editor.test.ts`); controller tests: index present, compact, no id, first page with faces, faces endpoint own cards only and capped; system tests in `test/system/deck_editor_test.rb`: search, trump and gap sort redraw with no request (assert on DOM only), scroll draws the next cards with faces, the out-of-page slot test kept.

## Tasks & Acceptance

**Execution:**
- [x] Server: `DeckEditor`, `DecksController`, `DeckCardsController`, routes, policy, helper, `views/decks/*` -- first page HTML, index, faces endpoint back, paging/narrowing code removed
- [x] Client: `lib/deck_editor.ts`, `lib/deck_collection_order.ts`, `lib/deck_recommendations.ts`, `deck_{editor,collection}_controller.ts` -- index-driven state, template instantiation, faces ahead of scroll
- [x] `config/locales/en.yml`, `fr.yml` -- strings for client-built labels, both files
- [x] Tests listed in the Code Map

**Acceptance Criteria:**
- Given 1,500 cards, when the player types a search, picks a trump or a sort, then the list changes with no network request.
- Given 1,500 cards, when the editor opens, then the HTML stays ≲ 250 KB and the index ≤ 60 KB gzipped.

## Review Triage Log

Pass 1 (quick): high 1, medium 3, low 3, false 0, maybe-false 0.

| Finding | Verdict | Route | Evidence |
|---|---|---|---|
| After a sort, a gap or choosing a recommendation, the keyboard stop can sit on a hidden or undrawn card, leaving the grid unreachable by keyboard | high | patch | `sortBy`, `chooseGap`, `filterBy` keep the active card only while shown (`withActiveShown`); `choose` moves it only to a shown card. |
| A face the server does not answer is asked again on every keystroke, sort or filter | medium | patch | Unanswered refs wait until they leave and come back on screen. |
| Recommendation cases of the dropped Ruby test not ported (well-known first, obscure last, cap of twelve, ties to the most popular) | medium | patch | Added to `deck_editor.test.ts` and `deck_collection_order.test.ts`. |
| The collection count no longer follows the search or trump | medium | patch | `total` target written from `matches`. |
| A second load-more pattern and label (`.deck-collection__more`, "Show more cards") | low | patch | Uses `.list-more` and `layouts.list_more.more`. |
| Recommendations recompute at once but from the coverage of the last save | low | defer | Same as before paging; coverage comes from the server. Logged. |
| Sort options keep `?sort=` hrefs the server ignores | low | defer | Only middle-click is affected. Logged. |
| Behaviour comment in `deck_recommendations.ts` | low | patch | Removed. |

## Implementation Notes

Integrated as 7412a00b (a test matched an uppercase chip case-sensitively), review patch d931e159. Measured at 1,500 cards: HTML 231 KB (25 KB gzipped), index 82 KB (10 KB gzipped). Recommendations computed in the browser (author, 2026-11-30).

## Verification

**Commands:**
- `bin/rails test` -- expected: green
- `bin/rails test test/system/deck_editor_test.rb test/system/deck_blocked_copies_test.rb` -- expected: green
- `npm run test:js && npm run format:check && npm run lint:css` -- expected: green
- `bin/rails zeitwerk:check && bundle exec packwerk check && script/check_planning_references && script/check_file_sizes` -- expected: clean

**Manual checks:**
- Throwaway 1,500-card system test: HTML size, gzipped index size, and no request on search (performance entries).
