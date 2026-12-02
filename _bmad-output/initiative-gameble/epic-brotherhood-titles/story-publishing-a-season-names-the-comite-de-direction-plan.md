---
title: 'Publishing a season names the Comité de direction'
type: 'feature'
ticket: '7'
created: '2026-12-02'
status: 'built'
baseline_revision: '40c5ca0a697e838024063afac9c4fb18f62e4dee'
route: 'full'
route_source: 'auto'
review: 'thorough'
review_source: 'pinned'
lenses_ran: [blind-hunter, edge-case-hunter, verification-gap, intent-alignment]
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/docs/design-system.md'
warnings: [oversized]
deferred:
  - summary: >-
      Once develop's version-2 duel tables are merged, a version-2 practice duel may count toward the Stratégie seat.
    evidence: |-
      On develop (32618832), game_duels gains a mode column that allows 'practice' while game_duels_version_2_check requires NOT practice, so a version-2 practice duel would carry practice = false. SeatRace filters strategy with NOT game_duels.practice, copied from ServiceMeasures, which has the same filter on develop. Settled by checking whether develop creates version-2 practice duels and how it flags them; any fix must reach both queries.
    location: >-
      app/domains/game/app/queries/game/seat_race.rb, app/domains/game/app/queries/game/service_measures.rb
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** Grades and posts exist, but no seat is ever awarded: a season publication names no Comité de direction, nobody wears "Direction de …", the season recap has no Comité section and the feed never announces one.

**Approach:** The `Catalog::SeasonPublished` handler enqueues `Game::AwardSeatsJob` (after commit). `Game::AwardSeats` ranks, per service, the active members of grade 3+ by their figure over the season that ended, stores one `game_service_seats` row per service for the new season (no holder when vacant), and publishes one `Game::SeatsAwarded`; its handler writes the Direction's `nomination` feed entry and a seat-lost notice for each dethroned holder. `WornTitle` shows the seat in place of the post; the recap lists the Comité.

## Boundaries & Constraints

**Always:**
- Window of "the season that ended": `[previous published season's published_at, this season's published_at)`; no previous published season → no lower bound. Figures per service, counted in the window: `archives` `game_set_tiers` tier `complete` by `reached_at`; `bourse` `SUM(ABS(available_delta + committed_delta))` of `game_market_ledger_entries` kinds `sale`/`purchase`/`mint` by `created_at`; `exchanges` `game_trades` `accepted` where the member is `proposer_id` or `recipient_id`, by `closed_at`; `exploration` `game_first_discoveries` by `discovered_at`; `strategy` the member's `game_duel_seats` of `game_duels` `finished` and not `practice`, by `ended_at`.
- Candidates for a service: members active at the publication (`DailyBonusClaim.of_active_members(published_at)`, which already excludes banned, deleted and bots) holding a `game_service_grades` row of grade ≥ 3 in that service, with a figure ≥ 1. Order: figure desc, then the earlier last counted event (MAX of the timestamp above), then player id. This ranking is one query, `Game::SeatRace.call(from:, to:)` → `{ service => [Standing(player_id, figure, last_counted_at), …] }`, so the next story's race reads the same order.
- `game_service_seats`: one row per (service, season_number), unique; `player_id` null means vacant. The current Comité is the rows of `MAX(season_number)` in the table. A second award for the same season inserts nothing (`ON CONFLICT DO NOTHING`) and returns `Failure(:already_awarded)` with no event; the job ignores that failure and raises on any other.
- Dethroned: a holder of the previous awarded season's rows (the greatest `season_number` below this one) who holds no seat in the new one. One `game_seat_notices` row per dethroned player and season (unique). A holder who keeps any seat gets no notice. Their grade rows are never touched.
- One event per operation (`SeatsAwarded`, data `{ season_number:, seats: { service => player_id or nil }, dethroned: [player_id] }`); one handler `Game::Handlers::Nominations` writes the feed entry and the notices in the transaction and publishes nothing.
- `WornTitle`: `Seat = Data.define(:service)`. Order: chosen and acting staff title; else, unless `none`, for an active member: a current seat (two seats → first in `Services::KEYS` order), else the post; else nothing. Still one query for `for_players`. `WornTitle.post(player)` (the picker's "Mon poste" choice) returns the seat when held, so the worn choice stays marked current.
- Chip: `active_title_tag` adds `profile-title--seat` for a seat: gold text and a gold outline (`--color-gold`), no star, no fill. Text `titles.<service>.seat`: fr "Direction des Archives", "Direction de la Bourse", "Direction des échanges", "Direction de l'Exploration", "Direction de la Stratégie"; en "Director of the Archives", "Director of the Exchange", "Director of Trades", "Director of Exploration", "Director of Strategy".
- Copy (author's French from EXPERIENCE.md, verbatim): feed "La Direction a le plaisir d'annoncer la composition du Comité de direction pour la saison %{number}." / "Management is pleased to announce the Executive Committee for season %{number}.", headline kicker "La Direction" / "Management"; bell "Nous vous remercions pour votre contribution exceptionnelle. Vous retrouvez votre poste." / "Thank you for your outstanding contribution. You return to your post.", action "Voir" to the player's own public profile, key `seat:<season_number>`, 7-day window and `PER_KIND` like promotions, placed right after the promotion lines; recap section heading "Comité de direction, saison %{number}" / "Executive Committee, season %{number}", vacant row "Poste vacant" / "Vacant post".
- The `nomination` feed entry has no player, no card, no reactions, no byline (like `reorganisation`), carries `season_number`, shows under TOUT for everyone, and is in no filter.
- Recap (`season_allocations#show`): a last section, after "received" and before CONTINUER, listing the five services in `Services::KEYS` order for the recap's `season_number`: holder name (`persona_name`, else the feed's nameless word) and the seat title, or "Poste vacant" with the seat title. A holder no longer in good standing reads as vacant. Omitted while that season has no seat rows yet. Reuse `season_allocations/_section` and the `allocation-list`/`allocation-row` classes.
- Account release: the player's seats become vacant (`player_id` set to null, row kept), their seat notices are deleted.
- Schema expand/contract: migration `20261203110000_create_game_service_seats.rb` creates both tables (checks: service in the five, `season_number > 0`), adds `game_feed_entries.season_number` (integer), and replaces the feed's kind, set and duel_stats checks with `nomination` added (player null, card and rarity null) plus `(kind = 'nomination') = (season_number IS NOT NULL)`, all `validate: false` (copy `db/migrate/20261202130000_add_promotions_to_game_feed_entries.rb`); `20261203110001_validate_game_feed_entries_nominations.rb` validates them. Never number a migration below `20261203110000`.
- Worktree rules: work only in `/home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles-47-7` (absolute paths, `cd` into it in every shell command); every test command uses `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w477b` and `PARALLEL_WORKERS=4`; system tests `CHROME_BIN=/usr/bin/chromium` and `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w477_sys`, only the files touched; never commit, fetch or push; never touch `config/*.key`; if the rtk hook refuses git, use `/usr/bin/git`.

**Never:** the service star or a button chip; Mes indicateurs or the season race on the profile; storing standings or snapshots; changing `ServiceMeasures`, `GradeMember` or how grades rise; a demotion of any kind; push notices or live bell reload for seats; a pixel mark for the Direction; a vacancy sentence in the feed entry.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Number one | archives grade 3: A 5 sets in window, B 3 | A holds archives for season n | — |
| Below grade 3 | C grade 2 with 9 sets | not a candidate; A still seated | — |
| Outside window | A's sets before previous publication | not counted | — |
| Tie | A and B 4 sets each, B's last earlier | B seated; same time → lower player id | — |
| No candidate | no grade-3 member with figure ≥ 1 in strategy | strategy row with null holder; recap "Poste vacant" | — |
| Excluded | banned, deleted, bot, or inactive at publication | not a candidate | — |
| Dethroned | D held exploration n−1, E wins it at n (or vacant) | one notice for D, bell line, D wears their post again | — |
| Kept a seat | D held exploration n−1, wins archives at n | no notice; D wears the archives seat | — |
| Second award | job runs twice for season n | `already_awarded`; no new row, entry or notice | job ignores it |
| First award | no earlier published season, no earlier seats | window from the start; nobody dethroned | — |
| Display | holder with `post` / `none` / chosen staff | seat chip / nothing / staff title | — |
| Inactive holder | holder, last claim 31 days ago | no chip | — |
| Released holder | holder deletes their account | seat vacant (row kept), notices deleted | — |

</intent-contract>

## Code Map

- `app/domains/game/app/handlers/game/handlers/season_published.rb` -- add `AwardSeatsJob.perform_later(season_id)`; jobs already enqueue after commit (`config/initializers/active_job.rb`).
- `app/domains/game/app/operations/game/announce_reorganisation.rb`, `events/game/services_reorganised.rb`, `jobs/game/compute_duel_stats_job.rb` -- shapes for a non-player `ApplicationOperation`, an event with a stream name, and a job.
- `app/domains/game/app/queries/game/service_measures.rb` -- the cumulative measures (read only; do not change): copy the five filters, adding the window and the per-service timestamp.
- `app/domains/game/app/models/game/daily_bonus_claim.rb` -- `of_active_members(now)`.
- `app/domains/catalog/app/models/catalog/season.rb` -- `published` scope, `number`, `published_at`.
- `app/domains/game/app/handlers/game/handlers/promotions.rb` -- handler shape (`event.metadata[:timestamp] || Time.current`).
- `config/initializers/event_store.rb` -- subscribe `Nominations` to `Game::SeatsAwarded` next to `ReorganisationFeed`.
- `app/domains/game/app/models/game/feed_entry.rb` -- `KINDS`, add `record_nomination(season_number:, now:)`.
- Every list naming `reorganisation` gains `nomination`: `app/models/feed_items.rb:10`, `app/views/feeds/_entry.html.erb:7`, `app/helpers/feed_helper.rb:8,77`, `app/domains/game/app/queries/game/feed_entries.rb:119`, `test/controllers/feeds_controller_test.rb:146`.
- `app/domains/game/app/queries/game/worn_title.rb` -- add the seat column to `rows` (correlated subquery on `game_service_seats` at the table's `MAX(season_number)`), `Seat`, and the seat in `worn`/`post`.
- `app/helpers/profile_titles_helper.rb`, `app/frontend/styles/profile-title.css` -- seat text and class.
- `app/views/own_profiles/_title_sheet.html.erb` -- compares `active == post`; works unchanged once `post` returns the seat.
- `app/domains/game/app/queries/game/bell_items.rb`, `app/helpers/bell_helper.rb` -- add `seat_losses` beside `promotions`; `test/helpers/bell_helper_test.rb:152` builds a `Result` and needs `seat_losses: []`.
- `app/domains/game/app/queries/game/season_allocation_recap.rb`, `app/views/season_allocations/show.html.erb`, `_section.html.erb` -- `Recap` gains `comite`; the new section.
- `app/domains/game/app/operations/game/release_player.rb` -- vacate seats, delete seat notices. `test/controllers/accounts_controller_test.rb` maps both new tables to "votre profil et son lien" / "your profile and its link".
- `test/support/active_titles.rb` (`wear_post`), `test/support/service_grades.rb`, `test/support/catalog_seeds.rb` (season publication helpers) -- reuse in tests.

## Tasks & Acceptance

**Execution:**
- [ ] `db/migrate/20261203110000_create_game_service_seats.rb`, `20261203110001_validate_game_feed_entries_nominations.rb`, `db/schema.rb` -- as in Boundaries; regenerate the schema from migrations (Verification).
- [ ] `app/domains/game/app/models/game/service_seat.rb`, `seat_notice.rb` -- models.
- [ ] `app/domains/game/app/queries/game/seat_race.rb` -- the ranking.
- [ ] `app/domains/game/app/operations/game/award_seats.rb`, `events/game/seats_awarded.rb`, `jobs/game/award_seats_job.rb`, `handlers/game/handlers/nominations.rb`, `season_published.rb`, `config/initializers/event_store.rb` -- the award.
- [ ] `feed_entry.rb`, `feed_items.rb`, `feeds/_entry.html.erb`, `feed_helper.rb`, `feed_entries.rb` -- the nomination entry.
- [ ] `worn_title.rb`, `profile_titles_helper.rb`, `profile-title.css` -- the seat chip.
- [ ] `bell_items.rb`, `bell_helper.rb` -- the seat-lost line.
- [ ] `app/domains/game/app/queries/game/comite.rb` (`Game::Comite.call(season_number)` → five `Member(service, player)` or empty), `season_allocation_recap.rb`, `season_allocations/show.html.erb` -- the recap section.
- [ ] `release_player.rb` -- release.
- [ ] `config/locales/fr.yml`, `config/locales/en.yml` -- every string in Boundaries.
- [ ] Tests: `test/domains/game/seat_race_test.rb` (each service's window and timestamp, exclusions, tie order); `test/domains/game/award_seats_test.rb` (matrix rows number one through first award, event data, the handler's entry and notices, the job ignoring `already_awarded`, the season handler enqueuing the job); `worn_title_test.rb` and `profile_titles_helper_test.rb` (Display, Inactive holder, two seats, `post`); `test/controllers/bells_controller_test.rb` (the line, 7-day window); `test/controllers/feeds_controller_test.rb` (a visitor reads the nomination in French and English, once, no byline); `test/controllers/season_allocations_controller_test.rb` (Comité with a holder and "Poste vacant"; omitted with no rows); `delete_player_test.rb` or `release_player` test (Released holder); `accounts_controller_test.rb` mapping.

**Acceptance Criteria:**
- Given season 2 published with A the archives number one among grade-3 members and no strategy candidate, when the job runs and a player opens the allocation screen in French, then the Comité section lists A with "Direction des Archives" and "Poste vacant" for "Direction de la Stratégie", and the feed shows exactly one "La Direction a le plaisir d'annoncer la composition du Comité de direction pour la saison 2."
- Given A holds the archives seat and shows their post, when anyone reads A's profile, feed entries or trades, then the chip reads "Direction des Archives" with the `profile-title--seat` class.
- Given D held the exploration seat of season 1 and loses it at season 2, when D opens the bell in French, then one line reads "Nous vous remercions pour votre contribution exceptionnelle. Vous retrouvez votre poste." and D's chip shows their post.

## Implementation Notes

- Built by the implementing subagent from the Code Map, file for file: two migrations and `db/schema.rb`; `ServiceSeat`, `SeatNotice`, `SeatRace`, `AwardSeats`, `SeatsAwarded`, `AwardSeatsJob`, `Handlers::Nominations`; the season handler and the event store; the feed lists; `WornTitle`, the helper and the gold chip; the bell line; the recap section through a small committee query and `SeasonAllocationsHelper#allocation_seat_holder`; `ReleasePlayer`; both locales (plus `errors.game.already_awarded`).
- `AwardSeats#call` takes the `Catalog::Season` (`season:`); the job loads it by id.
- The bourse figure leaves out ledger entries of amount 0, so a zero entry never becomes the "last counted event" of a tie; the total is unchanged.
- The nomination entry has no unique index of its own: only the `Nominations` handler writes it, inside an award that has just inserted the season's five seat rows under their unique index.
- Migrations renumbered to `20261203110000`/`…01` at the cherry-pick onto feature/brotherhood-titles, after 47.5's `20261203100000`, so they run without the scratch file.
- Not listed but required: `bell_helper_test.rb` builds a `BellItems::Result` and gains `seat_losses: []`; `active_title_display_test.rb` and `delete_player_test.rb` gain seat cases.

## Plan Change Log

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 26 findings — high 0, medium 3, low 15, false 7, maybe-false 1
- findings:
  - `[low]` `[patch]` (intent) The Verify chain publish → award → feed is never run end to end — the publication test now performs the enqueued job and asserts the seats and exactly one nomination entry.
  - `[medium]` `[patch]` (intent) A player who reaches the one-time allocation screen before the award runs sees no Comité section — `AwardSeatsJob` is now enqueued before the three other season jobs, so it no longer waits behind them on the 3-thread default worker; the remaining window is the job's own second (residual risk).
  - `[false]` `[reject]` (intent) Candidates are restricted to active members — AD-65 reads the candidates through the measures of active members, and an inactive member shows no title anyway (Design Notes).
  - `[false]` `[reject]` (intent) A holder who keeps another seat gets no notice — the notice says "Vous retrouvez votre poste", which is false for someone still seated; the spec's dethroned holder "returns to their grade".
  - `[low]` `[reject]` (intent) The feed entry does not say which seats are vacant — EXPERIENCE.md's copy deck gives the sentence verbatim with no vacancy clause, and the recap says "Poste vacant" per seat; a vacancy sentence needs the author's copy (open item).
  - `[low]` `[reject]` (intent) `SeatRace` is a second, windowed copy of the five measures; tie and floor are the diff's choices — the tie order is AD-65's; the copy was chosen to leave `ServiceMeasures` untouched while a parallel lane builds on it. Merging the two is for the epic's refactor sweep.
  - `[medium]` `[patch]` (edge) Recap read before the award job runs — same root cause and fix as the intent recap-timing finding.
  - `[false]` `[reject]` (edge) A draft season with no `published_at` stores five vacant seats — the only caller is the job, enqueued by `SeasonPublished` after `flip` sets `published_at`.
  - `[false]` `[reject]` (edge) A partial set of seat rows is treated as already awarded — the five rows are inserted in one statement in one transaction; no path writes some of them.
  - `[low]` `[reject]` (edge) The job has no retry and raises on a missing season — same policy as `ComputeDuelStatsJob`; a failed job stays in Solid Queue's failed executions and published seasons are never deleted.
  - `[low]` `[patch]` (edge) The previous Comité keeps its seats after a publication whose award is late or failed — `WornTitle` now reads the seats of the latest published season, as the recap does.
  - `[medium]` `[patch]` (blind) The job is enqueued last, so the allocation screen misses the Comité — same fix as the intent recap-timing finding.
  - `[false]` `[reject]` (blind) Recap names are not profile links and nothing shows the Comité afterwards — EXPERIENCE.md makes CONTINUER the allocation screen's only tab stop, and the spec places the Comité on the recap, the feed entry and each holder's chip.
  - `[low]` `[reject]` (blind) The picker reads "Mon poste : Direction des Archives" and a holder cannot show their post instead — the spec says the seat title replaces the post; the choice reads the title that choice wears.
  - `[false]` `[reject]` (blind) The nomination entry has no unique index — its only writer runs inside an award that has just inserted the season's five rows under the unique (service, season_number) index; a second award inserts nothing and publishes nothing.
  - `[low]` `[reject]` (blind) `SeatRace` needs neither `format` nor `DailyBonusClaim` — it follows `ServiceMeasures`' pattern; no bound value can carry a `%`.
  - `[low]` `[patch]` (blind) French in code: `Game::Comite`, `comite`, the migration comment and test names — renamed to English (`Game::Committee`, `committee`, "Executive Committee", "Management"); locale values unchanged.
  - `[low]` `[reject]` (blind) The nomination kicker reuses `headline.reorganisation` — both entries have the same speaker and kicker, "La Direction"; a rename touches 47.3's copy for no change on screen.
  - `[low]` `[patch]` (blind) The bourse test never sets `committed_delta` or an in-window mint, and no unfinished duel is tested — same fix as the verification-gap mint/duel finding.
  - `[false]` `[reject]` (blind) A new holder gets no bell and a dethroned one is not told which seat — the spec gives only the dethroned holder a private notice, and the copy deck's line names no seat.
  - `[low]` `[reject]` (blind) Wash trading inflates bourse and exchanges — these are the spec's measures, the same as the grades', and the market's alt-account signals watch such pairs; changing them is the author's call.
  - `[low]` `[reject]` (blind) No deploy step seats the season already live, and a failed job alerts nobody — the spec awards seats "at each season publication", so the first Comité comes with the next one; job errors reach the error tracker like every job's (open item).
  - `[low]` `[reject]` (blind) The seat chip copies the back-picker's gold rule, `width: fit-content` does nothing inline, a long title could wrap — two declarations, harmless; gold #f4c542 on the dark panels has ample contrast.
  - `[low]` `[patch]` (verification-gap) The award's upper bound `to: published_at` was never exercised — a new case publishes an hour ago and a later event that would win does not count.
  - `[low]` `[patch]` (verification-gap) In-window mints and unfinished duels were never exercised — the window test now has an in-window mint with `committed_delta` and a lapsed duel ending inside the window.
  - `[maybe-false]` `[defer]` (verification-gap, other) On develop, a version-2 practice duel may carry `practice = false`, so `NOT practice` would count it toward Stratégie — inherited from `ServiceMeasures`; settled by checking whether develop creates version-2 practice duels and how it flags them.

## Design Notes

- Vacant seats are stored as rows with no holder. AD-65 says a vacant seat gets no row and the seat is "its latest row", but then a seat vacant at season n would show season n−1's holder past "until the next publication". A row per service and season keeps both rules: the current Comité is the latest season's rows, and those rows also mark the season as awarded.
- Candidates must be active at publication, because AD-65 reads them through the measures of active members and an inactive member shows no title anyway.
- The feed entry keeps EXPERIENCE.md's sentence; the vacancy is said on the recap's "Poste vacant" rows (the mock's extra "Deux postes restent vacants." is not in the copy deck).

## Verification

**Commands:**
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles-47-7 && rm -f tmp/migrated_schema.rb && RAILS_ENV=test DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w477b SCHEMA=tmp/migrated_schema.rb bin/rails db:drop db:create db:migrate && cp tmp/migrated_schema.rb db/schema.rb` -- expected: the schema diff holds only the two tables, the column and the checks
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles-47-7 && DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w477b PARALLEL_WORKERS=4 bin/rails test` -- expected: green
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles-47-7 && ls test/system | grep -iE "allocation|bell|service_titles"` then run those files with `CHROME_BIN=/usr/bin/chromium DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w477_sys bin/rails test <files>` -- expected: green
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles-47-7 && bundle exec packwerk check && bin/rubocop && bundle exec i18n-tasks missing && script/check_planning_references && script/check_file_sizes && bin/rails zeitwerk:check && npm run format:check && npm run lint:css && npm run test:js` -- expected: all pass

## Auto Run Result

- **Change:** publishing a season enqueues `Game::AwardSeatsJob` first among its jobs. `Game::AwardSeats` ranks each service's candidates with `Game::SeatRace`: active members of grade 3+ in that service, figure counted between the previous publication and this one, ties to the earlier last counted event then the lower player id. It stores the new season's five `game_service_seats` rows (a vacant seat has no holder) and publishes one `Game::SeatsAwarded`. `Game::Handlers::Nominations` writes the Direction's one `nomination` feed entry ("…du Comité de direction pour la saison n.") and a `game_seat_notices` row for each previous holder left with no seat; the bell shows it for 7 days ("Nous vous remercions pour votre contribution exceptionnelle. Vous retrouvez votre poste."). `WornTitle` wears a seat of the latest published season in place of the post (gold chip, `profile-title--seat`), and the allocation screen ends with "Comité de direction, saison n" (holder or "Poste vacant" per service). Account release vacates the player's seats.
- **Files:**
  - Schema: `db/migrate/20261203110000_create_game_service_seats.rb` (two tables, `game_feed_entries.season_number`, nomination checks unvalidated), `20261203110001_validate_game_feed_entries_nominations.rb`, `db/schema.rb`.
  - Domain: new `service_seat.rb`, `seat_notice.rb`, `seat_race.rb`, `committee.rb`, `award_seats.rb`, `seats_awarded.rb`, `award_seats_job.rb`, `handlers/nominations.rb`; changed `season_published.rb`, `feed_entry.rb`, `feed_entries.rb`, `worn_title.rb`, `bell_items.rb`, `season_allocation_recap.rb`, `release_player.rb`.
  - Web: `feed_items.rb`, `feed_helper.rb`, `feeds/_entry.html.erb`, `profile_titles_helper.rb`, `profile-title.css`, `bell_helper.rb`, `season_allocations_helper.rb`, `season_allocations/show.html.erb`, `config/initializers/event_store.rb`, both locales.
  - Tests: new `seat_race_test.rb`, `award_seats_test.rb`; updated `worn_title_test.rb`, `profile_titles_helper_test.rb`, `active_title_display_test.rb`, `bells_controller_test.rb`, `bell_helper_test.rb`, `feeds_controller_test.rb`, `season_allocations_controller_test.rb`, `delete_player_test.rb`, `accounts_controller_test.rb`.
- **Review:** 26 findings (medium 3, low 15, false 7, maybe-false 1). Patched: one medium group (the award job queued behind three season jobs while players reach the one-time recap; now enqueued first) and five low (seats read from the latest published season; English names for the committee code; tests for the award's upper bound, in-window mints and unfinished duels, and the publish → job → seats → one entry chain). Deferred: one (version-2 practice duels on develop, medium unverified). Rejected: the rest, each with its reason in the Review Triage Log.
- **Follow-up review:** `false`. No high was patched and only one medium entry; its fix is a reorder of one enqueue line, and the rest are a one-line SQL change and test additions, all green.
- **Verification:**
  - Schema rebuilt from migrations on a fresh Postgres 18 database is identical to `db/schema.rb`.
  - Full `bin/rails test`: 6966 runs, 0 failures, 0 errors (after the patches).
  - System tests `bell_test.rb`, `service_titles_test.rb`, `me_page_test.rb`: 16 runs, green. No allocation system test exists.
  - packwerk, rubocop, `i18n-tasks missing`, `check_planning_references`, `check_file_sizes`, `zeitwerk:check`, `format:check`, `lint:css` pass; `npm run test:js` 1628 passed.
  - The I/O matrix audit found a passing test for every row.
- **Residual risks and open items for the author:**
  - Migrations renumbered to `20261203110000`/`…01` at the cherry-pick onto feature/brotherhood-titles, after 47.5's `20261203100000`, so they run without the scratch file.
  - A player who opens the allocation screen in the second the award job runs still misses the Comité section (the screen shows once).
  - The feed entry says nothing about vacant seats (the copy deck's sentence is verbatim); the recap says "Poste vacant". The mock's "Deux postes restent vacants." would need the author's copy.
  - The first Comité comes with the next publication; the season live at deploy gets no seats.
  - `SeatRace` repeats the five measures of `ServiceMeasures` with a window; merging them belongs to the refactor sweep.
  - Seats and seat notices are not in the data export.
