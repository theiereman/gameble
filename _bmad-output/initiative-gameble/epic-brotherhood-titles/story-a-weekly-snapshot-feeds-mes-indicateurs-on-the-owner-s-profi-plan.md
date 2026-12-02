---
title: 'A weekly snapshot feeds Mes indicateurs on the owner''s profile'
type: 'feature'
ticket: '6'
created: '2026-12-02'
status: 'built'
baseline_revision: '225be183d6054327c1d215d635f5eaa1bc28225c'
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
deferred: []
---

<intent-contract>

## Intent

**Problem:** A member sees where they stand in each service only through the star (live standings). Nothing stores history, so the owner cannot see how far the next grade is, how fast its threshold moves, or how their position evolved.

**Approach:** A weekly job copies the standings (figure and percentile per active member and service) and the thresholds into snapshot tables by week start. `Game::OwnMetrics.for(player)` reads standings, grades, thresholds and snapshots. The panel "Mes indicateurs" (career track, one gauge per condition of the next grade, nearest mutation, 12-week evolution) renders on the owner's own profile and on Moi, never on another member's.

## Boundaries & Constraints

**Always:**
- Reuse, do not duplicate: `Game::ServiceStar.for(player, player)` for grades, figures, percentiles and the seat; `Game::ServiceStanding`, `Game::ServiceThreshold`, `Game::ServiceGrade`, `Game::Services` (`GRADES`, `FEATS`, `KEYS`), `Game::WeeklyGoal.week_start`, `Game::WornTitle::Post`/`Seat` with `profile_title_text`, `Game::DailyBonusClaim`, `Game::AchievementUnlock`, `Game::FeedEntry` (`kind: "promotion"`) and `Game::PromotionNotice` for promotions.
- Snapshots: `game_service_snapshots` (week_start date, player, service, figure, percentile) and `game_service_threshold_snapshots` (week_start, service, grade, value), same check constraints as the live tables, unique per week (and player, service / service, grade), player FK. `Game::SnapshotServiceStandings` (an `ApplicationOperation`, `call(week_start:)`, idempotent: a second run the same week changes nothing and leaves one row per key; a member no longer in the standings loses that week's rows) copies the live rows and keeps the 13 newest weeks (12 plus the current). `Game::SnapshotStandingsJob` runs it with `Game::WeeklyGoal.week_start(now)`, scheduled `every monday at 2am` in `config/recurring.yml` (development and production), after the 1am grading. `Game::ReleasePlayer` deletes a released player's snapshot rows. Migration expand-only, strong_migrations clean; regenerate `db/schema.rb` as AGENTS.md says.
- `Game::OwnMetrics.for(player, now:)` (a query on the reading role, nothing written) returns nil when the player has no standing (not measured). Else: the focus service (worn service, else the service with the highest percentile, `Services::KEYS` order on ties), its grade (1 when none), whether its seat is held, the next grade (none at 5), and:
  - Conditions of the next grade: the figure (value, threshold of the current grade or none, threshold of the next grade from `ServiceThreshold`, rise = next-grade threshold in the latest threshold snapshot minus the same in the snapshot four weeks before that one, nil unless both exist), the days of service (claims, floors 14/30/90/180 from `Services::GRADES`, fixed so no rise), and at next grade 5 the service's top feat (earned or not, and the date). Each is met or missing n. Grades 2 to 4 have two conditions, grade 5 three.
  - Nearest mutation: the other service, not yet at grade current + 1, whose figure is the closest fraction of its live threshold for grade current + 1 (cap 1, `KEYS` order on ties); nil at grade 5 or when the member has no grade. Carries service, target grade, figure and threshold.
  - Evolution: the player's percentile per service for the latest 12 distinct snapshot weeks (ascending), nil where the player has no row that week; marks for promotions (`FeedEntry` promotion rows and `PromotionNotice` of the player) and top-feat unlocks (`AchievementUnlock` of `Services::FEATS` keys) placed in their week, with service and grade where known; none before the first snapshot.
- Visibility: an `OwnMetricsPolicy` (`show?` true only when the signed-in player is the record, the owner); `Game::OwnMetrics` is loaded only when it allows, by `OwnProfilesController#show` and by `PublicProfilesController#show` for the owner's own token. Friend profile, another's public profile, summary and every other action never load or render it. A GET writes nothing.
- Rendering, all server-side, no `style` attribute, no database id, no markup built in script: the panel is `PanelComponent`-based, kicker headings per `docs/design-system.md`, "Mis à jour cette nuit" / "Updated overnight". Career: an ordered list of the five grades and the seat as a gem track (reached, current, seat), the current post (`profile_title_text`), the grade "n sur 5" and "n condition(s) sur m remplie(s)". Each gauge is an inline SVG with `role="meter"`, `aria-valuemin/max/now`, `aria-valuetext` and a visible text value; it draws the value, the current and next threshold ticks and the threshold's 4-week rise zone, and the card says "En cours, il en manque n" or "Condition remplie", the rise as "▲ n en 4 semaines" (absent without a rise). The evolution is an inline SVG polyline per service (the focus service gold and thicker), a legend, mark glyphs for promotions and feats, an `aria-label` sentence and a text list of the marks with their week; an empty state line before the first snapshot. Geometry comes from a helper, as for the star's radar. Mock: section 5 of `ux-gameble/.working/profile-titles-stats-star.html`; the season-race card is NOT built here.
- Copy in `en.yml` and `fr.yml` (French "vous", tone of `brotherhood-tone.md`, no planning ids, French plural keys with a `zero` form, dynamic keys added by hand); a stylesheet `app/frontend/styles/own-metrics.css` using tokens only, imported by `application.css`, phone layout under 720px.

**Never:**
- The season race for the seat, a stored grade history, a new write on a GET, a second source of standings, a percentile computed per request, planning ids or comments restating code, files over their size limit.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Owner, graded | grade 3 in archives, 3 snapshot weeks | Panel with career at grade 3, 2 condition cards for grade 4, mutation, evolution with 3 points | none |
| Threshold rise | next threshold 100 in the week 4 before the latest snapshot, 140 in the latest | Rise shown "▲ 40 en 4 semaines" | no rise without both snapshots |
| 12 weeks | 14 snapshot weeks stored | Evolution reads the latest 12 | none |
| Another viewer | signed in as someone else, or signed out, on the owner's profile or friend profile | No panel | none |
| Not measured | owner with no standing | Panel shows one "not measured yet" line | none |
| Grade 5 | stored grade 5 | No next conditions, no mutation, "highest grade" line | none |
| No grade | grade 1 everywhere | Focus service with the best percentile, conditions for grade 2, no mutation | none |
| Rerun | job twice the same week | One row per key, older than 13 weeks pruned | none |

</intent-contract>

## Code Map

- `app/domains/game/app/queries/game/service_star.rb` -- reuse its `Row` (grade, figure, percentile, seat_season); `.for(player, player)`.
- `app/domains/game/app/models/game/services.rb` -- `GRADES` (days floors), `FEATS`, `KEYS`.
- `app/domains/game/app/operations/game/compute_service_standings.rb`, `compute_service_thresholds.rb`, `app/domains/game/app/jobs/game/grade_members_job.rb` -- the live rows to copy; the pattern for a non-player `ApplicationOperation`.
- `app/domains/game/app/jobs/game/name_weekly_pioneer_job.rb`, `app/domains/game/app/models/game/weekly_goal.rb` (`week_start`) -- the weekly job pattern. `config/recurring.yml`, `test/config/recurring_grade_members_test.rb` -- schedule and its test.
- `app/domains/game/app/operations/game/release_player.rb`, `test/domains/accounts/delete_player_test.rb` -- deletion cleanup.
- `db/migrate/20261203100000_create_game_service_standings.rb` -- migration style to copy; number new migrations from `20261203120000`.
- `app/domains/game/app/models/game/promotion_notice.rb`, `feed_entry.rb` (`record_promotion`), `achievement_unlock.rb` -- promotion and feat marks.
- `app/controllers/own_profiles_controller.rb`, `app/controllers/public_profiles_controller.rb`, `app/controllers/concerns/profile_loading.rb`, `app/views/public_profiles/_profile.html.erb` (`owned`), `app/views/own_profiles/show.html.erb` -- where metrics load and render; `_profile` takes a new optional `metrics:` local.
- `app/policies/own_profile_policy.rb` -- policy style.
- `app/helpers/service_stars_helper.rb`, `app/views/service_stars/_radar.html.erb`, `app/frontend/styles/service-star.css` -- server SVG geometry helper pattern and styling to imitate; `app/helpers/profile_titles_helper.rb` (`profile_title_text`, seat chip).
- `config/locales/en.yml`, `fr.yml` (`service_stars.*`, `achievements.names.*`, `achievements.conditions.*`, `date.formats`), `config/i18n-tasks.yml`.
- Do not change: the live tables' writers, `GradeMember`, `AwardSeats`, the star.

## Tasks & Acceptance

**Execution:**
- [x] `db/migrate/20261203120000_create_game_service_snapshots.rb`, `db/schema.rb` -- create both tables (expand only), regenerate the schema -- storage
- [x] `app/domains/game/app/models/game/service_snapshot.rb`, `service_threshold_snapshot.rb` -- models
- [x] `app/domains/game/app/operations/game/snapshot_service_standings.rb`, `app/domains/game/app/jobs/game/snapshot_standings_job.rb`, `config/recurring.yml`, `release_player.rb` -- weekly copy, prune, schedule, cleanup
- [x] `app/domains/game/app/queries/game/own_metrics.rb` (split into small collaborators under `Game::OwnMetrics` if near 400 lines), `app/policies/own_metrics_policy.rb` -- the read model and its policy
- [x] `app/controllers/concerns/own_metrics_loading.rb`, `own_profiles_controller.rb`, `public_profiles_controller.rb` -- load for the owner only
- [x] `app/helpers/own_metrics_helper.rb`, `app/views/public_profiles/_metrics*.html.erb`, `_profile.html.erb`, `app/frontend/styles/own-metrics.css`, `application.css` -- the panel
- [x] `config/locales/en.yml`, `fr.yml` -- copy, both locales
- [x] tests: `test/domains/game/snapshot_service_standings_test.rb`, `snapshot_standings_job_test.rb`, `own_metrics_test.rb`, `test/config/recurring_snapshot_standings_test.rb`, `test/helpers/own_metrics_helper_test.rb`, `test/controllers/own_metrics_controller_test.rb`, the delete-player test, `test/system/own_metrics_test.rb` -- every matrix row

**Acceptance Criteria:**
- Given an owner on Moi or on their own profile page, when it loads, then the panel shows and no other viewer, friend profile or public profile of someone else shows it.
- Given two threshold snapshots four weeks apart, when the owner loads the panel, then the rise equals their difference.
- Given more than 12 snapshot weeks, when the owner loads the panel, then the evolution reads exactly the latest 12.
- Given the job runs twice in a week, then rows are not duplicated; weeks beyond the 13th newest are removed.
- Given a GET of any profile, then nothing is written (`ReadOnlyRequestsTest` passes).

## Implementation Notes

- Resumed run: a stopped earlier run left uncommitted draft work on disk (migration `20261203120000_create_game_service_snapshots.rb`, both snapshot models, `Game::SnapshotServiceStandings`, `Game::SnapshotStandingsJob`, `config/recurring.yml`, `release_player.rb`, `db/schema.rb`, three tests). It is unreviewed: read each file against this plan, keep what is right, fix or replace the rest, and build everything else the Tasks list names (the read model, policy, controllers, helper, views, styles, locales, remaining tests).
- Tests: the implementer uses the `_w476b` database for the Ruby suite; the parent session uses `_w476`; the system tests use `_w476_sys`.

## Plan Change Log

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 40 findings — high 0, medium 2, low 23, false 15, maybe-false 0 (six rows patched in five fixes; every other low rejected as negligible)
- findings:
  - Blind hunter
    - `[low]` `[patch]` no `week_start` index on `game_service_snapshots`, so the evolution's distinct-week read and the weekly copy scan the table — index `week_start` added in the migration, schema regenerated.
    - `[false]` `[reject]` `thresholds.fetch` raises KeyError when thresholds are missing — standings are written only after `ComputeServiceThresholds` upserts every service and grade in the same job, so a standing never exists without its thresholds.
    - `[low]` `[reject]` no first snapshot on deploy — the plan specifies the empty state "evolution appears after the first weekly update"; noted for release.
    - `[low]` `[reject]` a missed Monday is never recovered — the plan defines one weekly snapshot, a gap is shown as a gap.
    - `[false]` `[reject]` empty standings wipe the week — empty standings mean no measured member, so deleting the week's rows matches "a member no longer in the standings loses that week's rows".
    - `[low]` `[patch]` `NOT IN` list and one bind per duplicated member id in the delete — replaced by a subquery on `ServiceStanding`.
    - `[low]` `[reject]` single `upsert_all` unbatched — values are inlined, not binds; no failure shown at the member counts of the game.
    - `[low]` `[reject]` retention 13 vs evolution 12 and rise 4 only tied by convention — the plan fixes 13 and a test pins it; no named divergence.
    - `[false]` `[reject]` promotion marks from two sources that may not last — `PromotionNotice` is deleted only on release and the feed rows are the announcement log; plan names both.
    - `[low]` `[reject]` feat card says "in progress, 1 to go" — wording from the plan's met/missing rule.
    - `[low]` `[reject]` glyphs hard-coded in the view — decorative, `aria-hidden`.
    - `[false]` `[reject]` days floor lacks a delimiter — floors are at most 180.
    - `[low]` `[reject]` "top 50% then top 50%" for a single point and percentile 0 read as top 100% — cosmetic.
    - `[low]` `[reject]` overlapping mark glyphs and no-data mark at the top — the text list below carries every mark.
    - `[low]` `[patch]` French feature name in two English test comments — reworded.
    - `[low]` `[reject]` weak id check in the controller test — the check also runs on the owner's small id; the real guard is that no id is rendered by the views, which use tokens.
    - `[false]` `[reject]` Pundit bypassed — `authorize :own_profile` runs in both actions and `verify_authorized` is satisfied; the direct policy call only decides the panel.
    - `[low]` `[reject]` no policy unit test — every visibility row is covered by controller tests.
    - `[low]` `[reject]` two locals encode one state, eight partials, class-name partial lookup, long helper one-liner, `seat_held` BEM modifier, design-system doc not updated, query budget comment — no named harm.
  - Edge case hunter
    - `[low]` `[patch]` delete with duplicated ids as binds — same root cause and fix as the blind hunter's subquery finding.
    - `[false]` `[reject]` empty standings wipe the week — see above.
    - `[false]` `[reject]` a week older than the 13 newest is copied then pruned — the job only runs for the current week.
    - `[low]` `[reject]` rise measured from a stale latest snapshot — the plan defines the rise from the latest snapshot.
    - `[false]` `[reject]` KeyError on the next grade's threshold — see above.
    - `[false]` `[reject]` KeyError in the mutation — see above.
    - `[false]` `[reject]` a mark in a week with no snapshot is dropped — the chart reads only snapshot weeks and the plan says none before the first snapshot; the 1am grading falls in the week of the 2am snapshot.
    - `[low]` `[reject]` no fallback date for a promotion without notice or feed row — the plan names those two sources.
    - `[false]` `[reject]` cron in server time vs UTC week — the application zone is UTC.
    - `[low]` `[reject]` snapshot while the 1am grading is still running — grading takes minutes; a rerun the same week refreshes the rows.
    - `[low]` `[reject]` the feat card has no gauge — the feat is binary and the plan defines it as earned or not with its date.
  - Verification gap
    - `[medium]` `[patch]` the unheld seat step is never asserted — helper test added for `seat_held: false`.
    - `[medium]` `[patch]` the unearned top-feat card is never rendered in a test — controller test added.
    - `[false]` `[reject]` KeyError without thresholds — see above.
    - `[low]` `[reject]` the snapshot operation publishes no event — the sibling `ComputeServiceStandings` writes the same way and the plan does not call for one; flagged to the author.
  - Intent alignment
    - `[false]` `[reject]` no active-member filter — the live standings are the plan's single source.
    - `[false]` `[reject]` the 12 weeks are global — the plan says the latest 12 distinct snapshot weeks.
    - `[false]` `[reject]` focus prefers the worn service over the best percentile — the plan says worn service, else best percentile.
    - `[low]` `[reject]` the Monday label is the start of the week taken — the plan says by week start.
    - `[low]` `[reject]` "3 points" asserted on the series, not on the chart — the 12-point polyline is asserted on the page.
    - `[low]` `[reject]` the query budget was raised from 31 to 35 — the owner's own indicators add reads; commented in the test.

## Design Notes

- Weeks are Monday dates in UTC (`WeeklyGoal.week_start`); the Monday snapshot at 2am carries the standings of the 1am grading.
- Percentile is the position among active members (0 to 99, higher is better); the chart's top is the best position.
- Gauge scale: the larger of the value and the next threshold, plus a margin so the next tick is never at the edge. The rise zone spans from (next threshold minus rise) to the next threshold.

## Verification

**Environment (worktree `/home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles`, work only there; do not commit, fetch, merge, rebase, push or switch branches; never touch the main checkout or other worktrees; never commit `config/*.key`):** every test command runs with `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w476b` and `PARALLEL_WORKERS=4` (create that database first with `RAILS_ENV=test bin/rails db:create db:schema:load`); system tests use `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w476_sys`, `CHROME_BIN=/usr/bin/chromium`, only the files you add or touch, never the whole system suite. Migrations are numbered from `20261203120000` and never past `20261203140000`. To regenerate the schema: `rm -f tmp/migrated_schema.rb`, then `RAILS_ENV=test SCHEMA=tmp/migrated_schema.rb bin/rails db:drop db:create db:migrate` with that DATABASE_URL (use a throwaway database name for it), then `cp tmp/migrated_schema.rb db/schema.rb`. If the rtk hook refuses git, use `/usr/bin/git`.

**Commands:**
- `DATABASE_URL=postgres://postgres:postgres@localhost:5433/<own test db> PARALLEL_WORKERS=4 bin/rails test` -- expected: green
- `bundle exec rubocop`, `bundle exec i18n-tasks missing`, `bundle exec packwerk check`, `bin/rails zeitwerk:check` -- expected: clean
- `npm run format:check`, `npm run lint:css`, `npm run test:js`, `script/check_planning_references`, `script/check_file_sizes` -- expected: clean
- `CHROME_BIN=/usr/bin/chromium bin/rails test test/system/own_metrics_test.rb` -- expected: green

## Auto Run Result

**Summary.** A Monday 2am job (`Game::SnapshotStandingsJob`, after the 1am grading) copies the live standings and thresholds into `game_service_snapshots` and `game_service_threshold_snapshots` by week start, idempotently, keeping the 13 newest weeks. `Game::OwnMetrics.for` reads standings, grades, thresholds and snapshots, and the panel "Mes indicateurs" (career track with the seat, one gauge per condition of the next grade with the threshold's 4-week rise, the nearest mutation, the 12-week evolution with promotion and feat marks) renders on Moi and on the owner's own public page only, through `OwnMetricsPolicy`.

**Files changed.**
- `db/migrate/20261203120000_create_game_service_snapshots.rb`, `db/schema.rb` -- both snapshot tables, check constraints, unique keys, player FK, `week_start` index.
- `app/domains/game/app/models/game/service_snapshot.rb`, `service_threshold_snapshot.rb` -- models.
- `app/domains/game/app/operations/game/snapshot_service_standings.rb`, `jobs/game/snapshot_standings_job.rb`, `config/recurring.yml`, `release_player.rb` -- weekly copy and prune, schedule, deletion cleanup.
- `app/domains/game/app/queries/game/own_metrics.rb` and `own_metrics/{conditions,mutation,evolution}.rb` -- the read model.
- `app/policies/own_metrics_policy.rb`, `app/controllers/concerns/own_metrics_loading.rb`, `own_profiles_controller.rb`, `public_profiles_controller.rb` -- owner-only loading.
- `app/helpers/own_metrics_helper.rb`, `app/views/public_profiles/_metrics*.html.erb`, `_profile.html.erb`, `show.html.erb`, `own_profiles/show.html.erb`, `app/frontend/styles/own-metrics.css`, `application.css` -- the panel, server-rendered SVG.
- `config/locales/en.yml`, `fr.yml` -- copy in both locales, with the French `zero` form.
- Tests: snapshot operation, job, schedule, read model, helper, controller, delete-player, accounts export list, public profile query budget (31 to 35), system test.

**Review (thorough, four lenses).** 40 findings: patches applied 6 rows in 5 fixes (week_start index; subquery in place of an id list in the weekly delete; French name out of two test comments; helper test for the unheld seat step; controller test for the unearned top feat), 0 deferred, the rest rejected with their reasons in the Review Triage Log. Patched by verdict: medium 2 (test gaps), low 4. No high.

**Follow-up review recommendation.** false. The two medium patches added tests only and they pass.

**Verification.** Full `bin/rails test` 7044 runs, 0 failures; `test/system/own_metrics_test.rb` 3 runs and `test/system/me_page_test.rb` 6 runs, 0 failures; rubocop, `i18n-tasks missing`, `packwerk check`, `zeitwerk:check`, `script/check_planning_references`, `script/check_file_sizes`, `npm run format:check`, `npm run lint:css` clean; `npm run test:js` 1628 passed. Schema regenerated from the migration on a fresh database.

**Residual risks.**
- No snapshot exists until the first Monday run after release, so the evolution shows its empty state and the threshold rise needs about five weeks of history; run the operation once after deploy if sooner is wanted.
- `SnapshotServiceStandings` publishes no event, as its sibling `ComputeServiceStandings`; the author may want to settle whether the event rule applies to nightly jobs.
- The panel was verified by tests (sizes, one column on a phone, no `style` attribute), not by eye in a browser.
