---
title: 'The nightly job grades every member and the public profile shows the post'
type: 'feature'
ticket: '1'
created: '2026-12-02'
status: 'built'
baseline_revision: '64be56a210f5c5be2f30e9acbfb0e709781f51d1'
route: 'full'
route_source: 'auto'
review: 'thorough'
review_source: 'pinned'
lenses_ran: [blind-hunter, edge-case-hunter, verification-gap, intent-alignment]
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/AGENTS.md'
warnings: [oversized]
deferred:
  - summary: >-
      The nightly job is scheduled in production before the retroactive first run exists.
    evidence: |-
      config/recurring.yml runs Game::GradeMembersJob nightly in production, but the job takes no retroactive: flag. If a release is cut from develop before the promotions story lands, every member is graded by an ordinary run, and that story's "first run grades silently and announces the reorganisation once" has no first run left. Settled by the release plan (the epic targets 1.5.0) or by the promotions story adding the flag and a first-run marker.
    location: >-
      config/recurring.yml, app/domains/game/app/jobs/game/grade_members_job.rb
    severity: medium (unverified)
    settled: >-
      2026-12-02, by the promotions story: the job stays retroactive (silent) until the Direction's reorganisation feed entry exists, posts that entry once after a first run that graded every member, and the deploy's entrypoint runs that first run (game:grade_members_first_run) before the server starts.
---

<intent-contract>

## Intent

**Problem:** Profile titles are per-set ranks that nearly every player holds; the Brotherhood wants job titles earned per service. Nothing measures the five services, stores grades, or shows a post.

**Approach:** One query reads each active member's five service figures and days of service; a nightly job stores each service's floating thresholds (p50/p75/p90/p97 of active members) and raises each member's stored grade per service, never lowering it, and records the worn service; the public profile shows the worn post's job title.

## Boundaries & Constraints

**Always:**
- Services, in this order: `archives` (rows of `game_set_tiers` with tier `complete`), `bourse` (sum of `ABS(available_delta + committed_delta)` of `game_market_ledger_entries` of kind `sale`, `purchase`, `mint`), `exchanges` (`game_trades` `accepted` where the member is `low_player_id` or `high_player_id`), `exploration` (`game_first_discoveries` rows), `strategy` (`game_duel_seats` of the member in `game_duels` with state `finished` and not `practice`). Days of service: count of the member's `game_daily_bonus_claims`.
- Active member: not banned, not deleted, `bot_of_id` null, and a claim whose `day` is within the last 30 days (today UTC included). Thresholds are taken among active members only, zeros included, as `percentile_disc` (sorted figures, index `ceil(p × n) − 1`), and stored as at least 1 so a zero figure never earns a grade.
- Grade g (2–5) needs figure ≥ threshold(service, g) and days of service ≥ 14 / 30 / 90 / 180. Grade 5 also needs the service's top feat, not checked yet: no grade above 4 is ever written (one `shortcut:` comment in code).
- A stored grade only rises (upsert keeping `GREATEST`). Grade 1 is the absence of a row.
- Worn service: the service of the highest stored grade; the current one is kept on a tie and replaced only by a strictly higher grade; first pick among equals follows the service order.
- Writes only through operations; one `Game::MemberGraded` event (player id and the raised `{service => grade}`) per member with a raise, none otherwise.
- Job titles are locale keys `titles.<service>.<grade>` in both `fr.yml` and `en.yml`; text is never stored. French and English job titles are in `_bmad-output/initiative-gameble/spec-gameble/brotherhood-titles.md` (Services table and English titles table).
- Worktree rules: work only in `/home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles`; every test command uses `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w471` and `PARALLEL_WORKERS=4`, system tests also `CHROME_BIN=/usr/bin/chromium`; run only the system test files this story adds or touches; never commit, never touch `config/*.key`.

**Never:** feed entries, bell notices, the retroactive first run or the announcement; top feats or the new achievement; seats; standings, snapshots, the star or metrics; `title_display`, the picker, staff titles, or titles in the feed, trades, friend profile, settings or Moi; dropping the set-tier title columns; the measures' time window.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Graded | active member, figure at p50 of a service, 14 claim days | grade 2 stored, worn service set, one `MemberGraded` | — |
| Floor not met | figure at p90, 20 claim days | grade 3 at most (30-day floor fails for 4) | — |
| Zero activity | service where every active figure is 0 | threshold stored as 1; nobody graded in it | — |
| Thresholds rise | member at grade 3, next run's thresholds put them at 2 | grade stays 3, no event | — |
| Tie | worn `archives` 3, `exchanges` reaches 3 | worn stays `archives`; `exchanges` 4 later replaces it | — |
| Excluded | banned, deleted, bot, or no claim in 30 days | not measured, not counted in percentiles, not graded | — |
| Inactive with grade | grade 3 stored, last claim 31 days ago | profile shows no title; grade row kept | — |
| Grade 1 | no grade row | profile shows no title | — |
| Grade 5 reach | figure at p97, 180 days | grade 4 stored | — |
| One member fails | an exception while grading one member | reported to `Rails.error`, the others still graded | report, continue |

</intent-contract>

## Code Map

- `app/domains/game/app/models/game/daily_bonus_claim.rb` -- add the active-member scope (claims of the last 30 days) shared by the measures and the title query.
- `app/domains/game/app/queries/game/duel_measures.rb` -- pattern: one SQL string, `Accounts::Player` scope inlined with `to_sql`, `select_all(...).cast_values`.
- `app/domains/game/app/queries/game/achievement_progress.rb` -- existing per-player SQL for sets completed, trades, first discoveries (reference only, do not change).
- `app/domains/game/app/operations/game/operation.rb` -- `Game::Operation` (requires `player:` keyword), `require_player`, `lock_bank`, `stream_name`. Non-player operations subclass `ApplicationOperation` like `market/refresh_alt_signals.rb` (delete_all + insert_all! in one transaction).
- `app/domains/game/app/jobs/game/backfill_achievements_job.rb` -- pattern: rescue per player and `Rails.error.report(error, context: { player_id: })`.
- `app/domains/game/app/operations/game/choose_profile_title.rb` -- pattern for writing `game_player_states` (insert unique_by player, then update_all).
- `app/domains/game/app/operations/game/release_player.rb` -- add the deletion of the account's grade rows beside `DailyBonusClaim`.
- `app/controllers/public_profiles_controller.rb` -- `show` and `summary` set `@owner_title` from `Game::ActiveProfileTitle`; switch both to the worn title.
- `app/helpers/profile_titles_helper.rb` -- `profile_title_text` / `active_title_tag` render the chip (`span.profile-title`); teach `profile_title_text` the post (`t("titles.#{service}.#{grade}")`). Own profile, feed, trades and settings keep set titles.
- `config/recurring.yml` -- add the job in `development` and `production`, after `reconcile_wallets` (00:10) and `refresh_alt_signals` (00:40): `every day at 1am`.
- `test/controllers/active_title_display_test.rb` -- its first two tests assert set titles on the public profile; rewrite them for the post. `test/controllers/own_profiles_controller_test.rb` "a visitor of the owner's profile sees the same name, title…" compares the band title; drop the title from that comparison (the owner's band keeps the set title until titles are switched everywhere).
- `test/support/game_packs.rb` -- `create_pack` gives a pack id for claim rows (claims need a `pack_id`; one pack can back many claims).

## Tasks & Acceptance

**Execution:**
- [ ] `db/migrate/<ts>_create_game_service_grades.rb` -- create `game_service_thresholds` (service, grade smallint, value bigint, computed_on date, timestamps; unique service+grade; checks: service in the five, grade 2–5, value ≥ 1) and `game_service_grades` (player_id FK accounts_players, service, grade smallint, timestamps; unique player+service; checks service, grade 2–5); add `worn_service` string to `game_player_states` with its service check `validate: false`.
- [ ] `db/migrate/<ts+1>_validate_game_player_states_worn_service.rb` -- validate that check. Regenerate `db/schema.rb` from migrations (Verification).
- [ ] `app/domains/game/app/models/game/services.rb` -- `Game::Services`: service keys in order, grade table (percentile, days), `thresholds(figures_by_service)` and `earned_grades(measure, thresholds)` as pure functions.
- [ ] `app/domains/game/app/queries/game/service_measures.rb` -- `Game::ServiceMeasures.call(now:)`: one SQL query; returns `Measure(player_id, figures: {service => Integer}, days_of_service)` per active member.
- [ ] `app/domains/game/app/models/game/service_threshold.rb`, `service_grade.rb` -- models.
- [ ] `app/domains/game/app/operations/game/compute_service_thresholds.rb` -- `ApplicationOperation`; replaces the thresholds rows from measures in one transaction; returns the thresholds hash.
- [ ] `app/domains/game/app/operations/game/grade_member.rb` + `app/domains/game/app/events/game/member_graded.rb` -- `Game::GradeMember#call(player:, grades:)`: require player, transaction, bank lock, raise grades, set worn service, publish `MemberGraded`; returns the raised hash.
- [ ] `app/domains/game/app/jobs/game/grade_members_job.rb` -- `perform(now: Time.current)`: measures once, thresholds once, then one `GradeMember` per measured member (players loaded in one query), per-member rescue and report.
- [ ] `app/domains/game/app/queries/game/worn_title.rb` -- `Game::WornTitle.for_players(players, now:)` → `{player_id => Post(service, grade)}` and `call(player)`; only active members with a worn service and its grade row.
- [ ] `app/controllers/public_profiles_controller.rb`, `app/helpers/profile_titles_helper.rb` -- show the post on the public profile and its summary card.
- [ ] `config/locales/fr.yml`, `config/locales/en.yml` -- `titles.<service>.2..5` (French and English tables of the spec companion).
- [ ] `config/recurring.yml`, `app/domains/game/app/operations/game/release_player.rb` -- schedule; delete grade rows on release.
- [ ] Tests: `test/domains/game/services_test.rb` (percentile, floor, zero, grade-5 cap), `test/domains/game/service_measures_test.rb` (each measure, exclusions, activity window), `test/domains/game/grade_members_job_test.rb` (matrix rows: graded, rising thresholds keep grade, tie, event once, failure isolation), `test/domains/game/worn_title_test.rb` (inactive, grade 1), controller tests updated, `test/system/service_titles_test.rb` (a visitor reads "Archiviste junior" on a French public profile after the job runs).

**Acceptance Criteria:**
- Given a member graded 2 in archives by the job, when anyone opens their public profile in French, then the band's title chip reads "Archiviste junior", and in English "Junior Archivist".
- Given the job has run, when it runs again with no new activity, then no grade row changes and no `MemberGraded` is published.

## Implementation Notes

- Built through the implementing subagent; files: two migrations and `db/schema.rb`; `Game::Services`, `ServiceMeasures`, `ComputeServiceThresholds`, `GradeMember`, `MemberGraded`, `GradeMembersJob`, `WornTitle`, `ServiceGrade`, `ServiceThreshold`; `DailyBonusClaim.of_active_members`; `ReleasePlayer` deletes grades; public profile `show` and `summary`; helper; `titles.*` in both locales (English from the spec companion's English table); `config/recurring.yml` at 1am.
- Not listed but required: `accounts_controller_test.rb` maps the new player-keyed table to the existing delete-dialog phrase "your profile and its link"; `public_profiles_controller_test.rb` query counts drop by one (the worn post costs one query, the set title two); `delete_player_test.rb` checks grades go with the account.
- Matrix row "Floor not met" reads "grade 3 at most"; with 20 days the 30-day floor of grade 3 also fails, so the code gives 2, which the row's "at most 3" admits (`services_test.rb`).

## Plan Change Log

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 21 findings — high 0, medium 3, low 9, false 6, maybe-false 3
- findings:
  - `[maybe-false]` `[defer]` (blind) The production schedule runs the job before the retroactive first run exists, so a release cut before the promotions story would grade everyone with no silent first run to announce — true only if develop ships before the epic does (planned for 1.5.0); medium if true. Settled by the release plan, or by the promotions story giving the job its `retroactive:` first run.
  - `[false]` `[reject]` (blind) Standings are not stored and the stored thresholds are read by nothing — no code in this change or before it reads standings or thresholds; the star and metrics stories add both readers, and the ticket asks only that thresholds be stored.
  - `[low]` `[reject]` (blind) The owner and a visitor see different titles, and the parity test dropped the title — real and stated in Design Notes; it lasts until the next story puts the post everywhere. An assertion of the temporary difference would only be deleted by that story.
  - `[low]` `[patch]` (blind) The exchanges count filtered on unindexed `low_player_id`/`high_player_id` — now filters `proposer_id`/`recipient_id` (indexed with status).
  - `[low]` `[reject]` (blind) The data export leaves out grades and `worn_service` — grades are derived from claims, tiers, trades and discoveries the export already carries, and the post is public; adding them means a new export section and its test for little gain to the player. Worth adding when the post replaces set titles everywhere.
  - `[low]` `[reject]` (blind) The deletion copy does not name grades — the post is part of the public profile that phrase covers; new copy would need the author's wording for one derived row.
  - `[false]` `[reject]` (blind) `ComputeServiceThresholds` publishes no event — the house's nightly global rewrites (`Market::RefreshAltSignals`, `Market::RefreshEditionPrices`) publish none either; the rule limits an operation to one event, and nothing listens for thresholds.
  - `[low]` `[patch]` (blind) The inactive-member profile test passed even if nobody was graded — it now asserts the grade row exists before the GET.
  - `[low]` `[patch]` (blind) The job took the bank lock for members who earned nothing — they are skipped.
  - `[false]` `[reject]` (blind) The helper branches on the title's class — the branch goes with the set-title branch when per-set titles are retired; a key method now would add a public surface for one caller.
  - `[low]` `[patch]` (edge) Two overlapping runs fail on the unique (service, grade) index — thresholds are now written with one `upsert_all` on (service, grade).
  - `[low]` `[reject]` (edge) A member banned or deleted during the run is graded, or reported — the window is the job's own seconds once a night; a ban hides the profile anyway and a deleted account's report is the operation's correct failure.
  - `[medium]` `[patch]` (verification-gap) Trade status and duel state filters were not pinned — the measures test adds an open trade and an active duel seat that do not count.
  - `[medium]` `[patch]` (verification-gap) The nightly schedule was not pinned — `test/config/recurring_grade_members_test.rb` pins it in development and production.
  - `[low]` `[reject]` (verification-gap, other) The export leaves out grades — same as the blind export finding.
  - `[false]` `[reject]` (intent) The post replaces the set title only on the public profile (reading B2) — this is the ticket's surface; the next story owns the other surfaces, so no divergence from this ticket.
  - `[maybe-false]` `[reject]` (intent) Job tests grade only archives; the other services are pinned at the measures layer — each measure is asserted in `service_measures_test.rb` and grading is service-agnostic in `Services`; a per-service job test would be low at most.
  - `[medium]` `[patch]` (intent) No test raised a threshold between two runs — a new job test raises the archives threshold to 5 between runs and asserts the grade and its single event stay.
  - `[low]` `[patch]` (intent) No profile test showed an active grade-1 member — Alice now claims a recent day before the job and shows no title.
  - `[false]` `[reject]` (intent) Thresholds are written and never read back — same as the blind standings finding.
  - `[maybe-false]` `[reject]` (intent) Grade 5 is capped for every service, though the spec withholds only Stratégie — every grade 5 needs its top feat, which this ticket excludes; the cap is the declared shortcut, low at most if wrong.

## Design Notes

- Thresholds clamp to 1 because `percentile_disc` of a service nobody practises is 0 (no duels yet in production): without it every member with 14 days would be a junior strategist. Open item for the author.
- Grades are computed in Ruby from the one measures query (dozens of members today); the operation receives earned grades and only compares and raises under the bank lock.
- The post appears only on the public profile in this story; the owner's own band, the feed and trades still show set titles. That mixed state is transitional and ends with the next story.

## Verification

**Commands:**
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && RAILS_ENV=test DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w471 SCHEMA=tmp/migrated_schema.rb bin/rails db:drop db:create db:migrate db:schema:dump && cp tmp/migrated_schema.rb db/schema.rb` -- expected: schema diff holds only the new tables, column and check
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w471 PARALLEL_WORKERS=4 bin/rails test` -- expected: green
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && CHROME_BIN=/usr/bin/chromium DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w471 bin/rails test test/system/service_titles_test.rb` -- expected: green
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && bundle exec packwerk check && bin/rubocop && bundle exec i18n-tasks missing && script/check_planning_references && script/check_file_sizes && bin/rails zeitwerk:check && npm run test:js` -- expected: all pass

## Auto Run Result

- **Change:** `Game::ServiceMeasures` reads five service figures and days of service per active member. `Game::GradeMembersJob` runs nightly at 1am: `Game::ComputeServiceThresholds` stores p50/p75/p90/p97 per service (at least 1) in `game_service_thresholds`, then `Game::GradeMember` raises `game_service_grades` (never lowering them, capped at 4 until top feats), sets `game_player_states.worn_service` and publishes `Game::MemberGraded`. `Game::WornTitle` gives the public profile and its summary card the post's job title (`titles.<service>.<grade>`, French and English from the spec companion).
- **Files:** migrations `20261202120000_create_game_service_grades.rb`, `20261202120001_validate_game_player_states_worn_service.rb`, and `db/schema.rb`; the domain files `services.rb`, `service_grade.rb`, `service_threshold.rb`, `service_measures.rb`, `worn_title.rb`, `compute_service_thresholds.rb`, `grade_member.rb`, `member_graded.rb`, `grade_members_job.rb`; `daily_bonus_claim.rb` (active-member scope); `release_player.rb` (deletes grades); `public_profiles_controller.rb` and `profile_titles_helper.rb`; both locales; `config/recurring.yml`. Tests: new `services_test.rb`, `service_measures_test.rb`, `grade_members_job_test.rb`, `worn_title_test.rb`, `recurring_grade_members_test.rb`, `test/system/service_titles_test.rb`, `test/support/service_grades.rb`; updated `active_title_display_test.rb`, `own_profiles_controller_test.rb`, `public_profiles_controller_test.rb` (query counts down by one), `accounts_controller_test.rb`, `delete_player_test.rb`.
- **Review:** 21 findings. 8 patched (3 medium, 5 low), 1 deferred (production schedule before the retroactive first run, medium unverified), 12 rejected; each is in the Review Triage Log with its reason.
- **Follow-up review:** `false`. The three medium patches were missing tests (trade and duel filters, the schedule, a threshold rising between runs). All of them now run and pass, so no risk is left unverified.
- **Verification:** `bin/rails test` gave 6920 runs, 0 failures. `test/system/service_titles_test.rb` is green. packwerk, rubocop, `i18n-tasks missing`, `check_planning_references`, `check_file_sizes`, `check_markup_apis`, brakeman and `zeitwerk:check` all pass. `npm run test:js` gave 1628 passed. The schema rebuilt from migrations matches `db/schema.rb`.
- **Residual risks and open items for the author:**
  - Thresholds are clamped to 1, so a service nobody practises grades no one. With today's few members, one completed set and 14 days make a Junior Archivist.
  - Until the next story, the owner's Moi band, the feed, trades and the friend profile still show set titles, while visitors of the public profile see the post.
  - Grades and `worn_service` are not in the data export.
  - The English job titles come from the spec companion's English table (author, 2026-11-23), so they are not provisional.
