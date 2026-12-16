---
title: 'The Pixel capsule is a pack kind'
type: 'feature'
ticket: '4'
created: '2026-12-15'
status: 'built'
baseline_revision: '8eda0748d8387843ada65ae2d8c618d586371775'
route: 'full'
route_source: 'auto'
review: 'none'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
context:
  - '{project-root}/_bmad-output/initiative-gameble/spec-gameble/daily-pixel.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** The game has no Pixel capsule: no pack kind, no odds that follow the day's gauge, no origin look, and the odds page does not publish them.

**Approach:** Add `pixel` as a pack kind of 3 cards in the special reserve through every consumer that lists kinds, the odds between the top table and the standard table by gauge, the Paris-clock gauge, the mint origin art, and the published odds. No capsule is granted yet.

## Boundaries & Constraints

**Always:** extend the lists as they stand (regular, bonus, reward, duel); the war kind is not built and must be addable beside `pixel` later; schema changes expand only: checks replaced `NOT VALID` then validated in a second migration, no index; the top odds are the constant `DrawOdds::PIXEL_TOP` and the floor `DrawOdds::REGULAR`; every odds table sums to `DrawOdds::TOTAL` through largest-remainder rounding; the gauge is integer basis points from Paris wall-clock minutes; art only through `script/pixel_art/export.mjs` and `script/menu_themes/export.mjs`, never by hand; en and fr for every string.

**Never:** granting a capsule, the play row's capsule columns, the answer operation (story 5); the war kind; a tab or chip for Pixel (it joins the special reserve count); a gauge, bar or percentage drawn on a screen.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Top | Gauge 10 000 | 65 / 25 / 7 / 3 % over tiers 2 to 5, no Commune | No error |
| Floor | Gauge 0 | The standard capsule's odds (`DrawOdds::REGULAR`) | No error |
| Mid-day | 14:00 Paris, no miss; 7:00 with 2 misses | Gauge 5 000 | No error |
| Misses | Each miss | Gauge falls 2 500, never below 0 | No error |
| Clock | Before 7:00, 21:00 or later, past the puzzle's Paris date | Gauge top, floor, floor | No error |
| Daylight saving | Puzzle dates 2027-03-28 and 2026-10-25 | Same wall-clock gauge as other days | No error |
| Sum | Any gauge | Five weights sum to exactly 10 000 | No error |
| Kind | A pack of kind `pixel` with 3 cards | Stored, opened from the special reserve, counted in fortunes, exported | A pixel pack of 2 or 5 cards refused by the database |
| Page | How it works | Top odds, floor odds and the rule, fr and en | No error |

</frozen-after-approval>

## Code Map

- Commit `555db565e` (the duel kind, 37 files) is the template for every consumer; `db/migrate/20261117100000_add_duel_to_game_packs_and_game_fortunes.rb` and `...100001_validate_...` show the check-replacement style (old expression copied verbatim, `validate: false`, then `validate_check_constraint`).
- `app/domains/game/app/models/game/pack.rb` (enum, `PIXEL_SIZE = 3`), `queries/game/reserve.rb` (`KINDS["special"]`), `models/game/fortune.rb` (`PACK_COLUMNS`), `jobs/game/backfill_fortunes_job.rb`, `queries/game/fortune_board.rb`, `fortune_standing.rb`, `fortune_scale.rb`, `models/game/luck_odds.rb`, `models/game/draw_odds.rb`, `models/game/draw.rb`, `queries/game/pack_rules.rb`, `models/game/duel_capsule.rb` (how a pack of a kind is built).
- `app/domains/game/app/models/game/daily_pixel/clock.rb` -- add `gauge(now, date, misses)`; new `Game::PixelOdds` beside `DrawOdds`.
- `app/views/boosters/_capsule.html.erb`, `app/helpers/boosters_helper.rb`, `packs_helper.rb`, `config/locales/{en,fr}.yml` (`booster.origin.*`, `booster.canister_kind.*`, `booster.strings.origin_*`, `fortunes.profile.packs.*`), `config/i18n-tasks.yml`.
- `app/frontend/lib/booster_render.ts`, `booster_render_host.ts`, `booster_view.ts` and tests; `app/frontend/styles/booster-canister.css`, `booster-capsule.css`, `tokens.css`; `menu-themes.css` is generated (`script/menu_themes/export.mjs`, `--check`).
- `script/pixel_art/origin_canisters.mjs` (`ORIGIN_LOOKS`, emblem grids of 17 strings) and `export.mjs` -- add the Pixel grid from DESIGN.md's "Pixel pixel grid" and a `pixel` look; regenerate `app/frontend/images/pixel/canister-body-pixel.png`.
- `app/views/pages/how_it_works.html.erb`, `pages/_odds_table`, `test/controllers/how_it_works_test.rb`.
- `app/domains/game/test/support/game_packs.rb` (`pack_of`, `create_pack`), `pack_test.rb`, `fortune_test.rb`, `luck_odds_test.rb`, `duel_capsule_test.rb` -- test patterns.
- Export (`export_of.rb`) and deletion (`release_player.rb`) pass `pack.kind` through and need no change; a test proves it.

## Tasks & Acceptance

**Execution:**
- [ ] `db/migrate/*_add_pixel_to_game_packs_and_game_fortunes.rb` and `*_validate_...`, `db/schema.rb` -- kind check and card-count check (`kind <> 'pixel' OR cardinality(card_season_ids) = 3`) and `game_fortunes_packs_check` replaced, `game_fortunes.pixel_packs`; regenerate the schema as AGENTS.md says
- [ ] Game: `Pack` enum and size, `Reserve`, `Fortune` and its readers, `DrawOdds::PIXEL_TOP`, `PixelOdds.at(gauge)`, `Clock.gauge`, `LuckOdds` (a table-based expectation, with the floor table as the entry used when a pack's own figures are unknown), `PackRules` fields for the page
- [ ] Origin look end to end: locale keys, views, helpers, TypeScript map and type, CSS, `--color-capsule-pixel` token and regenerated themes, Pixel grid and look in the pixel-art scripts, regenerated PNG
- [ ] How it works: the Pixel capsule's paragraph, the top and floor odds tables and the rule, fr and en
- [ ] Tests: schema checks (3 cards ok, 2 and 5 refused), one pack of every `Pack.kinds` value opened, `PixelOdds` and `Clock.gauge` rows of the matrix incl. both DST dates, fortunes by kind, export carries `pixel`, How it works in fr and en, vitest of the origin map

**Acceptance Criteria:**
- Given a pixel pack in a player's special reserve, when the player opens the capsule screen, then it is named and coloured as a Pixel capsule and opens like any special pack.
- Given `node script/pixel_art/export.mjs --check` and `node script/menu_themes/export.mjs --check`, when run, then both pass.
- Given the war kind is added later, when its migration replaces the kind check, then the list it copies already holds `pixel`.

## Implementation Notes

## Plan Change Log

## Review Triage Log

## Design Notes

- A pixel pack's odds vary, so `Fortune` cannot know them from the kind alone; this story gives `LuckOdds` a table-based expectation and the floor entry as the default, and story 5 passes the real figures when it grants.
- The gauge is integer: `10 000 − min(10 000, elapsed share of 7:00 to 21:00 in basis points + 2 500 × misses)`, floored at 0; a later Paris date than the puzzle's counts as 24:00.

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test app/domains/game/test app/domains/catalog/test test/controllers/how_it_works_test.rb test/controllers/boosters_controller_test.rb test/lib` -- expected: green
- `node script/pixel_art/export.mjs --check && node script/menu_themes/export.mjs --check && npx vitest run app/frontend/lib/booster_view.test.ts` -- expected: pass
- `bundle exec packwerk check && bin/rails zeitwerk:check && bundle exec i18n-tasks missing unused && npm run format:check && npm run lint:css && npm run lint:js` -- expected: no offence
