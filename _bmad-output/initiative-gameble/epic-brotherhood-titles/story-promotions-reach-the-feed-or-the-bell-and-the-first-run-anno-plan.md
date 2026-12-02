---
title: 'Promotions reach the feed or the bell, and the first run announces the reorganisation'
type: 'feature'
ticket: '3'
created: '2026-12-02'
status: 'built'
baseline_revision: 'd9bc4c267da897f76fdb1c3ef2388c2c66e5c1bc'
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

**Problem:** `Game::GradeMember` publishes `Game::MemberGraded` when a grade rises, but nothing listens: a promotion reaches neither the feed nor the bell. The nightly job also has no first-run mode, so its first run would announce every member's whole history as fresh promotions, and the Direction never announces the reorganisation of services.

**Approach:** Handlers of `MemberGraded` write a `promotion` feed entry for each service raised to grade 3 or more, and a private promotion notice for each service raised to grade 2. Retroactive events write nothing. The job is retroactive while no reorganisation entry exists. At the end of that run it publishes the Direction's one `reorganisation` feed entry, which is the first-run marker. A deploy data step runs that first run before the server starts.

## Boundaries & Constraints

**Always:**
- Feed copy: promotion "%{name} a été promu au poste de %{post}." and the reorganisation "La Direction a procédé à une réorganisation des services." Bell copy: "La Direction a le plaisir de vous affecter au poste de %{post}." All three are the author's French from EXPERIENCE.md, used verbatim with no grammatical agreement. Our English: "%{name} has been promoted to %{post}.", "Management has carried out a reorganisation of services.", "Management is pleased to assign you to the post of %{post}." `%{post}` is `t("titles.<service>.<grade>")`, never stored.
- The reorganisation is a feed entry with no player, shown to everyone like `duel_stats` (EXPERIENCE "Feed entry" row and the spec's "Feed (CAP-13)" bullet). It is not the red announcement banner.
- Exactly one reorganisation entry ever: a unique partial index, and an insert that does nothing on conflict.
- The job decides `retroactive` once, at its start, from whether the reorganisation entry exists. It passes the flag to every `GradeMember`. Only after grading every member, and only when retroactive, does it run `Game::AnnounceReorganisation`. A run that stops before then stays retroactive the next night.
- `GradeMember(retroactive:)` puts `retroactive: true` in the event data only when the flag is set, as `GrantAchievement` does. Handlers return early on it.
- Handlers run in the operation's transaction and publish nothing. Feed entries are written only by handlers, through `FeedEntry` class methods. The bell reads notices through a query.
- Bell promotion lines: the player's notices from the last 7 days, newest first, at most `BellItems::PER_KIND`. Key `promotion:<service>:<grade>`. Action "Voir", to the player's own public profile. They sit after the market, order and wanted lines and before the daily line.
- Promotion and reorganisation entries take no card thumbnail and no reactions, like `verdict` and `duel_stats`. The reorganisation has no byline. They do not join `LiveStream::TICKER_KINDS` or the feed filters, so they show under TOUT and in the live strip.
- Schema expand/contract: check constraints are replaced with `validate: false`, then validated in a second migration, and the unique index is built concurrently in its own migration. Regenerate `db/schema.rb` from migrations.
- Worktree rules: work only in `/home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles`. Every test command uses `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w471` and `PARALLEL_WORKERS=4`, and system tests also `CHROME_BIN=/usr/bin/chromium`. Never commit, and never touch `config/*.key`.

**Never:** the title picker, `title_display`, staff titles, posts in the feed byline, trades or settings (the next story); top feats, seats, nominations, the star, standings, snapshots or metrics; a pixel asset for the Direction's mark; live bell reload or push notices for promotions; a demotion of any kind.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Promotion to 3 | reorganised; archives 2 → 3 | one `promotion` entry (archives, 3), no notice | — |
| Promotion to 2 | reorganised; archives 1 → 2 | one notice (archives, 2), no feed entry | — |
| Jump | 1 → 4 in one night | one entry at grade 4, no notice | — |
| Two services | archives → 2, exchanges → 3 | one notice and one entry | — |
| First run | no reorganisation entry; members earn grades 2–4 | grades stored, no promotion entry, no notice, one reorganisation entry | — |
| Second run | reorganisation exists | not retroactive; no second reorganisation | — |
| First run, nobody active | no measures | one reorganisation entry | — |
| Run fails before the end | exception in thresholds | no reorganisation; next run is still retroactive | job raises |
| Old notice | notice 8 days old | no bell line | — |
| Released account | player deleted | their notices and promotion entries deleted | — |

</intent-contract>

## Code Map

- `app/domains/game/app/jobs/game/grade_members_job.rb` -- add the retroactive decision and the closing announcement.
- `app/domains/game/app/operations/game/grade_member.rb` -- add `retroactive: false` to `call`; it goes into the event data.
- `app/domains/game/app/operations/game/grant_achievement.rb` -- the pattern for the `retroactive` event data.
- `app/domains/game/app/models/game/feed_entry.rb` -- add `promotion` and `reorganisation` to `KINDS`, plus `record_promotion` and `record_reorganisation` (copy `record_verdict` / `record_duel_stats`: `insert_all ... unique_by`) and a `reorganised?` predicate.
- `app/domains/game/app/handlers/game/handlers/weekly_verdict_feed.rb`, `duel_stats_feed.rb` -- the handler shape: `self.call(event)` and `event.metadata[:timestamp] || Time.current`.
- `config/initializers/event_store.rb` -- subscribe the new handlers next to the other feed handlers.
- `app/domains/game/app/queries/game/feed_entries.rb` -- `owner_shown?`: an entry with no player is shown for `duel_stats` and `reorganisation`.
- `app/models/feed_items.rb` -- promotion and reorganisation return `[item, nil, nil, nil]` like `verdict`.
- `app/helpers/feed_helper.rb` -- `feed_sentence` and `feed_headline_parts` need branches for both kinds. Promotion uses `feed_name(...)`. Headline kickers: promotion "Promotion" with the post as title; reorganisation "La Direction" / "Management" with the sentence as title.
- `app/views/feeds/_entry.html.erb` -- treat both kinds like `verdict` and `duel` (no thumb, no reactions, the `feed__entry--set` layout). `app/views/shell/_live_strip_body.html.erb` needs no tag for them.
- `app/domains/game/app/queries/game/bell_items.rb`, `app/helpers/bell_helper.rb` -- a `promotions` member in `Result` and a `bell_promotion_line`.
- `app/domains/game/app/operations/game/release_player.rb` -- delete the promotion notices. `test/controllers/accounts_controller_test.rb` maps every player-keyed table to a deletion phrase: map the new table to "votre profil et son lien" / "your profile and its link", like `game_service_grades`.
- `app/domains/game/lib/tasks/game.rake`, `bin/docker-entrypoint`, `test/config/docker_entrypoint_test.rb` -- a `game:grade_members_first_run` task modelled on `compute_first_duel_stats`, appended to the entrypoint's data steps.
- `db/migrate/20261115160001_add_duel_stats_to_game_feed_entries.rb` (+ `...160002`, `...160003`) -- the pattern for replacing the feed checks and the unique partial index.
- `test/domains/game/grade_members_job_test.rb` -- its first-run assertions now see `retroactive: true`; update them.

## Tasks & Acceptance

**Execution:**
- [x] `db/migrate/20261202130000_add_promotions_to_game_feed_entries.rb` -- `game_feed_entries` gains `service` (string) and `grade` (smallint). Replace the kind, set and duel_stats checks (`validate: false`) so that the kinds include `promotion` and `reorganisation`; `player_id IS NULL` holds exactly for `duel_stats` and `reorganisation`; card and rarity are null for `promotion` and `reorganisation`; and add a promotion check, `(kind = 'promotion') = (service IS NOT NULL AND grade IS NOT NULL)`. Create `game_promotion_notices` (player FK, service, grade smallint, timestamps; unique player+service+grade; checks on the service list and grade between 2 and 5).
- [x] `db/migrate/20261202130001_validate_game_feed_entries_promotions.rb` -- validate the replaced checks.
- [x] `db/migrate/20261202130002_add_one_reorganisation_index_to_game_feed_entries.rb` -- a unique index on `kind` where `kind = 'reorganisation'`, built concurrently.
- [x] `app/domains/game/app/models/game/promotion_notice.rb` -- the model.
- [x] `app/domains/game/app/events/game/services_reorganised.rb`, `app/domains/game/app/operations/game/announce_reorganisation.rb` -- an `ApplicationOperation` that publishes `ServicesReorganised` in a transaction. It returns `Failure(:already_announced)` when the entry exists.
- [x] `app/domains/game/app/handlers/game/handlers/promotions.rb`, `reorganisation_feed.rb` -- the handlers. Subscribe them in `config/initializers/event_store.rb`.
- [x] `grade_member.rb`, `grade_members_job.rb`, `feed_entry.rb`, `feed_entries.rb`, `feed_items.rb`, `feed_helper.rb`, `feeds/_entry.html.erb`, `bell_items.rb` (plus a `Game::PromotionNotices` query if `bell_items.rb` would pass 400 lines), `bell_helper.rb`, `release_player.rb`, `game.rake`, `bin/docker-entrypoint` -- as the Code Map says.
- [x] `config/locales/fr.yml`, `config/locales/en.yml` -- `feeds.show.promoted_html`, `feeds.show.reorganisation`, the headline kickers, and `shell.bell.promotion`.
- [x] Tests: `test/domains/game/promotions_test.rb` (matrix rows 1–4, retroactive writes nothing, notice deleted on release); `grade_members_job_test.rb` (first run, second run, nobody active, failing thresholds leave the next run retroactive); `test/controllers/feeds_controller_test.rb` (a visitor reads both sentences in French and English); a bell test (`test/controllers/bells_controller_test.rb`: the line, the 7-day window); entrypoint and accounts tests updated.

**Acceptance Criteria:**
- Given the reorganisation was announced and a member's archives grade rises from 2 to 3, when anyone opens the feed in French, then they read "<name> a été promu au poste de Archiviste.", and the member's bell shows no promotion line.
- Given a member's archives grade rises from 1 to 2, when they open their bell in French, then it reads "La Direction a le plaisir de vous affecter au poste de Archiviste junior." and links to their profile, and the feed has no promotion entry for them.
- Given no reorganisation entry exists, when the job runs, then the feed shows exactly one "La Direction a procédé à une réorganisation des services." and no promotion entry, and a second run adds nothing.

## Implementation Notes

- Built through the implementing subagent from the Code Map: three migrations and `db/schema.rb`; `PromotionNotice`, `ServicesReorganised`, `AnnounceReorganisation`, the `Promotions` and `ReorganisationFeed` handlers; `GradeMember(retroactive:)`, `GradeMembersJob`, `FeedEntry`, `FeedEntries`, `FeedItems`, `FeedHelper`, `feeds/_entry`, `BellItems`, `BellHelper`, `ReleasePlayer`, `game:grade_members_first_run` and `bin/docker-entrypoint`; both locales; tests.
- Not listed but required: `RELEASING.md` describes the entrypoint's data steps, so it names the first grading; `bell_helper_test.rb` builds a `BellItems::Result` and gains `promotions: []`; `feeds_controller_test.rb` pins which kinds have no filter.
- The plan's schema command reuses an existing `tmp/migrated_schema.rb` instead of running the migrations; the file is removed first (Verification now says so).
- Review patches: the first run announces the reorganisation only when every member was graded; the job ignores an `already_announced` result; the announcement kinds take no permalink decor; the data export carries a promotion's service and grade (`ExportOf::Entry`, `PlayerExport`).

## Plan Change Log

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 27 findings — high 0, medium 4, low 16, false 7, maybe-false 0
- findings:
  - `[false]` `[reject]` (blind) `db/schema.rb` names the notices index `idx_on_…`, not the migration's name — the reviewed diff caught a stale regeneration; the schema rebuilt from the migrations on a fresh database names it `index_game_promotion_notices_one_per_grade` and matches the committed file.
  - `[low]` `[reject]` (blind) French elision: "au poste de Archiviste" should be "d'Archiviste", and "promu" is masculine — the author's copy, verbatim in EXPERIENCE.md, with the spec's "no grammatical agreement"; changing it is the author's call (open item).
  - `[medium]` `[patch]` (blind) A first run where one member's grading fails still posts the reorganisation, so that member's history is announced the next night — the job now announces only when every member was graded; the failure test runs a second night and asserts the member is graded retroactively with no promotion and one reorganisation.
  - `[low]` `[patch]` (blind) The boot task and the nightly job can both run retroactive and the loser's `value!` raises, failing the deploy — the job no longer raises on `already_announced`; the unique index keeps one entry.
  - `[low]` `[reject]` (blind) `RELEASING.md` gives no cost for the first grading inside Kamal's 30 s — dozens of members today, one query plus one short transaction each; "the import worker runs neither" predates this change.
  - `[low]` `[reject]` (blind) The feed's promotion columns lack the notices table's service and grade checks, and notices allow grades 2–5 though only 2 is written — only the handler writes them, from `Services` keys and raised grades; extra checks guard no demonstrated state.
  - `[low]` `[reject]` (blind) A hand-made POST can react to a promotion or reorganisation — the same holds today for `verdict` and `duel_stats`; the reaction line renders without a subject; a guard adds a branch for a request no screen makes.
  - `[low]` `[patch]` (blind) A permalink post of the new kinds gets a decor class with no CSS — excluded like `duel_stats` in `feeds/_entry.html.erb`.
  - `[low]` `[reject]` (blind) No test hides a private member's promotion — the entry goes through the same `owner_shown?` and `VisibleFeedEntry` paths as every player entry, which their own tests cover.
  - `[low]` `[patch]` (blind) The rake task's message counts every graded member and claims the announcement unchecked — it now reads "member(s) hold a grade" and says whether the reorganisation was announced.
  - `[low]` `[reject]` (blind) The helper's slot order is not tested at helper level — the bells controller test pins the promotion lines before the daily line, and the helper's order is one array.
  - `[medium]` `[patch]` (edge) Same as the blind partial-failure finding — same fix.
  - `[low]` `[patch]` (edge) Same as the blind race finding — same fix.
  - `[low]` `[reject]` (edge) The first grading may pass the 30 s boot wait on a large member base — same reason as the `RELEASING.md` finding.
  - `[low]` `[patch]` (edge) The data export lists a promotion with `card: nil` and no service or grade — `ExportOf::Entry` carries service and grade and `PlayerExport` exports them; a new export test.
  - `[false]` `[reject]` (edge) Schema index name drift — same refutation as the blind schema finding.
  - `[low]` `[patch]` (edge) The rake test loads the task inside `capture_io`, against `RakeTasks`' rule — the task is loaded before the captures.
  - `[medium]` `[patch]` (verification-gap) A per-member failure on the first run was not pinned — same fix and test as the blind partial-failure finding.
  - `[false]` `[reject]` (verification-gap, other) Schema index name drift — same refutation.
  - `[low]` `[patch]` (verification-gap, other) The export drops a promotion's service and grade — same fix as the edge export finding; promotion notices stay out of the export, like grades (47.1's reasoning).
  - `[low]` `[reject]` (intent) Verify line 1 is not exercised through the job chain — the job calls `GradeMember`, whose promotions are tested with the handler; the job's non-retroactive path is tested for grade 2.
  - `[low]` `[patch]` (intent) The non-retroactive job test did not assert "only a bell notice" — it now asserts no promotion feed entry.
  - `[false]` `[reject]` (intent) The announcement is counted as feed rows — that entry is the announcement; once-ever is pinned by the operation guard and the unique index.
  - `[false]` `[reject]` (intent) A stricter "silent" reading forbids publishing retroactive events — AD-64 prescribes `retroactive: true` events whose handlers write nothing, as AD-37's backfill.
  - `[medium]` `[patch]` (intent) A member who fails on the first run is announced the next night — same fix as the blind partial-failure finding.
  - `[false]` `[reject]` (intent) The first run moves into the deploy boot, beyond the intent — AD-64 makes the first run a data step of the deploy.
  - `[false]` `[reject]` (intent) Additions beyond the wording (checks, export, filters, copy) — supporting work for the chosen reading, not a divergence.

## Design Notes

- The reorganisation entry is the first-run marker, so no other state is stored. AD-64's "existing announcement mechanism" could be read as the staff banner. The spec files the announcement under Feed (CAP-13), and EXPERIENCE.md gives it as a feed entry by the Direction, so it is a feed entry.
- The Direction's mark (EXPERIENCE: "a Direction entry carries the Direction's mark, not an avatar") needs a pixel asset that does not exist yet. The entry shows no byline, like `duel_stats`.
- Promotion notices get their own table because grades are written by `GradeMember` alone (AD-64). A notice on the grade row would make a second writer.

## Verification

**Commands:**
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && rm -f tmp/migrated_schema.rb && RAILS_ENV=test DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w471 SCHEMA=tmp/migrated_schema.rb bin/rails db:drop db:create db:migrate db:schema:dump && cp tmp/migrated_schema.rb db/schema.rb` -- expected: the schema diff holds only the new columns, table, checks and index
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w471 PARALLEL_WORKERS=4 bin/rails test` -- expected: green
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && bundle exec packwerk check && bin/rubocop && bundle exec i18n-tasks missing && script/check_planning_references && script/check_file_sizes && bin/rails zeitwerk:check && npm run test:js` -- expected: all pass

## Auto Run Result

- **Change:**
  - `Game::Handlers::Promotions` turns a `Game::MemberGraded` into one `promotion` feed entry per service raised to grade 3 or more, and one `game_promotion_notices` row per service raised to grade 2. That row shows in the member's bell for 7 days ("La Direction a le plaisir de vous affecter au poste de …", "Voir" to their profile).
  - `GradeMembersJob` stays retroactive until the Direction's `reorganisation` feed entry exists, and posts that entry once after a first run that graded every member.
  - `game:grade_members_first_run` runs that first run in `bin/docker-entrypoint` before the server starts.
  - The feed renders both kinds in French and English, with no card, no reactions, and no byline for the Direction.
- **Files:**
  - Three migrations and `db/schema.rb`.
  - New: `promotion_notice.rb`, `services_reorganised.rb`, `announce_reorganisation.rb`, `handlers/promotions.rb`, `handlers/reorganisation_feed.rb`.
  - Changed:
    - Grading and first run: `grade_member.rb`, `grade_members_job.rb`, `release_player.rb`, `game.rake`, `bin/docker-entrypoint`, `RELEASING.md`, `config/initializers/event_store.rb`.
    - Feed: `feed_entry.rb`, `feed_entries.rb`, `feed_items.rb`, `feed_helper.rb`, `feeds/_entry.html.erb`.
    - Bell: `bell_items.rb`, `bell_helper.rb`.
    - Data export: `export_of.rb`, `player_export.rb`.
    - Both locales.
  - Tests: new `promotions_test.rb`. Updated `grade_members_job_test.rb`, `feeds_controller_test.rb`, `bells_controller_test.rb`, `bell_helper_test.rb`, `player_export_test.rb`, `docker_entrypoint_test.rb` and `accounts_controller_test.rb`.
- **Review:** 27 findings: 4 medium, 16 low, 7 false.
  - Patched: one medium group (a first run with a member's failure must not announce; four rows) and seven low (race on `already_announced`, permalink decor, rake message, export of service and grade, rake test loading, "only a bell notice" assertion).
  - Nothing deferred.
  - The rest are rejected, each with its reason in the Review Triage Log.
- **Follow-up review:** `false`. One medium entry was patched (no high, fewer than two mediums), and it is now pinned by a test that runs a second night after a member's failure.
- **Verification:**
  - Full `bin/rails test` (after the review patches): 6935 runs, 0 failures, 0 errors.
  - System tests `bell_test.rb` and `duel_stats_feed_test.rb`: 9 runs, green. The implementing subagent also ran `landing_live_feed_test.rb` green.
  - The schema rebuilt from the migrations on a fresh database (stale `tmp/migrated_schema.rb` removed) is identical to `db/schema.rb`.
  - These all pass: packwerk, rubocop, `i18n-tasks missing`, `check_planning_references`, `check_file_sizes`, `zeitwerk:check`, `npm run test:js` (1628 passed) and `npm run format:check`.
  - The I/O matrix audit found a passing test for every row.
- **Residual risks and open items for the author:**
  - The French copy is verbatim, so it reads "au poste de Archiviste" with no elision, and "a été promu" stays masculine.
  - The English copy is ours.
  - The Direction's mark (pixel asset) does not exist, so the reorganisation shows no byline.
  - The first grading runs inside Kamal's 30 s boot wait. That is fine for today's member count, but it has not been measured on production data.
  - Promotions do not reload the bell live and send no push notification.
  - If one member keeps failing, the first run stays silent and unannounced every night until that member is fixed. The failure is reported to the error tracker.

