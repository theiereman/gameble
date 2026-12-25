---
title: 'A player finishes a daily mission and collects its capsule'
type: feature
ticket: '2'
created: '2026-12-25'
status: built
baseline_revision: '711b20cd0f04e54bcb69b4c5ce21a21c85f7ef61'
route: full
route_source: auto
risk: medium
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context: [_bmad-output/initiative-gameble/tickets/epic-personal-missions/tickets/story-a-player-finishes-a-daily-mission-and-collects-its-capsule.md, _bmad-output/initiative-gameble/spec-gameble/personal-missions.md, docs/design-system.md]
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E65-REQ-01, E65-REQ-03, E65-REQ-06, E65-REQ-08, E65-REQ-12, E65-REQ-13, E65-REQ-14, E65-REQ-15, E65-REQ-16, E65-REQ-19, E65-REQ-21, E65-REQ-22, INV-1, INV-3, INV-4

**Problem:** The hub gives a player nothing of their own to finish in a day beyond the daily capsule.

**Approach:** A Missions panel takes the daily capsule panel's place with three missions read live from what the game already stores. A finished one is recorded once and pays, on one click, a 3-card mission capsule: a new pack kind with a lime look.

## Boundaries & Constraints

**Always:**
- INV-1: a mission pays at most one capsule, whatever the client sends. INV-3: only duels ended on points count. INV-4: only `regular` packs count.
- Architecture rules AD-87, AD-88 and AD-90 as written, `daily_mission` only. Progress has no stored counter; the completion is one row, written after commit by a job that carries the source row's own time; a collection writes a missing row itself.
- Refusals, toast, How it works, legal and deletion texts are those of the story's Notes.
- With no season published, the daily capsule's line stays with neither button nor check.

**Never:** The seven-mission rotation, the other four missions and tied accounts (65.3). The week's section, its capsule and the completion figures (65.4). The notice and the waiting line (65.5). Any change to the daily capsule's rules, bell line or block on the capsule screen, or to the Daily Pixel and practice duels.

## I/O & Edge-Case Matrix

The story's Verification table is the matrix, row for row; each row needs a test in the layer it names.

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E65-REQ-03, INV-4 | Counting | 19 regular packs and one of each special kind today | "19 / 20" | none |
| E65-REQ-03 | Late job | Runs after midnight for an action before it | Row on the action's day | none |
| INV-1 | Double click | Two collections at once | One pack | The second is refused, already collected |
| E65-REQ-08 | Late press | Yesterday's line pressed today | Nothing given | "Cette mission n'est plus en cours." |
| E65-REQ-08 | Job not run | Target reached, no row | Collected; the job then adds nothing | none |
| E65-REQ-22 | No season | Finished mission | Row kept, "Récupérer" still there | No-season refusal |

</frozen-after-approval>

## Code Map

Architecture: `_bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md`, headings AD-7, AD-14, AD-76, AD-87, AD-88, AD-90 only. UX: `ux-gameble/DESIGN.md` "Missions panel" (line 1093) and Capsule origins rows (733, 746, 1127, 1182); `ux-gameble/EXPERIENCE.md` lines 107, 143, 144, 150, 152, 200, 335, 336, 739, 747, 749, 751, 907, 1020, 1136.

Pack kind, following commits `2d2c96710` (war) and `54575cb54` (Pixel):
- `app/domains/game/app/models/game/{pack,draw_odds,luck_odds,fortune}.rb`, `queries/game/{reserve,pack_rules,fortune_breakdown}.rb` (`RECIPES` raises on an unknown kind); `db/migrate/20261216140000*` and `20261216140001*` are the shape of the two migrations (kind check, card-count check, `game_fortunes` column and its check).
- `app/views/boosters/_capsule.html.erb:8`, `app/frontend/lib/booster_render.ts`, `booster_render_host.ts`, `styles/booster-capsule.css:156-190`, `booster-canister.css:9-30`, `styles/tokens.css:50`; the origin colours of the dealt cards, where `war` is missing too. Kind `daily_mission` shows as `data-origin="mission"`.
- `script/pixel_art/origin_canisters.mjs` (lime band, the standard "G", no emblem of its own), then `node script/pixel_art/export.mjs`; `script/menu_themes/themes.mjs`, then `node script/menu_themes/export.mjs`.
- `images/pixel/canister-small-special.svg` -- the panel lines' canister.

Missions:
- Copy the shape of `operations/game/collect_daily_bonus.rb` and `daily_pixel/collect_capsule.rb` (bank lock, published pool, `Pack.row`, event).
- Handlers: `subscriptions.rb` in the Game domain, `Handlers::Achievements` as the model for "after commit, one job per player named"; events `PackOpened`, `DailyPixelAnswered`, `DuelFinished`.
- Sources: `Game::Pack` `opened_at`; `Game::PixelPlay` `finished_at`; `Game::Duel.practice` (scope on `mode`), `ending`, `ended_at`.
- `operations/game/release_player.rb` (rows go before the packs), `queries/game/export_of.rb`, `app/models/player_export.rb`, `test/support/player_footprint.rb` in the domain, `accounts_controller_test.rb` (table to notice wording).

Hub:
- `app/views/pages/home.html.erb`, `_daily_booster.html.erb` (goes away), `_fold_toggle`, `_goal_odds` (the "i" pattern), `app/controllers/pages_controller.rb#home`, `daily_bonuses_controller.rb` and its stream, `app/frontend/controllers/bonus_arc_controller.ts` (its `PANEL` is the removed panel; both collections fly), `hub_fold_controller.ts` (animates the whole `.panel`; a section folds alone), `countdown` controller, `styles/hub-daily-sets.css`, `hub-done.css`, `hub-responsive.css`.
- `app/views/pages/how_it_works.html.erb`, legal and deletion texts in both locales.

## Tasks & Acceptance

**Execution:**
- [x] `db/migrate/*` -- `daily_mission` kind and its checks, `game_fortunes.daily_mission_packs`, `game_mission_completions` -- validate in a second migration
- [x] pack kind consumers above -- draw, reserve, luck, capsule screen, canister, token and themes
- [x] `app/domains/game/app/**/missions/*` -- calendar with one dated list of three, progress, completion, its job and handler, collection, the panel's query
- [x] route, controller, policy, throttle, Turbo Stream -- collection by POST carrying the mission and the period it was drawn for
- [x] hub panel, order, fold, focus, flight, styles at 1440px and 390px -- the daily capsule's panel and its dead code go
- [x] How it works, luck detail, export, deletion, legal page, both locales
- [x] tests -- every row of the story's Verification table, in the layer it names

**Acceptance Criteria:**
- E65-REQ-12: WHEN the hub is compared with the mockups at 1440px and 390px, the panel and the order of the others shall match them.
- E65-REQ-21: WHEN a hub is left open at the UTC change, the system shall show the new day's missions without moving the focus.

## Implementation Notes

- Author's instruction (2026-12-25): the five stories are built in a chain, so this plan went on without a stop for approval; it has no open question.

## Plan Change Log

## Review Triage Log

| Finding | Verdict | Route | Evidence |
|---------|---------|-------|----------|
| On a phone, focus and reading order follow the DOM, not the order shown | low | reject | True, and it follows from two different orders ruled for the desktop and the phone: one DOM cannot match both. |
| `completed_at` can be the time of an earlier opening when jobs overlap | low | reject | True by a few seconds, seen only in the player's export; the day and the capsule are right. The fix needs the time of the row that reached the target, for every source. |
| A row written by the collection carries the collection's time | low | reject | Same field, same reach. The architecture lets the collection write the row and names no time. |
| `completed_at` defaults to the current clock in `Complete` | low | patch | The argument is now required. |
| The "i" is not in a `.with-help` row | low | reject | Same gap; the folded head lays the fold over the title and hides the "i" alone, which needs both in the head's grid. |
| Comments in `missions.css` describe the code | low | patch | Removed. |

## Design Notes

- A daily list is data with a start day, never edited once started; story 65.3 adds the second one. Give the first a start day before any date the tests load the hub at.
- Keep the mission list as one table in code (key, target, event it follows, progress reader), so 65.3 and 65.4 add rows, not branches.
- Two missions that follow one event give one job per player, not one per mission.

## Verification

**Commands:**
- `bin/rails test app/domains/game/test test/controllers test/models test/policies` -- expected: green
- `npx vitest run` , `npx tsc --noEmit`, `npm run lint:js`, `npm run lint:css`, `npm run format:check` -- expected: clean
- `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `bin/rubocop`, `bundle exec i18n-tasks missing` -- expected: clean
- `node script/pixel_art/export.mjs --check`, `node script/menu_themes/export.mjs --check` -- expected: clean
- `db/schema.rb` regenerated from the migrations -- expected: no drift

**Manual checks:**
- The hub against the mockups at 1440px and 390px, in French and English; a mission capsule opened.
