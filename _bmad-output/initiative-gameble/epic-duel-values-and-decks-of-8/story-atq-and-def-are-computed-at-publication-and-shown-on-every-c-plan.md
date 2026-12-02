---
title: 'ATQ and DEF are computed at publication and shown on every card face'
type: 'feature'
ticket: '1'
created: '2026-12-02'
status: 'built'
baseline_revision: 'bb48c6f22efd835f061f933d32139e9217278637'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: [quick]
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/docs/design-system.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** A card has no duel values. The beta duel needs ATQ 1-10 (decile of Steam review count) and DEF 1-5 (decile of Steam % positive, halved, rounded up) per edition, frozen at publication and readable on every card face.

**Approach:** Two nullable columns on `catalog_card_seasons`, computed by one pure `Catalog::DuelDeciles` inside `PublishSeason`'s transaction, backfilled for already-published seasons by a rake task, carried by `Catalog::CardView` and drawn on `CardComponent` over a dark gradient at the art's foot (ATQ left, DEF right), plus the raw figures on the card detail.

## Boundaries & Constraints

**Always:** `duel_attack` 1..10 and `duel_defence` 1..5, both null together exactly when `review_count` is null (check constraints, added `NOT VALID` then validated in a second migration, strong_migrations). Equal values share the decile of their middle rank. Values never change once written (add both to `CardSeason::SEASON_DATA`). `DuelDeciles` is the only place the deciles are computed. Every string in `en.yml` and `fr.yml`; no database ids; no `style` attribute in server HTML; no planning ids in code or tests; no comments except a one-line external constraint. After the migrations regenerate `db/schema.rb` as AGENTS.md says (Postgres 18, never hand-edit).

**Never:** touch decks, `game_duel_stats`, duels or the Top Trump code (stories 2-8 of the epic). No tribute/unrated badge beyond "—". No new feature flag.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Spread values | 10 cards, distinct review counts | ATQ 1..10 one each; DEF per rating rank halved up | none |
| Ties | 4 cards, 3 share a review count at ranks 1-3 of 4 | the three share one ATQ, from the middle rank 2 of 4 | none |
| DEF rounding | rating deciles 1..10 | DEF 1,1,2,2,3,3,4,4,5,5 | none |
| No review count | `review_count` nil | `duel_attack` and `duel_defence` nil; face shows "—" | check blocks one without the other |
| Small season | 1 card | ATQ 1... (rank 0 of 1 → decile 1) | none |
| Rated season rows | `rating` always present, `review_count` nil | both nil (ATQ and DEF need the review count) | none |
| Backfill rerun | published season already filled | no change, idempotent | none |

</intent-contract>

## Code Map

- `app/domains/catalog/app/operations/catalog/publish_season.rb` -- `write_season_data` already writes rarity/themes with `update_all` from `rows` (`SeasonRows::Row` has `review_count`, `rating`); add a `write_duel_values` step there, same pattern as `write_main_themes`.
- `app/domains/catalog/app/models/catalog/card_season.rb` -- add the two columns to `SEASON_DATA`; model validation stays.
- `app/domains/catalog/app/models/catalog/` -- new pure `duel_deciles.rb`: `Catalog::DuelDeciles.call(rows)` returns `{ id => [attack, defence] }` for rows with a review count; deciles over those rows only; rank by ascending value, tied values take the middle rank; decile = `floor(middle_rank * 10 / n) + 1` capped at 10; DEF = `(decile / 2.0).ceil`.
- `db/migrate/` -- two migrations (columns + checks `validate: false`, then `validate_check_constraint`), timestamps after `20261130140001`; regenerate `db/schema.rb`.
- `app/domains/catalog/lib/tasks/catalog.rake` -- add `catalog:duel_values` filling every published season (reads `SeasonRows.call(season.id)`, `update_all`), idempotent like `catalog:number_seasons`.
- `app/domains/catalog/app/queries/catalog/card_view.rb` -- add `attack`, `defence` members, defaulting to nil in `initialize` like `card_id` (many tests build views without them).
- `app/domains/catalog/app/queries/catalog/card_views.rb`, `card_detail.rb` -- add the two columns to `COLUMNS` and pass them into `CardView`; `CardDetail` already carries `steam_reviews` (count, percent).
- `app/components/card_component.html.erb`, `card_component.rb`, `app/frontend/styles/card.css` -- a duel-values strip as the last child of `.card__art` (so it sits at the art's foot over a dark gradient): ATQ left, DEF right, labels from `cards.face.attack` / `cards.face.defence`, "—" when nil; every size (s, m, l, xl, grid); the gradient and font sized per `--card-*` tokens, no `style` attribute.
- `app/views/cards/_detail.html.erb` and `app/views/cards/_public.html.erb` (where `steam_reviews` shows) -- show "1 644 avis · 86 % positives" style raw figures beside the duel values.
- `config/locales/en.yml`, `config/locales/fr.yml` -- `cards.face.attack` ("ATQ"/"ATK"), `cards.face.defence` ("DEF"/"DEF"), `cards.face.no_duel_values` ("—"), the raw-figures line; run `i18n-tasks` check.
- `test/components/card_component_test.rb`, `test/domains/catalog/` (new `duel_deciles_test.rb`, `publish_season_test.rb`, `card_views_test.rb`, `card_detail_test.rb`), `test/system/` card face test -- see Verification.

## Tasks & Acceptance

**Execution:**
- [ ] `app/domains/catalog/app/models/catalog/duel_deciles.rb` -- pure deciles with middle-rank ties, DEF halved up -- one computation
- [ ] `db/migrate/*` + `db/schema.rb` -- columns, checks NOT VALID then validated -- strong_migrations
- [ ] `publish_season.rb`, `card_season.rb`, `catalog.rake` -- write at publication, freeze, backfill task -- values frozen once
- [ ] `card_view.rb`, `card_views.rb`, `card_detail.rb` -- carry the values to every face -- no extra query
- [ ] `card_component*`, `card.css`, detail views, locales -- show ATQ/DEF on every face and the raw figures -- A2 variant
- [ ] tests for the I/O matrix and a system test of a card face

**Acceptance Criteria:**
- Given a draft season, when it is published, then every card-season with a review count has both values per the matrix and the others have neither.
- Given any card face (collection grid, booster, detail), when it renders, then ATQ left and DEF right show over a dark gradient, and "—" when absent.
- Given the card detail, when it renders, then the raw review count and % positive show.

## Implementation Notes

## Plan Change Log

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 8 findings — high 0, medium 3, low 3, false 2, maybe-false 0
- findings:
  - `[medium]` `patch` missing tests for card_views, the backfill task and publish — added `card_views_test` (values, nil), `catalog_duel_values_task_test` (fills only unfilled, idempotent); the "no review count at publication" case cannot occur (a nil review count blocks publication as an unfilled source), so only `duel_deciles_test` covers nil.
  - `[medium]` `patch` one `update_all` per card in publication and the task — batched through `CardSeason.write_duel_values`, one statement per distinct pair (at most 50).
  - `[medium]` `patch` the backfill rewrote filled values — the task now only writes cards whose `duel_attack` is nil.
  - `[low]` `reject` nil rating would raise in DuelDeciles — `rating` is `null: false`, and an unrated row would be a schema change, not a case today.
  - `[low]` `reject` check constraint weaker than "exactly when" — deliberate: drafts and staged rows have a review count and no values until publication; DuelDeciles enforces the rest.
  - `[low]` `reject` strip padding fixed at every size — visual only, no evidence of a defect; settled at the story that polishes faces.
  - `[false]` `reject` raw figures not on the card detail — `card_detail_steam_reviews` in `_detail.html.erb` already renders the review count and % positive.
  - `[false]` `reject` plan mentions `_public.html.erb` found nothing to edit — the public card does not show Steam reviews, so there is nothing to place beside the values.

## Design Notes

Decile of middle rank: with n=4 and the first three tied, positions 0-2 → middle 1 → decile floor(1*10/4)+1 = 3. A lone card (n=1, position 0) → decile 1.

## Verification

**Commands:**
- `docker compose up -d && npm install` -- expected: Postgres on 5433, assets build
- `bin/rails test test/domains/catalog test/components/card_component_test.rb` -- expected: pass
- `bin/rails test test/system/<card face test>.rb` -- expected: pass
- `bin/rails zeitwerk:check && bundle exec packwerk check && bundle exec i18n-tasks health && npm run format:check && npm run lint:css && script/check_planning_references && script/check_file_sizes` -- expected: clean
- `RAILS_ENV=test SCHEMA=tmp/migrated_schema.rb bin/rails db:drop db:create db:migrate && cp tmp/migrated_schema.rb db/schema.rb` -- expected: schema has the columns and checks, no unrelated drift

## Auto Run Result

- Summary: ATQ 1-10 and DEF 1-5 are computed at publication by `Catalog::DuelDeciles`, stored in `catalog_card_seasons.duel_attack` / `duel_defence` (check constraints added NOT VALID then validated), frozen by `CardSeason::SEASON_DATA`, carried by `CardView` and drawn on every card face over a dark gradient; `catalog:duel_values` backfills published seasons.
- Files: deciles model, two migrations and `db/schema.rb`, `PublishSeason`, `CardSeason.write_duel_values`, rake task, `CardView`/`CardViews`/`CardDetail`, `CardComponent` and `card.css`, both locales, tests (deciles, publish, card_views, rake task, component, system).
- Review: 3 patches applied (tests, batching, no rewrite on rerun), 5 rejected with reasons above. Plus one fix of mine: `CardViews` did not pass the values into `CardView`.
- Follow-up review recommended: false.
- Verification: catalog, lib and components suites (598 runs) and the card face system test pass; zeitwerk, packwerk, i18n-tasks (none missing), prettier, stylelint, rubocop, planning-reference and file-size checks clean.
- Residual risks: `catalog:duel_values` not run on production data (story 8); the strip's padding is not visually reviewed on the smallest face.
