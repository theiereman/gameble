---
title: 'The Brotherhood sets page takes the approved mockup: period switch, set search, complete and closest sections of set modules'
type: 'feature'
ticket: ''
created: '2026-12-14'
status: 'built'
baseline_revision: '95661a12715f355a3572070ea729f66cd3202461'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context:
  - '{project-root}/docs/design-system.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** The full sets page reached from La Confrérie's Sets tile (`/inventory/sets`) is a bare text list that looks nothing like the tile leading to it: the panel title names the scope instead of the subject, complete and closest sets are mixed, there is no progress bar, no "go there" cue, and the scope cannot be changed on the page.

**Approach:** Rebuild the page from the approved mockup (https://claude.ai/artifact/3hgNrogfEH9AwtHUMXyUWT, artboards `Main.dc.html` and `SetsPhone.dc.html`, "Proposé" column): a `.segmented` period switch (All seasons / Current season / This week) on its own line, a full-width set search under it, then one panel holding a "Complete sets n / total" section and a "Closest n" section, each a grid of the Sets tile's set modules with a progress bar, ending with the shared "Charger plus" list-more link.

## Boundaries & Constraints

**Always:** Reuse existing pieces only: `.segmented` buttons as `pioneer_rankings/show` draws them; the search field markup and behaviour the Collection's set search uses (`library/_set_filters`: `filters__search`, `filters__search-field`, typed search reloading only a frame); `PanelComponent`; `grand-inventory__tile-head` with `.kicker` title and `grand-inventory__tile-figure`; the tile module `grand-inventory__module` / `grand-inventory__set-module` with the `set-row__bar` progress bar; `chevron_icon` after the set name; tile hover = accent outline; `layouts/list_more` ("Charger plus", no chevron). A switch or search reloads a frame that wraps the controls and results with `turbo_action: "advance"`, keeping the scroll; the address keeps `seasons` and `q`. Set name matching uses `SetSearch.normalize` on `SetLabel.for(set)` (case- and accent-insensitive). Every new string in `en.yml` and `fr.yml`. Each module stays a link to `brotherhood_set_path` exactly as today's row (with `seasons` when current).

**Never:** No new component, controller or CSS variant where one exists; no role/post filter; no change to the Inventory tab's tiles or the Sets tile; no database change; no planning ids in code.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Default | `GET /inventory/sets` | All seasons pressed; complete section first (newest completion first), then closest (fewest missing first), each module with name+chevron, found / total, bar; complete modules say "Discovered" | No error expected |
| Scope switch | press "This week" | Only the frame reloads, address gets `seasons=week`, scroll kept, focus back on the pressed option | No error expected |
| Search | type "valv" | Only sets whose label contains it (accents/case ignored) in both sections; header figures count the matches; `q` in the address and kept by the scope switch and "Charger plus" | Query clipped to `SetSearch::MAX_QUERY` |
| No match / nothing | search matches nothing, or no set progress at all | Both section headers still drawn with 0; one empty line in the panel (existing `.empty` copy for no progress, a "no set matches" line for a search) | No error expected |
| Next page | more rows than `LIST_PAGE_SIZE` | "Charger plus" appends the next page's complete rows to the complete grid and closest rows to the closest grid (turbo stream), keeping `seasons` and `q` | Last page hides the link |

</frozen-after-approval>

## Code Map

- `app/controllers/grand_inventories_controller.rb` -- `#sets`, `load_sets` (sorts complete by `completed_at`, closest by missing), `load_set_rows` (`list_page` over complete + closest). Add the `q` filter here, before paging; expose the filtered counts and the page slice partitioned into complete / closest.
- `app/views/grand_inventories/sets.html.erb`, `sets.turbo_stream.erb`, `_set_row.html.erb`, `_sets_pages.html.erb` -- the page to rebuild; the stream must append to two grids.
- `app/views/grand_inventories/_sets_tile.html.erb` -- the module markup to reuse for each set (name, found, total, done label); do not change the tile.
- `app/views/pioneer_rankings/show.html.erb` -- reference for a `.segmented` form of submit buttons targeting a results frame with `turbo_action: "advance"`.
- `app/views/library/_set_filters.html.erb`, `app/frontend/controllers/collection_filters_controller.ts` -- reference search field and typed-search submit; reuse the controller if it works on a form targeting this page's frame, else follow what `markets/_filters` does. Do not fork it.
- `app/models/set_search.rb` -- `clean`, `normalize` for the query.
- `app/frontend/styles/grand-inventory.css` (`.grand-inventory__module`, `.grand-inventory__set-module`, `.grand-inventory__set-rows`, `.grand-inventory__set-row`, `.grand-inventory-sets__panel`), `hub-daily-sets.css` (`.set-row__bar`) -- drop the old row styles the page no longer uses; grid `repeat(auto-fit, minmax(280px, 1fr))`, one column on a phone. Keep the file under 500 lines.
- `test/controllers/grand_inventories_controller_test.rb` (around lines 169, 308, 379–395) -- existing sets page assertions to update.
- `test/system/grand_inventory_test.rb` -- the scroll-keeping pattern for a frame switch.

## Tasks & Acceptance

**Execution:**
- [x] `app/controllers/grand_inventories_controller.rb` -- read `q` (clipped), filter set rows by normalized label before sorting/paging; give the view filtered complete/closest counts and the page's rows split by section -- search and two sections.
- [x] `app/views/grand_inventories/sets.html.erb` + new partial for one set module -- segmented scope form, search field, frame, panel with two sectioned grids of modules (link, name + chevron, found / total, done label, `progress` bar), list-more -- the mockup.
- [x] `app/views/grand_inventories/sets.turbo_stream.erb`, `_sets_pages.html.erb` -- append each section's rows to its grid; next link keeps `seasons` and `q` -- paging.
- [x] `app/frontend/styles/grand-inventory.css` -- module grid, hover outline, section spacing; remove dead set-row rules -- look.
- [x] `config/locales/en.yml`, `config/locales/fr.yml` -- section titles ("Complete sets" / "Sets complets", "Closest" / "Les plus proches"), search label/placeholder, no-match line, spoken figures -- i18n.
- [x] `test/controllers/grand_inventories_controller_test.rb` -- default page, week scope, search (accent-insensitive, counts), no match, page 2 stream into both grids with `q` kept -- I/O matrix.
- [x] `test/system/grand_inventory_test.rb` -- one test: on the sets page, scrolled down, the scope switch reloads in place keeping the scroll and the address -- browser-only behaviour.

**Acceptance Criteria:**
- Given the sets page on a phone (390 px), when it renders, then the switch, search and one module column stack with no sideways scroll.
- Given a module, when hovered, then it shows the accent outline like other clickable tiles, and it opens the set's album.

## Verification

**Commands:**
- `bin/rails test test/controllers/grand_inventories_controller_test.rb` -- expected: pass
- `bin/rails test test/system/grand_inventory_test.rb` -- expected: pass
- `npm run format:check && npm run lint:css && script/check_file_sizes && script/check_planning_references && bundle exec i18n-tasks missing` -- expected: clean

## Review Triage Log

| Finding | Verdict | Evidence | Route |
|---|---|---|---|
| `sets.html.erb` clear link reloads the outer frame, so keyboard focus falls to body | low | The link targets `grand-inventory-sets` with no `collection-filters#clear` binding and frame-focus finds no group for it; only a keyboard user who clicks Clear meets it, and a fix needs new focus plumbing | rejected |
| `grand-inventory-sets.css:1` header comment states intent, not an external constraint | low | The comment restates the selectors; deleting it is a direct correction | patch |
| `matching_sets` normalizes every label when there is no query | low | Needle is `""` with no search, so every render normalized all labels to keep them all; early return is one line | patch |
| Emptied search leaves `q=` in the address | false | Same as the Collection's search; the switch and list-more drop the empty value, and the page renders the same | rejected |
