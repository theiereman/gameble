---
title: "Grade 5 needs the service's top feat, and the week's first pioneer earns one"
type: 'feature'
ticket: '4'
created: '2026-12-02'
status: 'built'
baseline_revision: '6b9ba36b52ff98ab81531380c489fec59f684e65'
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
deferred: []
---

<intent-contract>

## Intent

**Problem:** The nightly grading caps every grade at 4 (`Game::Services::HIGHEST_AWARDED` and its `shortcut:` comment) because nothing checks a service's top feat, and the Exploration service has no top feat: the achievement "finish a week first on the pioneer ranking" does not exist.

**Approach:** `Game::Services` names each service's top-feat achievement; the measures read which of them a member has unlocked, and grade 5 is earned only with the feat, so the existing `GradeMember` / `MemberGraded` path raises 4 → 5 the night after. Every Monday, like the Flukeometer verdict, a job freezes last week's first player on the pioneer ranking into a stored row, and a metric on those rows grants the new achievement `prospecting_targets_exceeded`.

## Boundaries & Constraints

**Always:**
- Top feats (achievement keys): archives `boosters_5000`, bourse `insider_trading`, exchanges `friends_25`, exploration `prospecting_targets_exceeded`, strategy `de_facto_monopoly`. Duel achievements are never granted (not `offered`), so strategy grade 5 stays unreachable with no extra code.
- A feat counts once its `game_achievement_unlocks` row exists (claimed or not). Grades 2–4 do not need it. Remove `HIGHEST_AWARDED` and the `shortcut:` comment.
- The new achievement: key `prospecting_targets_exceeded`, metric `pioneer_weeks_won`, threshold 1, appended at the end of `Achievements::CATALOGUE` (it is offered). Titles exactly: FR "Objectifs de prospection dépassés", EN "Prospecting Targets Exceeded". Conditions: FR "Finir une semaine en tête du classement des pionniers", EN "Finish a week first on the pioneer ranking". Glyph: existing `flag` (no new pixel art).
- The week's first pioneer is the first row of `PioneerBoard.ranked` over last week (UTC Monday to Monday, `[start - 7 days, start)`), so it keeps the board's filter (players in good standing) and tie-break (count desc, earlier last discovery, then player id).
- Freezing mirrors `PublishWeeklyVerdict` / `PublishWeeklyVerdictJob`: an operation guarded by "not yet named for this week" writes one row of `game_weekly_pioneers` (unique `week_start`) and publishes one `Game::WeeklyPioneerNamed` in its transaction; the job then enqueues `GrantAchievementsJob` for the winner. Scheduled `every monday at 12:05am` in development and production. A second run for the same week writes nothing.
- `pioneer_weeks_won` counts the player's `game_weekly_pioneers` rows. `ReleasePlayer` deletes them; the account-deletion test maps the table to "vos succès" / "your achievements".
- strong_migrations; schema regenerated from migrations. Worktree rules: work only in `/home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles-47-4`; tests with `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w474b` (implementer) and `PARALLEL_WORKERS=4`; never commit, never touch `config/*.key`.

**Never:** the title picker, star, standings, snapshots, metrics panel or seats; a feed entry, bell line or toast copy for the weekly pioneer beyond the ordinary achievement unlock; backfilling past weeks; any change to the duel achievements' withholding.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| p97, no feat | figure ≥ threshold 5, 180 days, feat not unlocked | grade 4 | — |
| Feat earned later | stored 4, feat unlocked, next run | grade 5, one `MemberGraded` with `{service => 5}` | — |
| Feat, low figure | feat unlocked, figure at p90 | grade 4 (feat alone gives nothing) | — |
| Strategy | p97 duels, 180 days | grade 4 (feat never granted) | — |
| Weekly first | A 3 discoveries, B 3 with a later last one, last week | A named, A unlocks the achievement | — |
| Run twice | job runs again the same Monday | one row, one event | operation `Failure(:already_named)`, job ignores |
| Nobody | no discovery last week | no row, no grant | — |
| Banned top | top discoverer banned | next player in good standing named | — |
| This week's finds | discoveries only in the current week | not counted for last week | — |
| Released | winner's account deleted | their rows deleted | — |

</intent-contract>

## Code Map

- `app/domains/game/app/models/game/services.rb` -- add `FEATS` (service → achievement key, frozen, in `KEYS` order); `reaches?` adds "grade 5 needs `measure.feats.include?(service)`"; delete `HIGHEST_AWARDED`, its comment and the `.min` clamp in `earned_grades`.
- `app/domains/game/app/queries/game/service_measures.rb` -- `Measure` gains `feats` (array of service keys whose feat is unlocked); read with one more scalar column in the same SQL (an `ARRAY(SELECT achievement FROM game_achievement_unlocks …)` over the `FEATS` keys, bound safely), mapped back to services in Ruby.
- `app/domains/game/app/jobs/game/grade_members_job.rb` -- unchanged; it already re-grades nightly through `GradeMember`.
- `app/domains/game/app/queries/game/pioneer_board.rb` -- `of_period` gains `:last_week`; do not add it to `PERIODS` (UI choices).
- `app/domains/game/app/operations/game/publish_weekly_verdict.rb`, `jobs/game/publish_weekly_verdict_job.rb` -- the pattern to copy for the operation and job; `WeeklyGoal.week_start(now)` gives this week's UTC Monday.
- `app/domains/game/app/models/game/achievements.rb` -- append the achievement; `app/domains/game/app/queries/game/achievement_progress.rb` -- add `PIONEER_WEEKS_WON_SQL` beside `VERDICTS_WON_SQL` and the `pioneer_weeks_won:` metric entry.
- `app/helpers/achievements_helper.rb` -- `GLYPHS` gains `prospecting_targets_exceeded: "flag"`.
- `app/domains/game/app/operations/game/release_player.rb` -- delete the player's weekly pioneer rows.
- `config/recurring.yml` -- new entry next to `publish_weekly_verdict`, listed in development and production.
- `test/support/service_grades.rb`, `test/domains/game/services_test.rb` (its `measure` helper builds a `Measure`; add `feats:`), `grade_members_job_test.rb`, `service_measures_test.rb`, `pioneer_board_test.rb` (its `discover` helper), `test/controllers/accounts_controller_test.rb`, `test/domains/accounts/delete_player_test.rb`, `test/config/recurring_grade_members_test.rb` (pattern for pinning a schedule).

## Tasks & Acceptance

**Execution:**
- [x] `db/migrate/20261202140000_create_game_weekly_pioneers.rb` -- `game_weekly_pioneers` (`week_start` date not null, unique; `player_id` FK `accounts_players`, indexed; timestamps). Regenerate `db/schema.rb`.
- [x] `app/domains/game/app/models/game/weekly_pioneer.rb`, `events/game/weekly_pioneer_named.rb`, `operations/game/name_weekly_pioneer.rb` (`Game::Operation`, `call(player:, week_start:)`), `jobs/game/name_weekly_pioneer_job.rb`.
- [x] `services.rb`, `service_measures.rb`, `pioneer_board.rb`, `achievements.rb`, `achievement_progress.rb`, `achievements_helper.rb`, `release_player.rb`, `config/recurring.yml` -- as the Code Map says.
- [x] `config/locales/fr.yml`, `config/locales/en.yml` -- `achievements.titles` and `achievements.conditions` entries.
- [ ] Tests: `services_test.rb` (grade 5 with and without the feat; strategy); `service_measures_test.rb` (feats read, other players' and non-feat unlocks ignored); `grade_members_job_test.rb` (p97 without feat stays 4, the next run after the unlock gives 5 and one `MemberGraded`); new `test/domains/game/name_weekly_pioneer_job_test.rb` (matrix rows "Weekly first" to "This week's finds", the grant through `perform_enqueued_jobs(only: Game::GrantAchievementsJob)`); a schedule pin; deletion tests.

**Acceptance Criteria:**
- Given a member at p97 of archives with 180 days of service and no `boosters_5000` unlock, when the nightly job runs, then their archives grade is 4; given they unlock it, when the job runs the next night, then it is 5 and the feed shows their promotion.
- Given two players tied on last week's discoveries, when Monday's job runs (twice), then the one who reached the count first is named once and unlocks "Objectifs de prospection dépassés", shown on their achievements page.

## Implementation Notes

- `game_weekly_pioneers.week_start` stores the Monday of the week won (last week), not the Monday the job runs; the verdict stores the run's Monday.
- The locale key for achievement titles is `achievements.names` (there is no `achievements.titles`).
- Grade 5 is recognised as `GRADES.last` in `Services.reaches?`; no extra constant.
- The job enqueues `GrantAchievementsJob` only when the operation succeeds, so a second run enqueues nothing.
- The schedule pin lives in `name_weekly_pioneer_job_test.rb`.
- Not listed but required: `duel_achievements_test.rb` selected the duel achievements as the catalogue's last ten; it now selects them with `duel?`.
- Review patches (applied by the orchestrating session): the naming is one `insert_all ... unique_by: :week_start`, so a concurrent run gets `Failure(:already_named)` instead of a unique violation; the grant moved from the job to the `Handlers::Achievements` subscription on `WeeklyPioneerNamed` (so it is enqueued after commit from the event, and the job no longer enqueues it; `achievements_test.rb` counts 31 triggers); the job takes `now:`, so a missed Monday can be run again by hand (`Game::NameWeeklyPioneerJob.perform_now(now: <that Monday>)`); `ServiceMeasures` binds the feat list before splicing in the active-members SQL; the migration comment no longer claims a deletion keeps the row.

## Plan Change Log

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 25 findings — high 0, medium 0, low 12, false 6, maybe-false 7
- findings:
  - `[low]` `[patch]` (edge) Two concurrent runs both pass `exists?` and the second raises `RecordNotUnique` — the naming is now one `insert_all` with `unique_by: :week_start`, returning `Failure(:already_named)` when no row is inserted.
  - `[low]` `[patch]` (edge) A missed or failed Monday is never named and cannot be rerun — the job takes `now:` like `GradeMembersJob`; a test runs it with `now:` and no time travel.
  - `[low]` `[patch]` (edge) A crash between the commit and `perform_later` loses the grant for good — the grant now comes from `Handlers::Achievements` subscribed to `WeeklyPioneerNamed`, as every other achievement trigger; the job's own enqueue is gone.
  - `[maybe-false]` `[reject]` (edge) The top player banned between the ranking query and `require_player` leaves the week unnamed — a window of milliseconds at 00:05 on Monday; settling it needs a ban at that instant; low at most, and the fix adds a loop.
  - `[maybe-false]` `[reject]` (edge) A leftover `de_facto_monopoly` unlock from the alpha would open strategy grade 5 — needs 100 duel wins during the rc window when duel achievements were granted; checking production's `game_achievement_unlocks` for that key would settle it; one member's title at worst, so low if true.
  - `[low]` `[reject]` (edge) `game_weekly_pioneers` is not in the data export — the achievement it grants is exported; the grades and promotion notices of this epic were left out on the same reasoning (47.1, 47.3); a new export field and test for a derived row.
  - `[false]` `[reject]` (edge) Lifting the cap promotes every eligible member to 5 in one noisy night after deploy — the epic ships whole in 1.5.0 and its first grading run is retroactive (silent) until the reorganisation entry exists, so grade 5 is granted silently with every other grade.
  - `[low]` `[reject]` (blind) The data export leaves out the weekly pioneer rows — same as the edge export finding.
  - `[low]` `[patch]` (blind) Nothing listens to `WeeklyPioneerNamed`, so only the job grants — same fix as the edge crash finding.
  - `[maybe-false]` `[reject]` (blind) Strategy grade 5 is reachable from a stale unlock row and its test proves nothing — same evidence as the edge strategy finding; the test pins the mechanism (the feat is not offered, so never granted).
  - `[false]` `[reject]` (blind) The week boundary is worked out twice and could drift — both are the UTC Monday (`WeeklyGoal.week_start` and `beginning_of_week(:monday)` on `now.utc`), and the job test pins both the stored `week_start` and the window's two ends.
  - `[low]` `[patch]` (blind) A missed Monday is lost for good — same fix as the edge finding.
  - `[low]` `[patch]` (blind) The duplicate guard is not atomic — same fix as the edge race finding.
  - `[low]` `[patch]` (blind) The window's inclusive start (last Monday 00:00) is untested; the player-id tie-break is untested — a test now names a player whose only discovery is at 2026-11-09 00:00; the player-id tie-break is the board's existing `ROW_NUMBER` order, unchanged here.
  - `[low]` `[patch]` (blind) `sanitize_sql_array` ran over the spliced active-members SQL, where a future `:word` would be misread — the feat list is bound on the constant before the relation is spliced in.
  - `[low]` `[patch]` (blind) The migration comment says a deletion does not reshuffle the row, but deletion removes it — the comment now names only a ban.
  - `[maybe-false]` `[reject]` (verification-gap, other) Strategy grade 5 from a stale `de_facto_monopoly` unlock — same as the edge strategy finding.
  - `[low]` `[reject]` (verification-gap, other) The export leaves out the new rows — same as the edge export finding.
  - `[false]` `[reject]` (intent) Tied players can both show rank 1 while the job picks by row order — the intent says ties are broken "as the pioneer board breaks them", and the job takes the board's own `pioneer_position` order.
  - `[maybe-false]` `[reject]` (intent) Good standing is read at Monday 00:05, not at Sunday midnight — differs only for a ban in those five minutes; the verdict has the same gap; low at most.
  - `[false]` `[reject]` (intent) The pioneer is not announced in the feed like the verdict — the intent asks that the result be frozen like the verdict, and no copy exists for an announcement; the achievement toast is the player's notice.
  - `[maybe-false]` `[reject]` (intent) No test links the pioneer achievement to an exploration grade 5 end to end — the link is `FEATS["exploration"]`, pinned by `services_test.rb`, and the grade-5 path is service-agnostic and tested on archives; low at most.
  - `[false]` `[reject]` (intent) "The night after" is tested as two direct runs — the nightly schedule is pinned by 47.1's `recurring_grade_members_test.rb`; two runs are two nights.
  - `[maybe-false]` `[reject]` (intent) The French and English conditions were not approved by the author — the hitl covers the titles, which are verbatim; the English condition is the spec's; the French condition is ours (open item for the author).
  - `[false]` `[reject]` (intent) Strategy opens at grade 5 once the duels beta offers its achievements — that is the spec's intent ("withheld until the duels beta").

## Design Notes

- The pioneer verdict is stored, not recomputed from discoveries, because "frozen" must survive a later ban or deletion reshuffling a past week; it is a row, not a feed entry, because nothing announces it.
- The feat is read in the measures query, not per member, so the nightly job stays one measures query plus one operation per member.

## Verification

**Commands:**
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles-47-4 && rm -f tmp/migrated_schema.rb && RAILS_ENV=test DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w474b SCHEMA=tmp/migrated_schema.rb bin/rails db:drop db:create db:migrate db:schema:dump && cp tmp/migrated_schema.rb db/schema.rb` -- expected: the schema diff holds only the new table
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles-47-4 && DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w474b PARALLEL_WORKERS=4 bin/rails test` -- expected: green
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles-47-4 && bundle exec packwerk check && bin/rubocop && bundle exec i18n-tasks missing && script/check_planning_references && script/check_file_sizes && bin/rails zeitwerk:check && npm run test:js` -- expected: all pass

## Auto Run Result

- **Change:** `Game::Services::FEATS` names each service's top-feat achievement (archives `boosters_5000`, bourse `insider_trading`, exchanges `friends_25`, exploration `prospecting_targets_exceeded`, strategy `de_facto_monopoly`). `ServiceMeasures` reads the feats a member has unlocked in its one query, and grade 5 needs the service's feat; the grade-4 cap and its `shortcut:` comment are gone. A member at p97 without the feat stays at 4 and is raised to 5 by the existing `GradeMember` / `MemberGraded` path the night after the unlock. Every Monday at 12:05am `Game::NameWeeklyPioneerJob` freezes last week's first player on the pioneer ranking (the board's filter and tie-break) into `game_weekly_pioneers` through `Game::NameWeeklyPioneer`, which publishes `Game::WeeklyPioneerNamed`; the achievements handler then grants "Objectifs de prospection dépassés" / "Prospecting Targets Exceeded" through the `pioneer_weeks_won` metric.
- **Files:**
  - `db/migrate/20261202140000_create_game_weekly_pioneers.rb`, `db/schema.rb` -- the frozen weekly pioneers table.
  - `weekly_pioneer.rb`, `weekly_pioneer_named.rb`, `name_weekly_pioneer.rb`, `name_weekly_pioneer_job.rb` -- model, event, operation, Monday job.
  - `services.rb` (feats, grade 5 rule), `service_measures.rb` (feats read), `pioneer_board.rb` (`:last_week`), `achievements.rb` + `achievement_progress.rb` (achievement and metric), `handlers/achievements.rb` (grant trigger), `achievements_helper.rb` (glyph), `release_player.rb` (rows deleted), `config/recurring.yml`, both locales.
  - Tests: new `name_weekly_pioneer_job_test.rb`; updated `services_test.rb`, `service_measures_test.rb`, `grade_members_job_test.rb`, `achievements_test.rb`, `duel_achievements_test.rb`, `delete_player_test.rb`, `accounts_controller_test.rb`.
- **Review:** 25 findings (0 high, 0 medium, 12 low, 6 false, 7 maybe-false). Patched 7 low root causes: atomic naming, grant from the event, `now:` for a rerun, a test of the window's start, feat binding, migration comment (plus their duplicates). Nothing deferred. Rejected: the data export of weekly pioneer rows (as grades and notices in 47.1/47.3), a stale `de_facto_monopoly` unlock (unverified, low), a ban in the job's milliseconds or between Sunday midnight and 00:05, no feed announcement (none asked, no copy), and the remaining false readings, each with its reason in the triage log.
- **Follow-up review:** `false`. Only low entries were patched, each pinned by a passing test.
- **Verification:** full `bin/rails test` after the patches: 6947 runs, 0 failures, 0 errors. The schema rebuilt from the migrations on a fresh database matches `db/schema.rb`. packwerk, rubocop, `i18n-tasks missing`, `check_planning_references`, `check_file_sizes` and `zeitwerk:check` pass. `npm run test:js`: 1628 passed, but vitest exits 1 on one unhandled timer error in `annonce_controller.test.ts` (`annonce.ts:67`), present before this change, which touches no frontend file. Matrix audit: every row has a passing test (`services_test.rb`, `grade_members_job_test.rb`, `name_weekly_pioneer_job_test.rb`, `delete_player_test.rb`).
- **Residual risks and open items for the author:**
  - The conditions are ours: FR "Finir une semaine en tête du classement des pionniers", EN "Finish a week first on the pioneer ranking" (the English is the spec's wording); the titles are the approved ones.
  - Past weeks are not backfilled: the first pioneer named is the week before the first Monday after deploy.
  - Strategy grade 5 stays unreachable only while no `de_facto_monopoly` unlock exists; one granted during the rc window (100 duel wins) would open it.
  - The weekly pioneer rows are not in the data export (the achievement is).
  - The `annonce_controller.test.ts` unhandled timer error makes `npm run test:js` exit 1, before and after this change.
