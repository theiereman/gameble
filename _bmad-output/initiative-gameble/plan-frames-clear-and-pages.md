---
title: 'Same-screen switches reload a frame, not the page: clear-filters links and numbered pages'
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

**Problem:** The "clear filters" links (the library, every album, the Grand Inventory grid, the brotherhood set, the showcase editor, the library sets, the market and the archive shop, with their empty-state clear buttons) do a full visit with `turbo_frame: "_top"`. So do the numbered page links of `library/_pages`, which the album, the public collection, the brotherhood set, the showcase editor and the fortune register all use. Both reset the scroll. The author's rule (2026-12-14) is that on the same screen a click reloads only the frame concerned.

**Approach:**
- **Clear:** clearing resets the filter form and submits it to its results frame, through a `clear` action on the filter form's Stimulus controller. The link keeps its `href`, so it still works if the script fails, and the empty-state buttons do the same.
- **Pages:** the page links target the frame that holds them, with `turbo_action: "advance"`. That frame scrolls back into view only when its top has gone above the viewport, using Turbo's `autoscroll` with `data-autoscroll-block="nearest"`.

## Boundaries & Constraints

**Always:** The address, back/forward and a direct load give the same screen as today. The filter counts, pastilles and the status line read the cleared state. Every GET stays read-only. No markup is built in script.

**Never:** Don't touch the sort menus, the sell/entrust links (the market-sorts plan owns them), or the tabs and switches of La Confrérie, the fortune register, the feed and the trades (the screen-switches plan owns them, except the fortune register's pagination, which goes through `library/_pages` here). Don't change the next-page append mechanism itself.

</frozen-after-approval>

## Code Map

- `app/views/library/_filters.html.erb:51` -- the shared clear link (`turbo_frame: "_top"`, `turbo_action: clear_action`) -- make it `data-action` → the `collection-filters` controller's new `clear` (reset the inputs to their defaults, `requestSubmit`). Find what `clear_action` is for and keep that behaviour.
- `app/frontend/controllers/collection_filters_controller.ts` and its `app/frontend/lib/` module -- add `clear`, with a vitest test of the reset logic and a happy-dom test on a regenerated fixture.
- `app/views/library/_set_filters.html.erb:46` -- the library sets clear link, the same way.
- `app/views/markets/_filters.html.erb:79-80`, `markets/_empty.html.erb:10,13`, `market/shops/_filters.html.erb:51-52`, `market/shops/show.html.erb:32` -- the market and shop clear links and empty-state buttons, through the market filter form's controller. Clearing the search alone empties only the query.
- `app/views/library/_pages.html.erb:4,13,17` -- the page links: `data-turbo-frame` set to the enclosing frame's id, which the callers pass in as a local, plus advance. Give those frames `autoscroll` and `data-autoscroll-block="nearest"`: `library/_album.html.erb:54`, `library/_collection`, `brotherhood_sets/show.html.erb:38`, `showcase_editors/show.html.erb:25`, `fortune_registers/show.html.erb:80` (that last one is the frame the screen-switches plan adds; coordinate by id only if it already exists, otherwise leave the fortune register out and note it).
- Tests: controller tests for the attributes; system tests for clear and for page N keeping the screen (`window.scrollY` unchanged or brought to the grid top only when above).

## Tasks & Acceptance

**Execution:**
- [x] The clear action, on the library and on the market forms.
- [x] Frame-targeted page links with autoscroll.
- [x] vitest, happy-dom, controller and system tests.

**Acceptance Criteria:**
- Given filtered results, when "clear" is clicked, then the form and the results reset in place without a page visit, and the address drops the filters.
- Given paged results, when page 2 is clicked, then only the results frame changes, and it is brought into view only if its top was above the viewport.

## Verification

**Commands:**
- Do not run the Rails suites or system tests; write them. The coordinator runs everything once at the end. vitest on the touched files may run.
- `npm run lint:js && npm run format:check && script/check_markup_apis && script/check_screen_boundaries && script/check_file_sizes` -- expected: clean

## Review Triage Log

- patch: the fortune register's pages now target an inner `fortune-register-board` frame with autoscroll nearest, so the period and sort switches do not scroll.
- patch: a clear now also resets `set_kind`/`set_q` and reloads the set options, so the result matches a direct load of the address.
- patch: a clear now keeps the current sort (`clearedAddress`), and the shop shows "Clear all" when hidden `season[]` fields are attached.
- patch: an explanatory comment is removed from `lib/collection_filters.ts`.
- patch: the design-system rule now names the page-number autoscroll and the context-changing links that stay full visits.
- author ruling (2026-12-14): a page number goes back to a full visit, because the next page should start at the top. The frame-targeted page links, autoscroll frames and the register's inner board frame are removed.
