---
title: 'La Confrérie screen: the week header and the Inventaire | Organigramme tabs'
type: 'feature'
ticket: ''
created: '2026-12-14'
status: 'built'
baseline_revision: '2fbab7a220cf8f17d6049ad29401046e6298bfce'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context:
  - '{project-root}/docs/design-system.md'
  - '{project-root}/_bmad-output/initiative-gameble/ux-gameble/mockups/brotherhood-screen/Main.dc.html'
  - '{project-root}/_bmad-output/initiative-gameble/ux-gameble/mockups/brotherhood-screen/Inventaire.dc.html'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** The Grand Inventaire screen only shows the collection; the author wants one screen about the whole Brotherhood ("La Confrérie") that opens on the week's life of the game and will hold the org chart and, later, squads.

**Approach:** Rename the screen "La Confrérie", add a header of five week figures with their change against last week, and put the current inventory in an Inventaire tab beside an Organigramme tab (filled by the next plan), in the Market's tab style.

## Boundaries & Constraints

**Always:**
- Screen name "La Confrérie" / "The Brotherhood" (top bar, `<title>`, back labels that name this screen); the tab is "Inventaire" / "Inventory".
- Header, above the tabs, on both tabs: kicker "La Confrérie cette semaine – semaine N" where N is the ISO week number of the current UTC date (author's decision); five figures, each a big number, a short label under it, a muted sub line and a trend:
  | figure | this week | sub line |
  | active members | members with a bonus in the last 30 days, now | members in good standing, bots excluded, in total |
  | cards discovered | first discoveries | today |
  | capsules opened | packs opened | today |
  | trades accepted | accepted trades | "between N members" (distinct proposers and recipients) |
  | duels played | finished duels, practice excluded, the Strategy service's filter | "practice excluded" |
- "This week" is Monday 00:00 UTC to now (`WeeklyGoal.week_start`); the trend compares it with the same elapsed span of the previous week (active members: now against 7 days ago). Trend = rounded % change, "▲ +N %" in `--color-lime` up, "▼ −N %" in `--color-alert` down, "= 0 %" muted when equal, no trend when last week's figure is 0; read aloud as a sentence, not by colour.
- Top-level `.tabs` (Inventaire | Organigramme) on a `.tabs__panel`, as the Market does; the inventory (scope chips, head, views) lives in the Inventaire panel unchanged on desktop. On a phone the Cartes / Pionniers / Sets switch becomes a `.segmented` row of links (as `fortune_registers/show`), since a screen has one row of tabs.
- The week figures leave the inventory head's pace line; its latest discovery stays.
- French copy uses vous; every string in en.yml and fr.yml.

**Never:**
- No route or controller rename (`/inventory`, `GrandInventoriesController` stay); no change to the hub panel (third plan) and no org chart content (second plan).
- No new colours outside `tokens.css`; no `style` attribute; no markup built in script.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Rising week | 58 discoveries Mon–now, 52 in the same span last week | "58", "▲ +12 %" | — |
| Empty last week | 0 trades last week, 3 this week | "3", no trend | no division by zero |
| Monday 00:05 | nothing yet this week | zeros, trends from the first 5 minutes of last week | — |
| Visitor | signed out | same header and tabs | public read |
| Tab | `?tab=chart` | Organigramme tab current; its panel holds an empty state until the next plan | unknown tab → Inventaire |

</frozen-after-approval>

## Code Map

- `app/controllers/grand_inventories_controller.rb` -- `show` loads the inventory; add the week figures and the `tab` param (`TABS = %w[inventory chart]`).
- `app/views/grand_inventories/show.html.erb` -- order today: scopes, frame (head, phone tabs, views). New: week header, `.tabs`, `.tabs__panel` holding scopes + frame (inventory tab) or the empty state (chart tab).
- `app/views/grand_inventories/_tabs.html.erb` -- phone view tabs → `.segmented` links with `aria-current`, keeping `grand-inventory#tab` and `data-turbo-frame`.
- `app/views/grand_inventories/_head.html.erb` -- drop the week/today counts from the pace line, keep the latest discovery.
- `app/frontend/styles/grand-inventory.css` (364 lines, limit 500) -- the `@media (max-width: 719px)` rules keyed on `.grand-inventory__tabs`/`.tabs + .tabs__panel` follow the switch; at ≥720px the views grid stays, the switch hidden. Panels inside the tab panel lose their frame (design system: no border inside a tab panel).
- `app/domains/game/app/queries/game/landing_season_facts.rb` -- pattern to copy: cached for a minute, `Pack.opened_at`, `FirstDiscovery.discovered_at`, `WeeklyGoal.week_start`.
- `app/domains/game/app/models/game/daily_bonus_claim.rb` -- `of_active_members(now)` (distinct `player_id`).
- `app/domains/game/app/queries/game/service_figures.rb` -- the finished non-practice duel filter (`DuelAchievementMetrics::FINISHED_DUEL`, `SINCE_THE_BETA`); `game_trades` accepted rows use `closed_at`.
- `app/frontend/controllers/grand_inventory_controller.ts`, `app/frontend/lib/grand_inventory.ts` -- the tab switch logic; keep behaviour.
- `test/controllers/grand_inventories_controller_test.rb`, `test/system/grand_inventory_test.rb` -- extend; keep their existing assertions green.

## Tasks & Acceptance

**Execution:**
- [x] `app/domains/game/app/queries/game/brotherhood_week.rb` -- new query: the five figures, their sub-line values and last week's comparable values, cached a minute -- one read for the header.
- [x] `app/domains/game/test/brotherhood_week_test.rb` -- matrix rows: rising, empty last week, Monday start, practice duels and bots excluded.
- [x] `app/helpers/brotherhood_helper.rb` -- trend words and sign from two counts -- keeps the view plain.
- [x] `app/views/grand_inventories/_week.html.erb` -- the header (PanelComponent `brackets: true`, a `dl` of five figures).
- [x] `app/views/grand_inventories/show.html.erb`, `_tabs.html.erb`, `_head.html.erb`, controller -- as the Code Map says.
- [x] `app/frontend/styles/brotherhood-week.css` + `grand-inventory.css` -- header grid (5 columns, 2 on a phone), trend colours from tokens.
- [x] `config/locales/en.yml`, `fr.yml` -- screen name, header labels, sub lines, trend sentences, tab names, chart empty state (French plural keys with `zero`).
- [x] `test/controllers/grand_inventories_controller_test.rb`, `test/system/grand_inventory_test.rb` -- header, tabs, phone switch.

**Acceptance Criteria:**
- Given a signed-in player, when they open `/fr/inventory`, then the top bar reads "La Confrérie", the header shows the five figures with trends, and the Inventaire tab is current with today's inventory beneath.
- Given a phone width, when the player picks Pionniers in the segmented switch, then only the pioneer boards show, as with the old tabs.
- Given `?tab=chart`, then the Organigramme tab is current and the inventory is not rendered.

## Implementation Notes

- The trend helper mirrors `HubMarketHelper#hub_volume_change` (aria-hidden arrow text plus a visually hidden sentence, same colour tokens); the direction follows the rounded percent, so a change that rounds to 0 reads "= 0 %".
- Renamed the screen in `grand_inventories.show` (title, heading, back) and in `brotherhood_sets.show` (screen, title, back), the set screen being a child of this one. Left as they were: the hub panel title, the Collection tile, the landing link, the pioneer ranking's scope label and the settings sentence, which name the inventory rather than this screen.
- The phone switch's current option is a link with `aria-current="true"`, as in `fortune_registers/show`; the scope form and switch links still carry no `tab`, so they stay on the Inventory tab.
- Inside the tab panel, the Sets and pioneer panels drop their border for the sunken background, and the rarity cells take the sunken background so they still stand out from the panel.
- The new dynamic locale keys (`screen_tabs.*`, `week.figures.*`, `week.trend.*`) are added to `ignore_unused` in `config/i18n-tasks.yml`.
- `Game::GrandInventory#found_since` is no longer used by the screen; it stays, with its domain test.

## Plan Change Log

## Review Triage Log

### Pass 1 (quick) — high 0, medium 1, low 1, false 0, maybe-false 0; 1 rejected
- medium · patch · `grand-inventory.css` `.grand-inventory__views .panel` also matched the card grid's filter bottom sheets (`BottomSheetComponent` panels stay in place under `.grand-inventory__views`), dropping their frame and overlay shadow. Patched: the rule now targets `.grand-inventory__sets.panel` and `.grand-inventory__pioneers .pioneer-board` only.
- low · patch · `.grand-inventory__pace b` was dead once the week/today keys went. Deleted.
- low · rejected · `Game::BrotherhoodWeek.call` also runs on the grid's turbo_stream pages; cached a minute, negligible, and moving it means restructuring the early return.

## Design Notes

The mockup's Inventaire artboard draws Cartes / Pionniers / Sets as a segmented switch on desktop; the code shows all three views at once from 720px and tabs only on a phone, so only the phone switch changes. The release must wait for the second plan, which fills the Organigramme tab.

## Verification

**Commands:**
- `bin/rails test test/controllers/grand_inventories_controller_test.rb app/domains/game/test/brotherhood_week_test.rb` -- green
- `bin/rails test test/system/grand_inventory_test.rb` -- green
- `bin/ci`, `bin/rails zeitwerk:check`, `bundle exec packwerk check` -- green
