---
title: 'The pioneer ranking takes the approved mockup: one period switch, a pioneer search, a "your place" tile and the register table'
type: 'feature'
ticket: ''
created: '2026-12-14'
status: 'built'
baseline_revision: '889cdd60a'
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

**Problem:** The pioneer ranking reached from La Confrérie's Pioneers tile (`/pioneers`, `pioneer_rankings#show`) is poorer than its own tile: two switches (seasons, then Week/Total), rank as small grey text, no avatars, no post under the name, no podium edges, the player's row not raised, "Your place" a lost link line, no count of ranked pioneers, no column heads, and no way to find a player.

**Approach:** Rebuild the page from the approved mockup (https://claude.ai/artifact/3hgNrogfEH9AwtHUMXyUWT, artboards `Pioneers.dc.html` and `PioneersPhone.dc.html`, "Proposé" column) at `page--reading` width: one `.segmented` period switch (All seasons / Current season / This week) on its own line, a full-width pioneer search under it, a "Your place · <period>" tile in the org chart's `org-place` shape, then the fortune register's table (`register__board`, `register__head`, `player-row`) with gold / silver / bronze podium edges, and the shared page links.

## Boundaries & Constraints

**Always:**
- One period switch, the same `.segmented` form of submit buttons the sets page (`grand_inventories/sets`) uses, with the same `seasons` param: absent = All seasons (period `total`), `current` = Current season (`season`), `week` = This week (`week`); the Pioneers tile link carries the inventory's scope that way (`pioneer_ranking_params` follows).
- The search field is the one the sets page uses (`filters__search`, `collection-filters` typed search, `q` clipped), reloading only the results; the address keeps `seasons` and `q`, and the switch and page links keep `q`.
- A search filters the ranked rows by player name (case- and accent-insensitive like other name searches in the app) and keeps each row's real rank; pages count only the matching rows.
- Your place tile (signed-in player with a place in the period): the shape of `grand_inventories/_org_place` (avatar 64, kicker "Your place · <period>" + chevron, "4th place" title, figures "Discoveries", "Ranked pioneers" = every ranked player in the period, "To the podium" = the third place's count minus the player's, shown only when the player is not on the podium); it links to the player's row exactly like today's place link; hover = accent outline. The pinned bottom place link (`pioneer_rankings/_place`) stays as it is.
- Table: the fortune register's `register__board` / `register__head` / `player-row` markup and styles (rank as a number, avatar, name + post, discoveries right-aligned, own row raised with the accent "You" badge), podium edges as the Pioneers tile's `grand-inventory__pioneer-row--1..3`.
- Frames reload in place keeping the scroll; focus returns to the pressed option, as on the sets page.
- Every string in `en.yml` and `fr.yml`.

**Never:** No new component, controller or CSS variant where one exists; no role/post filter; no change to the ranking query's order or ranks; no database change; no planning ids in code.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Default | `GET /pioneers` | All seasons pressed (period total); place tile; table with heads, podium edges on ranks 1–3, own row raised | No error expected |
| Period switch | press "This week" | Only the frame reloads, address `seasons=week`, scroll kept, focus on the pressed option; tile kicker and figures follow the period | No error expected |
| Search | type "kes" | Only players whose name contains it, with their real ranks; `q` in the address, kept by the switch and page links | Query clipped |
| No match / empty period | search matches nothing, or nobody discovered in the period | Empty panel line (existing empty copy for the period, a "no pioneer matches" line for a search) | No error expected |
| Visitor / no place | signed out, or no discovery in the period | No place tile; visitor sign-in line as today | No error expected |
| On the podium | player ranked 1–3 | Tile without the "To the podium" figure | No error expected |
| Tile link | tile from La Confrérie, scope week | Lands with "This week" pressed | No error expected |

</frozen-after-approval>

## Code Map

- `app/controllers/pioneer_rankings_controller.rb` -- `@scope` / `@choice` become one period from `seasons`; add the `q` filter on the ranked relation, keep ranks; give the view the ranked count and the third place's count.
- `app/domains/game/app/queries/game/pioneer_board.rb` -- `ranked`, `place`, `period_for`; the name filter belongs here (through `Accounts::PlayerDirectory`), never raw SQL on another domain's tables.
- `app/views/pioneer_rankings/show.html.erb`, `show.turbo_stream.erb`, `_rows.html.erb`, `_place.html.erb` -- the page to rebuild; `_place` (pinned link) unchanged.
- `app/helpers/pioneer_rankings_helper.rb` (`pioneer_ranking_params`), `app/helpers/grand_inventories_helper.rb` (`grand_inventory_pioneer_choice`), `app/views/grand_inventories/_pioneers_tile.html.erb` -- the tile link maps the inventory scope to `seasons`.
- `app/views/grand_inventories/_org_place.html.erb` + its CSS -- the tile shape to reuse.
- `app/views/fortune_registers/show.html.erb`, `_row.html.erb` + `fortune-register.css` -- the table to reuse.
- `app/views/grand_inventories/sets.html.erb` -- the switch + search + nested results frame pattern built just before.
- `app/frontend/controllers/pioneer_ranking_controller.ts` (+ test) -- status reading, `chose`, `reloaded`, `go`; adapt to one switch.
- `app/frontend/styles/pioneer_rankings.css` -- drop rules the page no longer uses.
- `test/controllers/pioneer_rankings_controller_test.rb`, `test/system/pioneer_ranking_test.rb`, `test/controllers/grand_inventories_controller_test.rb` (tile link) -- update.

## Tasks & Acceptance

**Execution:**
- [x] controller + query -- one period from `seasons`, name search keeping ranks, ranked count, podium gap.
- [x] views -- switch, search, nested results frame, place tile, register table with podium edges, page links keeping `q`; stream appends rows.
- [x] helpers + tile link -- `seasons` mapping.
- [x] Stimulus controller + its test -- one switch.
- [x] CSS -- reuse register and org-place styles; remove dead rules.
- [x] locales -- tile kicker/figures, column heads, search label/placeholder, no-match line.
- [x] tests -- controller tests for the matrix; one system test: switch reloads in place keeping scroll and address; phone width stacks without sideways scroll.

**Acceptance Criteria:**
- Given the page on a phone (390 px), when it renders, then switch, search, tile and table stack with no sideways scroll.
- Given the player's own row, when shown, then it is raised with the accent "You" badge like the fortune register.

## Verification

**Commands:**
- `bin/rails test test/controllers/pioneer_rankings_controller_test.rb test/controllers/grand_inventories_controller_test.rb` -- expected: pass
- `bin/rails test test/system/pioneer_ranking_test.rb` -- expected: pass
- `npx vitest run app/frontend/controllers/pioneer_ranking_controller.test.ts` -- expected: pass
- `npm run format:check && npm run lint:css && npm run lint:js && script/check_file_sizes && script/check_planning_references && bundle exec i18n-tasks missing && bundle exec packwerk check && script/check_cross_domain_sql` -- expected: clean

## Review Triage Log

| Finding | Verdict | Evidence | Route |
|---|---|---|---|
| English tile title reads "Place #4", not "4th place" | low | `place_tile.title` used `#%{count}` in en | patch |
| Tile link aria-label hides the period and the new figures | medium | The label replaced the link content for assistive technology | patch |
| Pinned place link hidden when unpinned, moved after the page links | false | The mockup replaces the unpinned line with the tile; the pinned bar still shows when pinned | rejected |
| Last podium row keeps a bottom rule | low | Podium rule's box-shadow beat the register's `:last-child` reset; direct CSS correction | patch |
| `org-place` overridden at 720px+ | false | Added on purpose so the tile sits on one row as the mockup draws it | rejected |
| `seasons` parsing duplicated from `GrandInventoryGrid` | low | Including the concern drags the collection grid in; a two-entry hash is not worth a shared module | rejected |
| Accent-folding comment explains code | low | Comment removed; the folding itself cannot be shared across domains | patch |
| Place and podium gap computed on every search reload and next page | medium | Three ranking queries thrown away per keystroke; now only when the tile renders | patch |
| Vitest test mounts hand-written markup | medium | Now mounts the `pioneer_ranking` fixture written from the server | patch |
| Rank number read without a label | medium | Now aria-hidden number plus visually hidden `pioneer_rank` | patch |
