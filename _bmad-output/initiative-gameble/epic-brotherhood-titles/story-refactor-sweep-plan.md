---
title: 'Refactor sweep'
type: 'refactor'
ticket: '9'
created: '2026-12-02'
status: 'built'
baseline_revision: '19fba6d7a9e82e8658ad0b4d81ad72a0cce75c1c'
route: 'full'
route_source: 'auto'
review: 'thorough'
review_source: 'pinned'
lenses_ran: [blind-hunter, edge-case-hunter, verification-gap, intent-alignment]
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '/home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles/AGENTS.md'
  - '/home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles/docs/design-system.md'
  - '/home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles/_bmad-output/initiative-gameble/spec-gameble/brotherhood-titles.md'
warnings: []
deferred:
  - summary: >-
      The path configuration copies bundled in the native apps are not compared to the served ones by any test.
    evidence: |-
      The hotwire native test reads only public/configurations; the four files carry the same rule today.
    location: >-
      test/controllers/hotwire_native_test.rb
    severity: low
---

<intent-contract>

## Intent

**Problem:** The cross-epic review of the Brotherhood titles tickets 47.1 to 47.8 found time-coupled tests, a wrong focus service in "Mes indicateurs", duplicated service measures, gaps on native apps, dormant and banned members, a first-run flood risk and copy, accessibility and comment defects; the author also settled four decisions (D1 to D4) on 2026-12-02.

**Approach:** One cleanup sweep that applies D1 to D4 and fixes F1 to F16 below, each with a test unless it is pure copy or CSS, and nothing beyond this list.

## Boundaries & Constraints

**Always:** Follow AGENTS.md: writes only through operations returning Success or Failure(:code), one event per operation inside its transaction, jobs enqueued after commit, GET never writes, tokens never ids, a Pundit policy per action, every string in `en.yml` and `fr.yml` (French plurals with `zero`; dynamic `errors.<domain>.<code>` keys added by hand), packwerk dependencies, no planning ids (AD-n, CAP-n, R-n, story n.n, epic n, DESIGN.md, EXPERIENCE.md) anywhere in code, tests, config or migrations, no `style` attribute in server HTML, files within 400 lines (Ruby, TypeScript) and 500 (CSS), repo text in English except `config/locales/fr.yml`, strong_migrations expand/contract. Comments only for an external constraint, in one line; leave existing `shortcut:` comments. Follow the spec's wording (`brotherhood-titles.md`) where it has one. Work only in the worktree `/home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles` (branch `feature/brotherhood-titles`): use absolute paths or `cd` into it in every command; never touch the main checkout or another worktree; never commit `config/*.key`; no fetch, merge, rebase, push or PR; the implementer does not commit (the parent does). Test time coupling: every test touched must be time-independent (`travel_to` a fixed instant around the test, or derive every claim date from the same instant the code reads); reason explicitly about `Time.current` and `day_of` in each test touched.

**Never:** Out of scope: adding the new tables to the data export; moving the promotion marks of the evolution chart by one week; the radar label size; adding events or advisory locks to the Compute* or Snapshot operations; dropping the `active_title_*` columns; anything not listed below.

### Author decisions (settled; implement as stated)

- D1. A member's very first grading is silent whatever the day: a member with no stored grade row yet is graded with `retroactive: true` (no feed entry, no bell notice), so a veteran returning after the first run floods nothing. Never post the reorganisation announcement when no member has been graded at all (empty active set): require at least one graded member as well as everyone graded.
- D2. Minimum cohort: when fewer than 20 members are active, the nightly job grades nobody and leaves the previous thresholds and standings untouched (one named constant). It logs and reports nothing noisy: a normal quiet-period path.
- D3. A member whose profile is not visible to the viewer (`Game::Visibility.visible?`, as `Game::FortuneBoard` does) appears nameless in the seat race of "Mes indicateurs" and in the Committee on the season recap (use the existing nameless label); the number and rank still show.
- D4. Backfill the pioneer achievement: an idempotent operation names the first of the pioneer ranking for every past week from the first-discoveries history (same ranking rule, good-standing filter and tie-break as `NameWeeklyPioneer`/`PioneerBoard`), granting the achievement through the existing event path; it runs once at deploy like the first-run grading step (a rake task among `bin/docker-entrypoint`'s data steps; update `RELEASING.md` and `test/config/docker_entrypoint_test.rb`). It must not fail a boot; weeks already named are skipped.

### Findings to fix

- F1 [high, tests]. `test/domains/game/own_metrics_test.rb` uses a fixed `NOW` of 2026-12-09 while `wear_post` claims on the real day: from 2026-12-10 UTC the race tests fail and the guard "the race shown is what the award seats at that same instant" breaks. Make the tests time-independent (travel_to NOW around them, or claim on `day_of(NOW)`); check the other new tests for the same coupling.
- F2 [medium, tests]. `test/domains/game/award_seats_test.rb` fails every day between 00:00 and 01:00 UTC (season published `1.hour.ago`, candidate claims on today's day). Make it time-independent.
- F3 [medium]. "Mes indicateurs" picks its focus service from the displayed title, so it is the highest-percentile row when the member chose "No title", wears the staff title, or is dormant. Carry the stored worn service (`game_player_states.worn_service`) into the star and own metrics separately from the displayed title; tests for `title_display: none`, a staff title and a lapsed daily bonus.
- F4 [low-medium]. The native apps' path configuration lacks the star route: add `^/(en|fr)/brothers/[^/]+/services` to the sheet (`hotwire://fragment/gameble/sheet`) patterns in `public/configurations/android_v1.json`, `public/configurations/ios_v1.json`, `mobile/ios/Gameble/path-configuration.json`, `mobile/android/app/src/main/assets/json/path-configuration.json`; a test if configs have one.
- F5 [low-medium]. A frame request for an unavailable star shows Turbo's "Content missing": for a turbo-frame request, render the unavailable text inside `turbo_frame_tag "service-star"` with no layout; test it.
- F6 [low-medium]. A dormant member's panel never says the post is suspended and the race says "nothing counted" for the wrong reason: show the existing suspension line (`dormant_post`) in the panel's career area and a dormant-specific race message (both locales).
- F7 [low-medium]. At 320px `.own-metrics__racer-figure` is `nowrap` and overflows or crushes the name for long bourse figures: allow it to wrap or move it under the name on phones; add a retrying system-test check at 320px with a long bourse figure (restore the window size after).
- F8 [low]. A banned or deleted seat holder reads "Poste vacant" on the allocation screen (`Committee` `player: nil`): the seat is held, not vacant; show it as held by an unavailable (nameless) member.
- F9 [low]. The seat title disappears if `AwardSeatsJob` is late or fails: `WornTitle::CURRENT_SEAT` reads the max published season number; fall back to the latest season that has seat rows (same for `ServiceStar.current_seats`), and give `AwardSeatsJob` a retry for transient errors (ignore `:already_awarded`).
- F10 [low]. `NameWeeklyPioneer` returns `Failure(:player_required)` for a winner banned at naming time, so that week gets no pioneer: take the next eligible member of that week's ranking (`NameWeeklyPioneerJob`).
- F11 [perf]. `SeatRace` computes all five services on every owner GET and `OwnMetrics::Race` keeps one: add a `service:` filter applied inside each branch of the query; the all-services call stays for the award. Keep one test proving the filtered result equals the matching entry of the full result.
- F12 [duplication]. The five measures are written twice (`ServiceMeasures` and `SeatRace`) with drifts (`available_delta + committed_delta <> 0` only in one), and `SEATED_GRADE = 3` duplicates `Handlers::Promotions::ANNOUNCED_GRADE`. Prefer one shared definition of each measure with an optional window; if merging is not clean, at least extract the shared SQL fragments, unify the constants, and add a parity test that fails when the two diverge on the same fixture.
- F13 [low, a11y/copy]. Give `.own-metrics__status::before` an empty alt (`content: "◌" / ""`); wrap the "▲" of `own_metrics.rise` in an `aria-hidden` span. The chip's French accessible name `service_stars.open` ("…voir les services de {name}") is ungrammatical before a vowel-initial name: rephrase to avoid "de"+name. French: "Direction des échanges"/"Responsable des échanges" lowercase vs "Échanges" elsewhere (align with the spec's casing in `brotherhood-titles.md`); the plain space before the colon in `personalizations.show.profile_title.post` (use the narrow no-break space like the new keys); "Vous êtes seul en course." is gendered (rephrase neutrally).
- F14 [low]. Remove comments that restate code instead of an external constraint: the headers of the new migrations, the class docs in `test/support/service_grades.rb`, `test/support/active_titles.rb`, `test/system/own_metrics_test.rb`, `test/controllers/service_stars_controller_test.rb`, the comment in `config/initializers/event_store.rb`, the `config/recurring.yml` entries for `grade_members` and `snapshot_standings`; keep a one-line comment only for a real external constraint (a migration number, a Postgres limit); leave any `shortcut:` comments.
- F15 [low, tests]. `test/system/own_metrics_test.rb` reads layout with one-shot `evaluate_script` after `visit`: use retrying matchers or `eventually`; `test/system/service_titles_test.rb` recomputes `100 - percentile` as the helper does: compare to a literal expected value.
- F16 [only if trivial]. The boot-time first-run rake task (`game:grade_members_first_run`) aborts loudly (non-zero exit, clear message) when grading did not complete for everyone, so the deploy fails instead of silently repeating each boot; the quiet-cohort path of D2 is not a failure; and never make an ordinary boot fail on a transient error in the pioneer backfill (D4).

</intent-contract>

## Code Map

- `app/domains/game/app/jobs/game/grade_members_job.rb`, `operations/game/grade_member.rb`, `operations/game/announce_reorganisation.rb`, `handlers/game/handlers/promotions.rb`, `models/game/services.rb`, `lib/tasks/game.rake` (`grade_members_first_run`) -- D1, D2, F16; `Services` is the place for the cohort constant; `Handlers::Promotions::ANNOUNCED_GRADE` is the grade constant to share (F12).
- `queries/game/service_measures.rb` and `queries/game/seat_race.rb` -- the two copies of the five measures (F11, F12); `SeatRace.call(from:, to:)` feeds `OwnMetrics::Race` and `AwardSeats`; `operations/game/compute_service_standings.rb`, `snapshot_service_standings.rb`, `compute_service_thresholds.rb` read `ServiceMeasures`.
- `queries/game/own_metrics.rb` (+ `own_metrics/{race,conditions,evolution,mutation}.rb`), `queries/game/service_star.rb`, `queries/game/worn_title.rb`, `queries/game/committee.rb`, `queries/game/season_allocation_recap.rb`, `queries/game/fortune_board.rb` (visibility pattern for D3, via `Game::Visibility.visible?`) -- D3, F3, F6, F8, F9.
- `controllers/service_stars_controller.rb`, `views/service_stars/*`, `views/public_profiles/_metrics*.html.erb`, `views/season_allocations/show.html.erb`, `helpers/{own_metrics,service_stars,season_allocations,profile_titles}_helper.rb`, `controllers/concerns/{own_metrics_loading,title_sheet_loading}.rb` -- F3, F5, F6, F8, F13.
- `jobs/game/award_seats_job.rb`, `name_weekly_pioneer_job.rb`, `operations/game/name_weekly_pioneer.rb`, `queries/game/pioneer_board.rb`, `events/game/weekly_pioneer_named.rb`, `handlers/game/handlers/achievements.rb`, `models/game/weekly_pioneer.rb` -- F9, F10, D4 (new operation named `Game::VerbNoun`, a rake task in `app/domains/game/lib/tasks/game.rake`, wiring in `bin/docker-entrypoint`, `RELEASING.md`, `test/config/docker_entrypoint_test.rb`).
- `app/frontend/styles/own-metrics.css` (stay under 500 lines; it is 407 plus changes, split into a second file registered in `app/frontend/entrypoints/application.css` if needed), `config/locales/{en,fr}.yml`, `config/recurring.yml`, `config/initializers/event_store.rb`, `db/migrate/202612*` (comment headers only; no schema change expected, so `db/schema.rb` stays untouched unless a migration is added, numbered 20261203130000 to 20261203160000), `public/configurations/{android,ios}_v1.json`, `mobile/ios/Gameble/path-configuration.json`, `mobile/android/app/src/main/assets/json/path-configuration.json`.
- Tests to fix or extend: `test/domains/game/{own_metrics,award_seats,seat_race,service_measures,grade_members_job,name_weekly_pioneer_job,service_star,worn_title}_test.rb`, `test/controllers/{service_stars,own_metrics,season_allocations}_controller_test.rb`, `test/helpers/*`, `test/support/{service_grades,active_titles}.rb`, `test/system/{own_metrics,service_titles}_test.rb`, `test/config/docker_entrypoint_test.rb`. Never name a model in a test class body; use `Time.current` coupling checks per test.

## Tasks & Acceptance

**Execution:**
- [ ] Domain: D1, D2, D4, F3, F9, F10, F11, F12, F16 -- jobs, operations, queries, rake -- see Code Map
- [ ] Web: D3, F3, F5, F6, F8, F13 -- controllers, views, helpers, locales (both)
- [ ] Assets and configs: F4, F7, F13 (CSS), F14 -- path configs, CSS, comment removals
- [ ] Tests: F1, F2, F15 and one new test per behaviour change above, including a parity test for F12, an equality test for F11 and a retrying 320px system test for F7

**Acceptance Criteria:**
- Given a veteran with no stored grade row once the reorganisation is announced, when the nightly job grades them, then no feed entry and no bell notice appear; with no graded member, no announcement is posted.
- Given fewer than 20 active members, when the job runs, then no grade, threshold or standing changes and nothing is reported.
- Given a viewer who cannot see a racer's or a seat holder's profile, when "Mes indicateurs" or the recap renders, then the name is the nameless label and rank and figure remain.
- Given a member with `title_display: none`, a staff title or a lapsed bonus, when "Mes indicateurs" renders, then its focus is the stored worn service.
- Given the clock on any day, when the suite runs, then the touched tests pass.
- Given a past week with a first-discoveries history, when the backfill task runs twice, then each past week has one named pioneer, the achievement is granted once, and a transient error does not fail the boot.

## Implementation Notes

Implemented by one subagent in the main tree (no migration, so `db/schema.rb` is unchanged). Notable choices: `Services::SEATED_GRADE` and `MINIMUM_COHORT` hold the shared constants; `ServiceFigures` holds one SQL branch per service for both `ServiceMeasures` and `SeatRace` (F11, F12) with a parity test; `Game::NameFirstPioneer` serves the weekly job (F10) and `Game::BackfillWeeklyPioneers` (D4); `WornTitle.held` carries the stored worn service without a query added to the owner profile. Review patches: the reorganisation needs a stored grade (D1), a suspended member with an empty race reads suspended, and the pioneer backfill runs before the achievement backfill so the achievement it earns is granted silently.

## Plan Change Log

## Review Triage Log

### 2026-12-02 - Review pass
- verdicts: 18 findings (grouped rows) - high 0, medium 1, low 10, false 7, maybe-false 0
- findings:
  - `[medium]` `[patch]` Reorganisation announced with active members who earned no grade (edge-case) - the intent requires at least one graded member; the job now also requires a stored grade; test added.
  - `[low]` `[patch]` A suspended member with nobody racing reads "vacant" (edge-case) - the empty-standings branch returns the dormant state; test added.
  - `[low]` `[patch]` Backfilled pioneer grants may toast at deploy (blind, edge-case) - the pioneer backfill now runs before the achievement backfill, which grants silently; entrypoint, test and RELEASING.md updated.
  - `[false]` `[reject]` First promotion of a new member always silent (blind) - the author's decision D1 states exactly this.
  - `[false]` `[reject]` One failing member blocks every deploy; boot steps inconsistent (blind, edge-case) - F16 asks for a loud abort; the pioneer step is soft by D4.
  - `[low]` `[reject]` Boot cost not measured, RELEASING.md stale (blind) - no named harm; the paragraph now reads in order.
  - `[low]` `[reject]` Pioneer backfill re-ranks weeks with no eligible member every boot (blind, edge-case) - rare, and a fix adds a stored marker.
  - `[false]` `[reject]` SEATED_GRADE shared with the feed grade (blind) - F12 asks to unify the constants.
  - `[false]` `[reject]` Standings stale under the cohort guard (blind) - D2 states it.
  - `[low]` `[reject]` ServiceFigures.counted unvalidated, trade counted twice if proposer equals recipient (blind, edge-case) - unreachable: callers pass known keys and a trade has two members.
  - `[low]` `[reject]` CSS alt text has no fallback (blind) - F13 specifies it, and Hotwire Native web views support it.
  - `[false]` `[reject]` Race and committee views missing, banned holder untested, hidden racer shown (blind) - the partial prints only the helper's nameless label; the committee test covers the holder.
  - `[false]` `[reject]` ServiceStar.suspended duplicates dormant (blind, intent) - it is the same definition as `TitleSheetLoading`.
  - `[low]` `[reject]` Comment removals bundled (blind, intent) - F14.
  - `[false]` `[reject]` Literal shares in the system test, lowercase service_of (blind) - F15; the spec writes the post names in lowercase.
  - `[low]` `[defer]` Bundled native path configurations have no test comparing them to the served ones (verification-gap) - pre-existing; identical today.
  - `[low]` `[reject]` rake_task called inside capture_io (verification-gap) - harmless, tests read stdout only.
  - `[low]` `[reject]` Cohort gate bypassed by the helper's override, tests not all on the real clock, D1 checks the active set (intent) - the real constant is covered at 19 and 20; D1 point patched above.

## Design Notes

Prefer reuse of existing operations and events. Keep each change the smallest that settles its finding; where a finding offers alternatives (F12), choose the cleaner one only if it merges without behaviour drift, otherwise extract fragments and add the parity test.

## Verification

**Commands:** (every test command with `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w479t PARALLEL_WORKERS=4`; the implementer's system tests use `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w479_sys CHROME_BIN=/usr/bin/chromium`; the parent runs on `gameble_test_w479s`, never two runners on one DB)
- `bin/rails test <touched files>` -- expected: pass
- `bundle exec rubocop`, `bundle exec packwerk check`, `bundle exec i18n-tasks missing`, `bin/rails zeitwerk:check` -- expected: clean
- `npm run format:check`, `npm run lint:css`, `npm run test:js`, `script/check_planning_references`, `script/check_file_sizes` -- expected: clean
- `bin/rails test test/system/<file>.rb` for each system test file touched or added (never the whole system suite) -- expected: pass
- after any migration: `rm -f tmp/migrated_schema.rb` then `RAILS_ENV=test SCHEMA=tmp/migrated_schema.rb bin/rails db:drop db:create db:migrate` and copy to `db/schema.rb`

## Auto Run Result

- Summary: D1 to D4 and F1 to F16 applied as scoped, with no migration; the pioneer backfill runs at deploy before the achievement backfill.
- Files changed: queries, operations, jobs, rake tasks, views, helpers, locales, CSS, native path configurations, entrypoint, RELEASING.md, migration comment headers and the tests listed in the diff since the baseline, plus three new operations/queries (`BackfillWeeklyPioneers`, `NameFirstPioneer`, `ServiceFigures`), one view (`service_stars/unavailable`) and one test file.
- Review: 3 patches applied (D1 needs a stored grade, suspended member with an empty race, silent pioneer backfill), 1 deferred (native bundled configuration parity test), all other findings rejected with reasons in the triage log.
- Follow-up review recommendation: false (no high patched, one medium patched).
- Verification: `bin/rails test` 7104 runs, 0 failures; system tests `own_metrics_test` and `service_titles_test` 11 runs, 0 failures; rubocop, packwerk, i18n-tasks missing, zeitwerk, format:check, lint:css, test:js (1628), planning references and file sizes clean.
- Residual risks: a first grading that fails for one member aborts the boot (F16); a pioneer-week with no eligible member is re-ranked at each boot; the cohort constant of 20 means staging with fewer active members never grades.
