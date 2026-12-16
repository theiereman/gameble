---
title: 'A player answers in five attempts'
type: 'feature'
ticket: '3'
created: '2026-12-15'
status: 'built'
baseline_revision: '0db9348804d33b1caa20a397a492e40e93255e42'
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

**Problem:** The puzzle page shows a pixelated image but a player cannot answer: no attempts, no search over the catalog, no end of game.

**Approach:** Add the play row and the answering operation of AD-86 without the capsule, a catalog-wide title search, and the page's field, five attempt lines and reveal once the game ends.

## Boundaries & Constraints

**Always:** an answer is a card picked from the search, never free text; progress lives on the server and survives a reload; the search lists the whole published catalog, every rarity and Adult included, and never a game already tried; a GET writes nothing; the play is found through the current player; comparison is by card, not card-season; no Steam address, appid or card id reaches the page before the player's game ends; en and fr for every string.

**Never:** the capsule, its columns, the gauge or odds (story 5); the modal, rolling digits, shake (story 6); share and community numbers (story 7); the hub panel (story 8); a play column added only for later; a clock reload of the page.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Correct | A card of the puzzle's game | Play finished, `found_at` set, game and cover revealed | No error |
| Miss | Another game, fewer than 5 misses | Attempt kept, line "✕ title", still playing | No error |
| Fifth miss | Fifth wrong game | Play finished, no `found_at`, game and cover revealed | No error |
| Repeat | A game already tried, even from another season's edition | Refused | `Failure(:repeat)` |
| After the end | Any answer once finished | Refused, no sixth attempt | `Failure(:finished)` |
| Unknown card | Slug or season not in the published catalog | Refused | `Failure(:unknown_card)` |
| Yesterday | Puzzle token of another UTC day | Refused | `Failure(:not_today)` |
| No puzzle yet | Steps not stored | Refused | `Failure(:not_ready)` |
| Search | Needle of 2 or more characters | Up to 6 matches by title in the locale, tried games left out | Under 2 characters: no list |
| Reload | Return later the same day | Attempts and state as left | No error |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/operations/game/collect_daily_bonus.rb`, `operations/game/operation.rb` -- the player-scoped operation pattern with the player lock; `Game::DailyPixel::Answer` follows it under the play row's lock.
- `app/domains/game/app/models/game/pixel_puzzle.rb`, `queries/game/daily_pixel/current.rb`, `step_image.rb` -- the puzzle and today's frame; reuse the UTC-day selection and `Clock`.
- `app/domains/catalog/app/queries/catalog/published_card_season_id.rb`, `card_views.rb` -- resolve slug and season number to a published card-season, and read title, studio, year, rarity, cover and `card_id`; `collection_grid.rb` and `CardSeason.matching_text` -- the title match to reuse for the new `Catalog::CardSearch` (published season, all rarities, locale title, escaped like, limit).
- `app/controllers/daily_pixels_controller.rb`, `app/views/daily_pixels/show.html.erb`, `config/routes.rb` (lines 75 and 329) -- the page to extend; add `daily_pixel_search` (GET) and `daily_pixel_answers` (POST) beside it; policies in `app/policies/daily_pixel_policy.rb`.
- `app/controllers/daily_bonuses_controller.rb` -- the POST pattern: `throttle_player`, `authorize`, `ApplicationOperation.failure_message`, redirect with `status: :see_other`; `errors.game.<code>` in both locales.
- `app/controllers/friend_searches_controller.rb`, `app/views/friend_searches/show.html.erb`, `app/frontend/controllers/friend_search_controller.ts`, `app/frontend/lib/set_search.ts` (`Debounce`, `clearsOnEscape`), its vitest and `test/frontend_fixtures/friend_search_results.html` -- the live-search pattern to copy as `daily_pixel_search_controller.ts`; no combobox primitive exists.
- `app/domains/game/test/support/daily_pixel_records.rb`, `app/domains/game/test/daily_pixel_test.rb`, `test/controllers/daily_pixels_controller_test.rb` -- test helpers and seeds to extend.

## Tasks & Acceptance

**Execution:**
- [ ] `db/migrate/*_create_game_daily_pixel_plays.rb`, `db/schema.rb` -- `game_daily_pixel_plays`: player and puzzle foreign keys, `card_season_ids bigint[]` default empty with `cardinality <= 5` check, `found_at`, `finished_at`, unique on player and puzzle; regenerate the schema as AGENTS.md says
- [ ] `Game::PixelPlay`, `Game::DailyPixel::Answer`, `Game::DailyPixelAnswered`, `Game::DailyPixel::Progress` -- the operation per the matrix under the play row's lock, one event; a query returning the attempts (title, hit or miss), the state and, only once finished, the reveal (title, studio, year, rarity, cover)
- [ ] `Catalog::CardSearch` -- title search of the published catalog for the locale, tried card ids excluded, at most 6, returning slug, season number, title, year
- [ ] `DailyPixelSearchesController`, `DailyPixelAnswersController`, policy actions, routes, rate limit on search, view and partials, `daily_pixel_search_controller.ts` with ArrowDown and ArrowUp between the field and the suggestions and Escape to clear, `daily-pixel.css`, en and fr keys (page strings and `errors.game.*`)
- [ ] Tests: operation (every matrix row), `CardSearch`, controller (search without tried games, progress after a reload, reveal only after the end, no Steam address before the end, en and fr, GET writes nothing), vitest of the controller on a fixture written by `assert_html_fixture`

**Acceptance Criteria:**
- Given today's puzzle, when a player picks five wrong games, then the fifth ends the game, the page reveals the game and cover, and no sixth answer is accepted.
- Given a player with two attempts, when they reload the page, then both attempt lines and the search still exclude those two games.
- Given the game is not finished, when the page and search responses are read, then none carries the puzzle's card title, slug, cover address or appid.

## Implementation Notes

## Plan Change Log

## Review Triage Log

Quick review, iteration 0: 1 low patched, 9 low or false rejected.

| Verdict | Route | Finding and evidence |
|---|---|---|
| low | patch | Header comments in `card_search.rb`, `answer.rb` and `progress.rb` restated the code, against the repository's no-comment rule; removed. The migration's table comment follows the convention of the other migrations and the TypeScript comment names a browser constraint, so both stay. |
| low | rejected | A finished player posting an unknown card gets `:unknown_card`, not `:finished`: both refuse and write nothing; the reorder would load the play before resolving the card. |
| false | rejected | `create_or_find_by!` leaving a row on a refusal: `:finished` and `:repeat` need earlier attempts, so the row already exists, and the other refusals come before it. |
| low | rejected | `Progress` with a missing card view (puzzle card unrated or its season unpublished): the pool only holds rated cards of a published season, which stay published. |
| low | rejected | The search view's "no game left" line for a finished game shows only to a stale tab: the field is gone after the end. |
| low | rejected | `CardSearch` repeats the title match instead of `matching_text`, which also matches the publisher; the two answer different questions. |
| low | rejected | `ATTEMPTS` and the SQL check hold the same 5; a migration cannot read the constant, and a change needs a migration anyway. |
| low | rejected | The visitor test accepts 302, 303 or 401, and one existing controller assertion was narrowed to the image token: both still fail on a regression. |
| false | rejected | The plan's unchecked task boxes and missing evidence: verification ran (tests, vitest, lint, packwerk, zeitwerk, the check scripts) and is in this change's report. |

## Design Notes

- Attempts are stored as card-season ids; the repeat and the match compare their `card_id`, so a game found through a newer season's edition still matches the puzzle drawn from an older one (AD-86).
- The suggestion list is a Turbo frame of one POST button per game, so picking sends the answer at once, as the mockup does; the unconfirmed-tap rule stays an open question in EXPERIENCE.md.
- Slug and season number identify a card in the answer, as on the card page; they reveal nothing, since the list holds the whole published catalog.

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test app/domains/game/test app/domains/catalog/test test/controllers/daily_pixels_controller_test.rb test/policies` -- expected: green
- `npx vitest run app/frontend/controllers/daily_pixel_search_controller.test.ts` and `npm run format:check && npm run lint:css && npm run lint:js` -- expected: pass
- `bundle exec packwerk check && bin/rails zeitwerk:check && script/check_operation_steps && script/check_cross_domain_writes && script/check_markup_apis && script/check_screen_boundaries && script/check_file_sizes` -- expected: no offence
