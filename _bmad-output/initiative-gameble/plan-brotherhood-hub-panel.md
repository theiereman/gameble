---
title: 'The hub panel becomes La Confrérie'
type: 'feature'
ticket: ''
created: '2026-12-14'
status: 'built'
baseline_revision: '621d146cb'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context:
  - '{project-root}/docs/design-system.md'
  - '{project-root}/_bmad-output/initiative-gameble/ux-gameble/mockups/brotherhood-screen/Hub.dc.html'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** The hub's "Le Grand Inventaire" panel leads to a screen that is now "La Confrérie" and holds more than the inventory.

**Approach:** Rename the panel "La Confrérie" and give it the members figure with its trend and the player's post beside the inventory gauge and latest discovery, as the Hub artboard's "Proposé" panel draws it.

## Boundaries & Constraints

**Always:**
- One linked panel (`hub-linked`, as today): its title "La Confrérie" with the chevron leads to the screen; no per-entry links (author: "un clic sur le module mène sur l'écran dédié à la Confrérie").
- Head: title left; right, "N membres" (active members) and the week trend, read from the same query and helper as the screen's header (`Game::BrotherhoodWeek`, trend sign and words), coloured from tokens.
- Entry "Inventaire": a small muted label, the found / total count, the `GaugeComponent`, the latest discovery row (thumb, game, "par" player, age) or the empty line, as today.
- A divider, then entry "Organigramme" (signed-in player): avatar, post title · service (seat title for a seat holder, "Sans poste" without a grade) and, when the player is in the seat race, "à N du 1er" (gap to the first; when first, to the second). The same reads as the screen's "Votre poste".
- Copy in vous, en.yml and fr.yml; rename the panel's CSS and i18n keys to the new name.

**Never:**
- No change to the screen itself, its route or its header.
- No new query: reuse the screen's.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Graded player | Comptable, 4th in the race | post line and "à 3 900 PiC du 1er" | — |
| No post | no grade | "Sans poste", no gap | — |
| Below grade 3 | grade 2 | post line, no gap | — |
| No trend | last week 0 members | count without trend | — |
| No discovery | empty inventory | today's empty line | — |

</frozen-after-approval>

## Code Map

- `app/views/pages/_grand_inventory_panel.html.erb` -- today's panel; rename to `_brotherhood_panel.html.erb`.
- `app/views/pages/home.html.erb:20`, `app/controllers/pages_controller.rb:27` -- where it renders and loads (`@grand_inventory`); add the week figures and the player's place there.
- `app/frontend/styles/grand-inventory-panel.css` -- its styles; rename with the panel.
- `config/locales/*.yml` `pages.home.grand_inventory.*` -- its strings.
- `test/controllers/hub_grand_inventory_panel_test.rb`, `test/frontend_fixtures/hub.html` -- its tests and the fixture written by `assert_html_fixture` (regenerate with `HTML_FIXTURES=write`, never hand-edit).
- The screen's queries and helpers from the two previous plans (`Game::BrotherhoodWeek`, the org chart's place for a viewer) -- reuse.

## Tasks & Acceptance

**Execution:**
- [x] `app/views/pages/_brotherhood_panel.html.erb` -- the new panel.
- [x] `app/controllers/pages_controller.rb`, `app/views/pages/home.html.erb` -- load and render it.
- [x] `app/frontend/styles/brotherhood-panel.css` -- renamed styles, entries and divider.
- [x] `config/locales/en.yml`, `fr.yml` -- renamed keys, new strings.
- [x] `test/controllers/hub_brotherhood_panel_test.rb` -- renamed test, every matrix row; regenerate `test/frontend_fixtures/hub.html` and keep the vitest tests that read it green.

**Acceptance Criteria:**
- Given the hub, when a player clicks the panel's title, then they land on the La Confrérie screen.

## Implementation Notes

Built before this plan: `Game::BrotherhoodWeek.call` (commit 43515cc69) with `BrotherhoodHelper#brotherhood_trend`; `Game::OrgChart.place(player)` (commit 621d146cb) with `OrgChartHelper#org_race_line` and the `_org_place` partial's wording. Reuse them; do not add a query. Another session edits this working tree at the same time (`friends/*`, invite links, referral code, their hunks in `en.yml`/`fr.yml`, `db/schema.rb`): leave those files and hunks alone and commit nothing.

## Plan Change Log

## Review Triage Log

### Pass 1 (quick) — high 0, medium 1, low 2, false 0, maybe-false 0
- medium · patch · the hub called `OrgChart.place`, which also computes the season figure and share the panel never shows, so every hub load ran two season aggregates plus the totals (query budget 39 → 54). Patched: `OrgChart.post` returns only the title, service and race, and `place` builds on it.
- low · patch · `assert_select ".brotherhood-panel__open", false` targeted a class that exists nowhere. Removed.
- low · patch · the seat holder's line and the leader's line had no hub test. Added.

## Verification

**Commands:**
- `bin/rails test test/controllers/hub_brotherhood_panel_test.rb` -- green
- `npm run test:js` -- green
- `bin/ci`, `bin/rails zeitwerk:check` -- green
