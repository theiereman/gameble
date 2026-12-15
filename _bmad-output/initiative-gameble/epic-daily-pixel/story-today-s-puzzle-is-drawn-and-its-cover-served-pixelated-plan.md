---
title: "Today's puzzle is drawn and its cover served pixelated"
type: 'feature'
ticket: '2'
created: '2026-12-15'
status: 'built'
baseline_revision: 'ea0df05734dec64642adb66931e3c3097eca9c37'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: [quick]
review_loop_iteration: 0
context:
  - '{project-root}/_bmad-output/initiative-gameble/spec-gameble/daily-pixel.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Daily Pixel has no puzzle: nothing draws the day's game, renders its pixelated steps or serves them without leaking the cover.

**Approach:** Add the tracer bullet of AD-83 and AD-84: a recurring job draws today's and tomorrow's puzzle from the season's bag, a render job stores 9 steps in Catalog, and a bare signed-in page serves the current step by the Paris clock under neutral tokens.

## Boundaries & Constraints

**Always:** Game owns the puzzle, Catalog the steps, the web layer the render and the pages; a GET never draws, renders or enqueues; tokens only in URLs and HTML; image routes sit outside the locale scope; every string in `en.yml` and `fr.yml`; Pundit policy on each action.

**Never:** answers, attempts, the gauge, the capsule, the hub panel, the modal (later stories); a Steam address, appid, card token or card-season token in the page or an image response; a new worker (a new queue joins the `share_images` worker); an entry in a `package_todo.yml`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Draw | No puzzle for a UTC date | One puzzle row, unique card, never Adult, Épique or Légendaire of the published season | Pool empty: `Failure(:empty_pool)` |
| Rerun | Puzzle exists for the date | Same row returned, nothing written | No error |
| Bag empty | Every pool card drawn in this season and lap | Next puzzle opens lap + 1 | No error |
| New season | Season published after a lap | First puzzle of the new season is lap 1 | No error |
| Steps | Paris 6:59 / 7:00 / 20:59 / 21:00 / next Paris date | step 1 / 2 / 8 / 9 / 9 | No error |
| Paris days | 2027-03-28 (23 h) and 2026-10-25 (25 h) | Same wall-clock steps; boundary instants correct in UTC | No error |
| Page | Signed in, puzzle ready | Current step image under a step token; changes at the next boundary | Not ready: "Le puzzle du jour arrive." |
| Future step | Step token above the current step, or a puzzle that is not today's | 404, never cached | No error |
| Render | Cover unusable or fetch fails | Error reported, puzzle stays not ready | Job retried by the recurring job |

</frozen-after-approval>

## Code Map

- `app/domains/catalog/app/models/catalog/share_image.rb`, `operations/catalog/store_share_image.rb`, `db/migrate/20261030093935_create_catalog_share_images.rb` -- the pattern to copy for `Catalog::PixelStep` and `Catalog::StorePixelSteps`; upload before the transaction, `ensure discard_unless_attached`.
- `app/domains/catalog/app/values/catalog/` -- add `PixelSteps` (`COUNT = 9`, `RENDER_VERSION = 1`); values are public.
- `app/domains/catalog/app/queries/catalog/` -- add `DailyPixelPool` (tiers 4 and 5 of the published season, `main_theme` not `"adult"` or nil), `PixelStepTokens` (step to token, nil unless all 9), `PixelStepImage` (card-season, token to step and PNG bytes).
- `app/domains/game/app/operations/game/collect_daily_bonus.rb`, `lib/application_operation.rb` -- operation pattern; subclass `ApplicationOperation`, not `Game::Operation` (no player).
- `app/domains/game/app/models/game/daily_pixel/clock.rb` (new, private), `operations/game/daily_pixel/draw.rb`, `queries/game/daily_pixel/{current,step_image,pending}.rb`, model `Game::PixelPuzzle` on `game_daily_pixels`, event `Game::DailyPixelDrawn`.
- `app/models/card_share_image/art.rb` -- reuse the fetch, host allowlist, size and grey-placeholder checks; extract the decoded image as a public method, leave `pixels` unchanged.
- `app/models/daily_pixel_cover.rb` (new) renders the 9 grids; `app/jobs/daily_pixel_job.rb` (recurring), `app/jobs/daily_pixel_steps_job.rb` (queue `pixel_steps`), `config/recurring.yml`, `config/queue.yml`, `test/config/queue_config_test.rb`.
- `app/controllers/share_images_controller.rb`, `config/routes.rb:321` -- pattern for the image controller and route; `app/policies/page_policy.rb` -- policy shape.
- `test/support/share_image_art.rb`, `app/domains/catalog/test/support/share_image_records.rb`, `test/controllers/share_images_controller_test.rb` -- stubbing Steam art, real vips, fixtures.

## Tasks & Acceptance

**Execution:**
- [ ] `db/migrate/*_create_catalog_pixel_steps.rb`, `*_create_game_daily_pixels.rb`; regenerate `db/schema.rb` as AGENTS.md says -- tables per AD-83 (steps unique on card-season, render version, step with a 1 to 9 check; puzzles unique on date and on season, lap, card-season)
- [ ] `Catalog::PixelStep`, `StorePixelSteps`, the three queries, `PixelSteps` value, `PixelStepsStored` event -- store all 9 in one call, idempotent per render version
- [ ] `Game::DailyPixel::Clock` -- `step(now, date)` and `next_change(now, date)` from Paris wall-clock time of day, 24:00 after the puzzle's Paris date, the reset instant after step 9
- [ ] `Game::DailyPixel::Draw`, `Current`, `StepImage`, `Pending` -- bag derived from the puzzles of the season and lap, secure random pick, unique-violation treated as the existing puzzle
- [ ] `DailyPixelCover`, `DailyPixelStepsJob`, `DailyPixelJob`, recurring entry (every 10 minutes, production and development), `pixel_steps` queue in the `share_images` worker -- grids 6, 8, 10, 13, 17, 22, 30, 40, 56 as a constant; crop square at the card-art anchor; the job draws today and tomorrow and enqueues a render for each pending puzzle
- [ ] `DailyPixelsController`, `DailyPixelImagesController`, `DailyPixelPolicy`, routes, view, locale keys -- the page names `<img>` by token, shows the coming state, writes nothing; the image answers 404 above the current step and sets `expires_in` to the next change, private, `noindex`
- [ ] Tests: draw (Adult excluded, no repeat, lap rollover, rerun, new season), clock (both Paris days, boundaries), Catalog (store, pool, tokens), jobs with real vips on a stubbed cover (9 PNGs of the grid sizes, idempotent), controllers (no `steam`, appid, `source_key`, card token in body or headers; future step 404; cache), queue config

**Acceptance Criteria:**
- Given a published season with Épique and Légendaire cards, when the recurring job runs twice, then today's and tomorrow's puzzles exist once with 9 stored steps each.
- Given a signed-in player at 10:00 Paris, when they open the page, then it shows step 3 and the image step token of step 4 answers 404.
- Given `bundle exec packwerk check` and `script/check_*`, when run, then they pass without a new `package_todo.yml` entry.

## Implementation Notes

## Plan Change Log

## Review Triage Log

Quick review, iteration 0: 0 high, 1 medium, 3 low, 1 false.

| Verdict | Route | Finding and evidence |
|---|---|---|
| low | rejected | `PixelStepTokens` runs one storage `exist?` per step on every page view. On the Disk service it is a file stat, and the object-storage move is already Deferred in AD-21; a cache would add a guard for a cost nobody meets today. |
| medium | defer | A drawn game whose cover is permanently unusable (`Art::Unusable`) leaves that day's puzzle never ready, retried and reported every 10 minutes. Real (`DailyPixelStepsJob#perform` rescues and returns), but the plan's matrix fixes "stays not ready, retried", so the redraw rule is a later decision. |
| low | rejected | The recurring job can enqueue a render already queued. `StorePixelSteps` and the early return make it harmless, and a guard would add a branch. |
| false | rejected | `Clock.reset_after` returns the UTC midnight, not Paris midnight, so summer's 00:00 to 02:00 Paris still serves the previous puzzle at step 9. That is the rule of the architecture (AD-84: the tail counts as after 21:00) and the UTC-day selection, and the test asserts it. |
| low | rejected | `invalid_pixel_steps` and `empty_pool` are not in alphabetical order. `i18n-tasks check-normalized` already lists `pagy/en.yml` and `pagy/fr.yml`, files this change did not touch, so the check already fails before it. |
| low | rejected | `errors.game.no_season` reads as the daily capsule's. The puzzle job only reports it and never shows it. |

## Design Notes

- The ticket asks the image cache to end at the step change, so it is `private` with `expires_in` the seconds to `next_change`, tighter than AD-83's immutable wording; amend that line in the same commit.
- Steps are stored at grid size (at most 56 × 56) and shown scaled with `image-rendering: pixelated`, so no sharper data exists on the server for a step than its own.
- The recurring job renders by re-enqueueing every pending puzzle, which replaces AD-83's handler; the enqueue still follows the committed draw.

## Verification

**Commands:**
- `bin/rails test app/domains/game/test app/domains/catalog/test test/jobs test/controllers test/config` -- expected: green
- `bundle exec packwerk check && bin/rails zeitwerk:check && script/check_operation_steps && script/check_cross_domain_writes` -- expected: no offence
- `npm run format:check && bundle exec i18n-tasks health` -- expected: pass
