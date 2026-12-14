---
title: 'Same-screen switches reload a frame, not the page: market and archive shop sorts, sell/entrust card scope'
type: 'feature'
ticket: ''
created: '2026-12-14'
status: 'built'
baseline_revision: '2c71ca8c28d5e9ca694607f438a8fcf4bb7186de'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 1
context:
  - '{project-root}/docs/design-system.md'
  - '{project-root}/AGENTS.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** On the market, the sort menu, the archive shop's season and sort menus, and the sell/entrust "all cards" link each do a full Turbo Drive visit, which resets the scroll. The author's rule (2026-12-14) is that on the same screen a click reloads only the frame concerned.

**Approach:** The sort links target the `collection-results` frame with `turbo_action: "advance"`, which `SortComponent` allows through `link_data`. The filter form's hidden `sort` / `season[]` fields then move inside that frame and attach to the form with the `form:` attribute, so a later filter submit keeps the chosen sort. This is the pattern of `decks/_collection.html.erb:2-8`. The sell/entrust "all cards" link targets its results frame (`sale-results` / `entrust-results`).

## Boundaries & Constraints

**Always:** The address, back/forward and a direct load give the same screen as today. After a sort, a filter change keeps the sort, and a sort keeps the filters. Every GET stays read-only.

**Never:** Don't touch the "clear filters" links or the empty-state clear buttons, nor `library/*` (the pages/clear plan owns them). Don't touch the market chips or the buyers forms, which already use frames.

</frozen-after-approval>

## Code Map

- `app/views/markets/_sorts.html.erb:2-3` -- `SortComponent` with `link_data: { turbo_action: "replace" }`, inside `collection-results` (`_top`) -- add `turbo_frame: "collection-results"`, advance.
- `app/views/markets/_filters.html.erb:9` -- hidden `sort` field outside the frame -- move it into the frame with `form:` pointing at the filter form's id.
- `app/views/market/shops/_sorts.html.erb:3-7` and `market/shops/_filters.html.erb:7-8` -- the same for the season and sort menus.
- `app/views/market/sales/new.html.erb:49`, `app/views/market/entrustments/_region.html.erb:31` -- the "all cards" link -- point it at the results frame.
- `SortComponent` (`app/components/sort_component.rb`) -- check that its menu closes and the label of the chosen option updates when the frame swaps; it is inside the frame, so it is re-rendered.
- Tests: controller tests for the attributes. In the market system test (`test/system/market*_test.rb`), add a check that sorting keeps `window.scrollY` and a following filter keeps the sort.

## Tasks & Acceptance

**Execution:**
- [x] Market and shop sorts, the hidden fields, and sell/entrust "all cards".
- [x] Controller tests, and the system scroll check.

**Acceptance Criteria:**
- Given a scrolled market, when a sort is chosen, then the scroll stays, the grid is re-sorted, and the address carries the sort.
- Given a sorted market, when a filter changes, then the sort is kept.

## Verification

**Commands:**
- Do not run the test suites or system tests; write them. The coordinator runs everything once at the end.
- `npm run lint:js && npm run format:check && script/check_markup_apis && script/check_file_sizes` -- expected: clean

## Review Triage Log

- patch: the sell/entrust "all cards" link went back to a full visit, and the plan's change to it is reverted. On the sell screen it sits in a `data-turbo=false` form, so it was still a full visit. On entrust its href turned the default doubles filter off. The slot-purchase link outside the frame kept the old card. The link changes the screen's context, not only the grid (deferred).
- patch: the market sort system test now reads the scroll with `eventually` instead of once.
- patch (in the clear-and-pages plan): "Clear all" now keeps the current sort, and on the shop it shows after a season is picked.
- reject: the concern that Hotwire Native turns an advance from a frame into a new screen. `pioneer_rankings`, `grand_inventories/_scopes` and `market/buyers` already advance into frames.
