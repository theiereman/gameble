---
title: 'La Confrérie Inventory tab: a this-week scope, Sets and Pioneers tiles, no view switch'
type: 'feature'
ticket: ''
created: '2026-12-14'
status: 'built'
baseline_revision: 'f9664b3d778c2e733886a1f30f8e756cae76f644'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context:
  - '{project-root}/docs/design-system.md'
  - '{project-root}/_bmad-output/initiative-gameble/ux-gameble/mockups/brotherhood-screen/Inventaire.dc.html'
  - '{project-root}/_bmad-output/initiative-gameble/ux-gameble/mockups/brotherhood-screen/InventairePhone.dc.html'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** The Inventory tab of La Confrérie still shows the first build: a phone-only Cards / Pioneers / Sets switch that hides blocks, a latest-discovery line, a sets preview with a "see all" toggle, and two pioneer boards. The author's annotated mockup (2026-12-14) replaces them.

**Approach:** The scope chips gain a third choice, "Cette semaine", which narrows the whole tab to the cards first discovered since Monday 00:00 UTC. The switch and the latest line go. Under the head sit two equal clickable tiles, Sets and Pioneers, then the Cards section, on every width (they stack on a phone). The full sets list moves to its own page behind the Sets tile.

## Boundaries & Constraints

**Always:**
- The week starts at Monday 00:00 UTC, as `Game::PioneerBoard.of_period(:week)` counts it. A card counts in the week when its first discovery across every edition falls in it.
- Each tile is one `<a>` with no button and no link inside: no "see all", pioneer names unlinked. Its title ends with the Lucide chevron-right (`chevron_icon`), as on the hub's Le Grand Inventaire panel (author's decision, 2026-12-14).
- Sets tile: the count of complete sets / the count of every set, then the first 4 sets of the existing order (complete newest first, then the fewest missing) as modules styled like the rarity modules. Each module shows its name, found / total, and "Découvert" when complete. The tile leads to the full sets page.
- Pioneers tile: the kicker "Découvertes" and the top 3 of the scope's period (week → `:week`, current → `:season`, all → `:total`). Each row shows rank, avatar, name, a "Vous" badge on the viewer's row, the member's post title, and the count. Left edges are gold, silver and bronze; the viewer's row is raised. The tile leads to the pioneer ranking for that period and scope.
- The modules of both tiles end on the same line: the 2 rows of sets match the 3 pioneer rows.
- Every string goes in en.yml and fr.yml (vous). Each action keeps its Pundit policy, and the GET stays read-only.

**Never:**
- Don't touch the Org chart tab or the hub panel.
- Don't add a week scope to the brotherhood set page or to the pioneer ranking's own chips.
- Don't keep the old switch, `view` param, sets toggle or pioneer boards as dead code.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Week scope | `?seasons=week`, 2 cards first found since Monday, 1 found last week | count 2 / total; rarities, sets and grid counted from those 2; Pioneers top 3 of the week; the chip is pressed | No error expected |
| Edition found again | a card found in season 1 a month ago, its season 2 edition found today | not in the week | No error expected |
| No pioneer yet | nobody discovered anything in the scope | Pioneers tile shows its empty line, still a link | No error expected |
| Old address | `?view=sets` or `?view=pioneers` | the tab renders normally, param ignored | No error expected |
| Sets page | `GET /inventory/sets` (HTML) | full sets page with back button, first page of rows, next-page link; Turbo Stream next pages unchanged | page past the end → last page |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/queries/game/grand_inventory.rb` -- `SCOPES` gains `:week`. Make the private `discoveries_sql` wrap the class SQL with `WHERE discovered_at >= :week_start` for `:week`. Put one private `binds` (season_id, `all_seasons: scope != :current`, week_start) behind `rows` and `cards_in_order`, so every count, set progress and grid query follows the scope. Leave the class `discoveries_sql` as is: `PioneerBoard.credited` uses it.
- `app/controllers/concerns/grand_inventory_grid.rb#inventory_scope` -- map `seasons=week` to `:week`.
- `app/helpers/grand_inventories_helper.rb#grand_inventory_seasons` -- return "week" for `:week`. Add the pioneer period helper here, or in `pioneer_rankings_helper.rb`.
- `app/helpers/pioneer_rankings_helper.rb` -- `pioneer_boards` (two boards) goes. `pioneer_ranking_params(choice, scope)` builds the tile's link: week → no period param.
- `app/controllers/grand_inventories_controller.rb` -- drop `VIEWS`, `@view`, `@latest` and `@pioneer_boards`. Load one `Game::PioneerBoard.board(period, viewer:)`, plus `Game::WornTitle.held_titles(players)` for the post titles. `load_set_rows` keeps `@complete_sets` / `@closest_sets`. The `sets` action renders an HTML page instead of redirecting.
- `app/views/grand_inventories/show.html.erb`, `_head.html.erb` (drop the pace paragraph and `latest:`), `_scopes.html.erb` (drop the hidden `view` field), `_sets.html.erb` → the Sets tile, `_pioneer_boards.html.erb` → the Pioneers tile. Delete `_tabs.html.erb`. Keep `_set_row`, `_sets_pages` and `sets.turbo_stream.erb` for the new page.
- New `app/views/grand_inventories/sets.html.erb` -- back button, heading, the `#grand-inventory-set-rows` list and `_sets_pages`, inside the `next-page` controller as `_sets.html.erb` does today. Model it on `pioneer_rankings/show.html.erb`.
- `app/frontend/controllers/grand_inventory_controller.ts`, `app/frontend/lib/grand_inventory.ts` -- remove `tab`, `focusView`, `toggleSets`, the `viewField` / `setsPreview` / `setsAll` / `setsToggle` targets, `viewField`, `setsExpanded`, `DEFAULT_VIEW` and the "tab" pending. Keep `chooseScope`, `loaded` and announce. Update their vitest tests in `app/frontend/test/`.
- `app/frontend/styles/grand-inventory.css` -- remove the switch, views and preview rules. Add the two-column tile grid (one column under the existing phone breakpoint), tile, set module and pioneer row styles. Reuse the `.grand-inventory__rarity` look, the tokens and the hover/focus look of `.all-cards-tile` (`library/_all_cards_tile`). Stay under 500 lines.
- `pioneer_rankings/_rows.html.erb` and `pioneer-row` CSS stay for the ranking page. Don't reuse them in the tile: they link names.
- Locales -- `grand_inventories.show.scopes.week` ("Cette semaine" / "This week") with its `status.week`; Sets tile and page keys; drop `show.tabs.*`, `show.pace.*`, `sets.all`, `sets.complete`, `sets.closest` and any other key left unused. `i18n-tasks unused` must stay clean.
- Tests: `test/controllers/grand_inventories_controller_test.rb` (pace, phone view, sets-tab tests rewritten), `test/system/grand_inventory_test.rb` (the phone tabs journey becomes stacked tiles), fixtures regenerated with `HTML_FIXTURES=write`.

## Tasks & Acceptance

**Execution:**
- [x] `grand_inventory.rb`, `grand_inventory_grid.rb`, helpers -- add the week scope -- one place decides which discoveries count.
- [x] Controller and views -- the tiles, the head without pace, the sets page, `_tabs` removed -- the mockup layout.
- [x] Frontend controller and lib, with their tests -- remove the dead switch and toggle code.
- [x] `grand-inventory.css` -- tile grid, modules, rows, phone stack; remove the dead rules.
- [x] Locales en/fr -- add the new keys, drop the unused ones.
- [x] Tests -- a domain test of the week scope (the I/O rows), controller tests of the tiles, the sets page and the old `view` param, the system journey on desktop and phone.

**Acceptance Criteria:**
- Given a desktop, when the Inventory tab opens, then the Sets and Pioneers tiles sit side by side at the same height, their last modules end on one line, and the Cards section follows.
- Given a phone, when the Inventory tab opens, then the head, Sets, Pioneers and Cards stack with no switch and no horizontal overflow.
- Given the week chip, when it is pressed, then the frame reloads with the address `?seasons=week`, the status line is announced, and the chip keeps focus.

## Design Notes

The mockup's "›" after the tile titles is drawn with `chevron_icon`, as in `pages/_brotherhood_panel.html.erb` (`hub-linked__arrow`). Fix the TileComponent row of `docs/design-system.md` the same way: a clickable tile's title ends with the chevron, which removes its clash with the "Go there" cue rule. Pioneer names in the tile are plain text (`PlayerNameComponent linked: false`), so the tile stays a single link; names stay linked on the ranking page.

## Verification

**Commands:**
- `bin/rails test test/controllers/grand_inventories_controller_test.rb app/domains/game/test test/controllers/pioneer_rankings_controller_test.rb test/controllers/brotherhood_sets_controller_test.rb` -- expected: green
- `bin/rails test test/system/grand_inventory_test.rb` -- expected: green
- `npx vitest run app/frontend/test` -- expected: green
- `bundle exec packwerk check && bin/rails zeitwerk:check && npm run lint:css && npm run lint:js && npm run format:check && script/check_file_sizes && script/check_markup_apis && bundle exec i18n-tasks unused && bundle exec i18n-tasks missing` -- expected: clean

## Review Triage Log

Pass 1 (quick lens): 2 medium, 4 low, 0 false, 0 maybe-false.

| # | Finding | Verdict | Route | Evidence / action |
|---|---------|---------|-------|-------------------|
| 1 | Set rows on the week sets page link to `brotherhood_set_path(seasons: "week")`, which the set page reads as all seasons | medium | patch | `BrotherhoodSetsController#show` only knows `"current"`; the row link now carries only what the set page understands, the next-page link keeps `week`. |
| 2 | The Pioneers tile counts every edition's first discovery since Monday (`PioneerBoard.of_period(:week)`); the head counts the first discovery per card | medium | defer | Real: a re-found edition credits its finder in the tile, not in the head. The ranking page has always counted this way; aligning it changes `PioneerBoard`, beyond this plan. |
| 3 | `data-grand-inventory-view` left in `_cards.html.erb` | low | patch | Its only reader `focusView` is gone; deleted. |
| 4 | `.grand-inventory__tiles` is a fixed two-column grid, while the design system says tiles sit in an `auto-fit` grid of 280px minimum | low | patch | Moved to the auto-fit grid. The "icon + title" clause is not applied: the author's approved mockup has no tile icon. |
| 5 | Medal edges follow `RANK()`, so tied players share a colour | low | reject | Tied players share a rank, and a shared medal reads correctly; the fix would add a branch. |
| 6 | `.grand-inventory__module*` copies the `.grand-inventory__rarity*` rules | low | patch | The two now share one grouped rule set. |
