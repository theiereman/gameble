---
title: 'Market lists load their rows page by page'
type: 'feature'
ticket: ''
created: '2026-11-30'
status: 'built'
baseline_revision: 'f7dd593e226157a4ae89b704cf6eb841869d1ced'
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

**Problem:** Five market screens send every row in one response: buyers (the player's free copies other players want, up to thousands), my orders, my sales (all open listings), my bids, and the order form's available listings of a card.

**Approach:** Each list renders its first page and loads the next as the player nears the end, through the existing `next-page` controller and a turbo-stream answer, as the market's listings screen already does. Summaries, badges, counts and empty switches stay computed over the full set.

## Boundaries & Constraints

**Always:** Reuse `next_page_controller.ts` / `lib/next_page.ts` and the `a[rel=next]` links pattern; the next link is a real anchor carrying `data-turbo-stream`. Today's order with a unique tiebreak (add one where ties are undetermined). Filters (`kind`, `rarity`) survive into the next link. A screen with two groups (in progress, then ended) pages through the first group then the second, each heading shown once. Summaries, chip badges, the rarity list, counts and the order form's archive switch read the full set. GET never writes; no database id in URLs, DOM or params; every string in `en.yml` and `fr.yml`; files under their size limits.

**Never:** No paging of the wanted choices table or of a listing's bid history (author's decision). No change to which rows a screen holds. No new pagination controller. No other screen. No planning ids in code.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| First page | List longer than a page | One page plus a `rel=next` link | No error expected |
| Next page | Turbo-stream request | Rows appended once, links replaced or removed | No error expected |
| Group boundary | A page ends inside the first group | The next page finishes it, then starts the second under its own heading | No error expected |
| Filtered | Buyers with `kind` and `rarity` | Next link keeps both | No error expected |
| Summary | My sales / my bids with more rows than a page | Summary counts every in-progress row | No error expected |
| Landing | Cancel lands on a row not loaded | Focus falls back as it does when no row matches | No error expected |
| Order form empty | A card with no open listing | Archive offers shown as today | No error expected |
| Bad page | Page past the end or not a number | Last or first page | No 500 |

</frozen-after-approval>

## Code Map

- `app/frontend/controllers/next_page_controller.ts`, `lib/next_page.ts` -- reuse. Golden pattern for screens inside the `markets/tab` frame: `markets_controller.rb#show` :7-35 (`asked_page` from `concerns/market/storefront.rb:9`, `PER_PAGE+1` to know `more`, desk loaded only in `format.html`), `views/markets/screen.html.erb` :28-37 (`next-page` data on the `markets/tab` call), `markets/_pages.html.erb`, `markets/screen.turbo_stream.erb` (append `#market-tiles`, replace `#market-pages`). Pagy variant: `concerns/market/copy_grid.rb:21` + `market/_copy_pages.html.erb`. Array paging: `brotherhood_sets_controller.rb:13`; `decks/_pages.html.erb` (link with `data-turbo-stream`).
- **Buyers** -- `market/buyers_controller.rb` (filters :12, Ruby sort :21-23 `[has order, -price, -seekers, ref]`), `concerns/desk_loading.rb:17` (`WantedCopies`, whole set), `views/market/buyers/show.html.erb` (filter forms :6-23 target `market-tab`, loop :27-50), badge `views/markets/_chips.html.erb:5`. Slice the sorted Array; `@held_copies` already per shown card.
- **My orders** -- `queries/game/market/player_orders.rb` (SQL :17, in-progress/ended split in Ruby :36,:54-60, recent `sort_by(&:ended_at).reverse` with no tiebreak :40-43), `my_orders/show.html.erb` :7-14, `_group.html.erb` :6-21, `@placed` panel and `row-focus` landing from flash (:3, :19). Concatenate groups, slice, heading when the group changes.
- **My sales** -- `queries/game/market/seller_listings.rb` :16-18 (open `order(:ends_at, :id)`, ended 30 days `LIMIT 100`), `my_sales/show.html.erb` :11-19 (summary `selling`, `with_offers` over the in-progress set; both groups always render with an empty line), `_group.html.erb:21` (cancel landing = next row token), `market/cancellations_controller.rb:21-25`, `row_focus_controller.ts:20`.
- **My bids** -- `queries/game/market/bidder_listings.rb` :14-18 (Ruby partition, no tiebreaks), `my_bids/show.html.erb` :12-16 summary, :23-26 groups.
- **Order form** -- `market/orders_controller.rb` (`new`; re-rendered by `create`/`update` refusals :64-69; archive switch `@listings.empty?` :49), `queries/game/market/card_listings.rb:7` (`order(:ends_at, :id)`), `orders/_available.html.erb` :6-19 (list has no id).
- Tests: `test/controllers/market/buyers_controller_test.rb` :39, :84; `market_wanted_panel_test.rb:27`; `market/my_orders_controller_test.rb` :44, :88, :125, :158, :169; `market/my_sales_controller_test.rb:51`; `market/my_bids_controller_test.rb:53`; `test/domains/game/market/{wanted_copies,seller_listings,bidder_listings,card_listings}_test.rb`; system `market_wanted_copies_test.rb:31`, `market_orders_test.rb` :42, :73, :165, `market_sales_test.rb:80`.

## Tasks & Acceptance

**Execution:**
- [x] `market/buyers_controller.rb`, `buyers/show.html.erb` (+ stream) -- paged buyers, filters kept, badge on the full set
- [x] `market/my_orders_controller.rb`, `player_orders.rb` (tiebreak), views (+ stream) -- groups paged in sequence
- [x] `market/my_sales_controller.rb`, `seller_listings.rb` or the controller, views (+ stream) -- summary on the full set, landing fallback
- [x] `market/my_bids_controller.rb`, `bidder_listings.rb` (tiebreaks), views (+ stream)
- [x] `market/orders_controller.rb`, `orders/_available.html.erb` (+ stream) -- archive switch on the full set
- [x] `config/locales/en.yml`, `fr.yml` -- links labels, both files
- [x] Tests: rewrite those affected; cover every matrix row per screen in controller tests; one system test scrolling the buyers list to page 2

**Acceptance Criteria:**
- Given a player with 300 open listings, when they open my sales, then one page of rows arrives, the summary counts 300, and the rest load on scroll.
- Given a player with in-progress and ended orders across several pages, when they scroll to the end, then every order appears once, under its group's single heading.

## Design Notes

Page size 30 rows. Where the screen already builds the full Array in Ruby for its summary or sort (buyers, my orders, my bids), slice it with pagy `:offset`; where the order lives in SQL (my sales open group, order form) a SQL offset is fine as long as summaries keep their own count.

## Review Triage Log

Pass 1 (quick): high 1, medium 1, low 2, false 0, maybe-false 0.

| Finding | Verdict | Route | Evidence |
|---|---|---|---|
| Groups lose rows and a heading, or repeat a heading with duplicate ids, when the group boundary moves between page loads (bids and orders end on their own) | high | patch | `MarketRowPage` decided `opens` from the offset alone. Every group now renders from page 1 with its list (hidden by CSS until it holds a row), and stream pages only append to `…-<group>-rows`. |
| A stream page past the end re-sends the last page, appending its rows again | medium | patch | `row_page` returns no row for a stream asking past the last page. |
| Test name claims "three hundred-odd" sales for 31 | low | patch | Renamed. |
| Order form nav borrows `.market-screen__pages` | low | patch | Fixed by the shared `layouts/_list_more` (`.list-more`). |

## Implementation Notes

Integrated as ca489716 (a block-local variable fixed in a test), review patches f765b0a0. Deviation kept: screens answer a stream only when `page` is present, because a Turbo form redirect still prefers a stream. "My sales" still loads every open listing per page before slicing.

## Verification

**Commands:**
- `bin/rails test` -- expected: green
- `bin/rails test test/system/market_wanted_copies_test.rb test/system/market_orders_test.rb test/system/market_sales_test.rb test/system/market_bids_test.rb` -- expected: green
- `npm run test:js && npm run format:check && npm run lint:css` -- expected: green
- `bin/rails zeitwerk:check && bundle exec packwerk check && script/check_planning_references && script/check_file_sizes` -- expected: clean
