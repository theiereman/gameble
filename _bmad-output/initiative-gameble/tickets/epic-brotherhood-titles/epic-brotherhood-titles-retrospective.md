---
epic: epic-brotherhood-titles
date: 2026-12-02
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: epic-brotherhood-titles (epic 47)

## Epic summary

**Epic.** "The Brotherhood names its members": five services, five grades on floating percentile thresholds that never take a grade back, the worn post replacing per-set titles, seats awarded at season publication, the service star, and the owner-only "Mes indicateurs". Risk high; target release 1.5.0 (epic file, Notes). Five Done-when criteria are declared in the epic file.

**Tickets** (`tickets.py status`, build order; all nine are `status: built`, `state: review`; none is `done`, none unfinished, so `pending_tickets` is empty):

| Ref | Title | Status | Commit(s) |
|---|---|---|---|
| 47.1 | Nightly job grades every member, public profile shows the post | built | d9bc4c26 |
| 47.3 | Promotions reach the feed or the bell; first run announces the reorganisation | built | abcdb35c, 46195fe1 (elision fix) |
| 47.2 | The post replaces the per-set titles everywhere, with the staff titles | built | fbcfb490 |
| 47.4 | Grade 5 needs the top feat; the week's first pioneer earns one | built | 40c5ca0a |
| 47.5 | Clicking a title opens the service star | built | 7eb431f1 |
| 47.7 | Publishing a season names the Comité de direction | built | 44f3a8e6, 225be183 (star shows the seat) |
| 47.6 | Weekly snapshot feeds Mes indicateurs | built | b5f8c87b |
| 47.8 | Mes indicateurs shows the race for the seat | built | 07cbe82b, 19fba6d7 (dormant-post sentence) |
| 47.9 | Refactor sweep | built | e320f60d |

Tickets at `built` and not yet `done`: all nine (the author closes epics after a release). A docs commit, 6b9ba36b, records the author's decisions of 2026-12-02 and is not a ticket.

**Ranges.** History on the branch is linear (`git_evidence.py` over `64be56a2..HEAD`: 13 commits, 0 merges). Plans record their own baselines: 47.1 `64be56a2`; 47.3 `d9bc4c26`; 47.2 and 47.4 share `6b9ba36b` (parallel lanes, cherry-picked back, each commit attributable from its subject); 47.5 and 47.7 share `40c5ca0a`; 47.6 `225be183`; 47.8 `b5f8c87b`; 47.9 `19fba6d7`, to `HEAD` (`e320f60d`, inferred end). Aggregate: 204 files, +8004/-719 (1,602 of the added lines are the nine plans). Largest non-plan churn: `test/controllers/own_metrics_controller_test.rb` (+426), `app/frontend/styles/own-metrics.css` (+418), `test/domains/game/own_metrics_test.rb` (+397), `test/domains/game/grade_members_job_test.rb` (+323), both locale files (+181 fr, +169 en, in 12 commits each), `db/schema.rb` (+135, 7 commits). Twelve migrations added (`db/migrate/20261202120000` to `20261203120000`).

**Evidence inventory.** Available: epic file, `tickets.toml`, nine plans each with Review Triage Log, Verification, Auto Run Result and deferred list, the 13 commits and the diff, the architecture (AD-64, AD-65, AD-66) and the spec companion `brotherhood-titles.md`. Missing: no story files (no ticket was refined); no session logs in the tree, so process findings below rest on the plans' own text and on the process facts the orchestrator reported for this run (marked "reported"); no previous retrospective for the preceding epics 46 and 48 (see follow-through). Not exercised: the application and the test suite (see Behavior verification).

## Findings

Per-ticket reviews (four lenses each) logged 238 findings: high 0, medium 17, low 137, false 73, maybe-false 11 (sum of each plan's `verdicts:` line). The cross-epic pass inside 47.9 found one high and several mediums that no per-ticket review had raised (P6 below). Dispositions: fix now / defer / accept.

### Aggregate views

**A1. Spec-to-implementation reconciliation: the architecture and the spec were not updated by the epic. Fix now (author applies).** `git diff --stat 64be56a2...HEAD -- _bmad-output` shows no change to `architecture-gameble.md` or `spec-gameble/*`. Divergences as built:
- AD-65 says "a service with no candidate gets no row and the seat is vacant"; 47.7 stores a row per service and season with no holder, because otherwise the previous season's holder would show past "until the next publication" (47.7 plan, Design Notes).
- AD-64 says the first run creates the announcement "through the existing announcement mechanism" and runs "before the new code takes traffic"; as built the reorganisation is a Direction feed entry that is itself the first-run marker (47.3 Design Notes, author decision 2026-12-02), and the first run is `game:grade_members_first_run` in `bin/docker-entrypoint`.
- Rules decided during the sweep and written nowhere in the contract: thresholds at least 1 (47.1 Design Notes; epic Notes), a minimum cohort of 20 active members under which the job grades nobody and leaves thresholds and standings untouched (`app/domains/game/app/models/game/services.rb:15`, `grade_members_job.rb:8`), a first grading that is silent whatever the day for a member with no stored grade (47.9, D1), non-visible profiles nameless in the race and the Committee (D3), pioneer-achievement backfill at deploy (D4). `brotherhood-titles.md` has no occurrence of "cohort".
- Tables and jobs not in AD-64/65/66: `game_service_threshold_snapshots`, `game_promotion_notices`, `game_seat_notices`, `game_weekly_pioneers`, `Game::SnapshotStandingsJob` retention of 13 weeks, `Game::NameWeeklyPioneerJob`, `Game::BackfillWeeklyPioneers`.
Prevention: the build had no step that carries as-built decisions back to the contract; add one to the sweep ticket's template.

**A2. Duplication between `ServiceMeasures` and `SeatRace`. Accepted: resolved.** 47.7 copied the five measures (residual risk: "SeatRace repeats the five measures of ServiceMeasures with a window"). 47.9 (F12) merged them: `app/domains/game/app/queries/game/service_figures.rb` (16 lines) holds one SQL branch per service and `seat_race.rb` is 27 lines, with a parity test. One consequence: the `NOT game_duels.practice` filter now lives in one place (`service_figures.rb:11`), which is where the deferred version-2 duel question (F-D below) must be settled.

**A3. Pattern divergence: three nightly/weekly global rewrites publish no event and take no lock. Accept; author to settle the rule.** `Game::ComputeServiceThresholds` (47.1 triage: "false", sibling precedent `Market::RefreshAltSignals`), `ComputeServiceStandings` (47.5) and `SnapshotServiceStandings` (47.6 Auto Run Result: "the author may want to settle whether the event rule applies to nightly jobs"). AGENTS.md states "an operation publishes one event inside its transaction" with no carve-out. The author put "events or advisory locks on the Compute*/Snapshot operations" out of scope for the sweep (47.9 Boundaries). Three reviews raised it; a one-line rule would stop the fourth.

**A4. Data export does not carry the new per-player tables. Accept (author's decision), kept open as a question.** Grades, standings, snapshots, seats, notices, weekly pioneers and `title_display` are not exported; rejected in 47.1, 47.3 ("promotion notices stay out of the export, like grades"), 47.4, 47.7 and listed "not done" by the author. Inconsistency worth a decision: promotion feed entries are exported with service and grade (47.3 patch, `ExportOf::Entry`), standings and snapshots are stored rather than derived. Account release does delete the tables (`app/domains/game/app/operations/game/release_player.rb:20-40`), so the deletion side is covered.

**A5. Boot-time coupling of the deploy. Defer, with a measurement gate.** The entrypoint now runs six data steps inside Kamal's 30 s wait (`bin/docker-entrypoint:5`; `RELEASING.md:66`). Two properties: (a) the first grading was "not measured on production data" (47.3 residual risks); (b) a first grading that fails for one member aborts the boot (47.9 F16, deliberate: a loud failure rather than a silent repeat each boot), so one account whose measures raise blocks the release. Also, a pioneer week with no eligible member is re-ranked at every boot (47.9 residual risk, rejected as rare).

**A6. `SeatRace` cost on every owner GET. Accepted: resolved by 47.9.** 47.8 deferred it as medium (unverified) three times over. 47.9 F11 added a `service:` filter applied inside each branch (`seat_race.rb:19`, `own_metrics/race.rb:9` passes `service: focus.service`). The plan's frontmatter `deferred` entry for 47.8 carries no `settled:` line, unlike 47.1's (see action 5).

**A7. Layering and size. Checked and clean.** `script/check_file_sizes` and `script/check_planning_references` print nothing on HEAD; the plans' Verification records packwerk, rubocop, `i18n-tasks missing`, `zeitwerk:check`, `format:check`, `lint:css` clean at each ticket. `own-metrics.css` is 413 lines (limit 500). No god class grew: the largest new query is 63 lines (`worn_title.rb`).

### Diff-scope lenses

The `bmad-review` skill was not invoked by this retrospective: the epic's diff was already reviewed ticket by ticket with four lenses (238 findings above) and once across tickets (47.9). This pass re-read the cross-ticket boundaries by hand on a narrowed scope (grading job, pioneer backfill and release, seat race, native configurations) and records only what it re-checked at source.

**L1. A released player's pioneer week is re-assigned to the runner-up at the next deploy. Fix now (proposed; found by reading, not exercised).** 47.4 stores the weekly pioneer as a row because "frozen must survive a later ban or deletion reshuffling a past week" (47.4 Design Notes). But `release_player.rb:40` runs `WeeklyPioneer.where(player_id: player.id).delete_all`, and `Game::BackfillWeeklyPioneers` (47.9 D4, `backfill_weekly_pioneers.rb:4-5`) names every past week that has discoveries and no row, running at each boot (`bin/docker-entrypoint:5`). After a deletion the week has no row, so the next boot names the next eligible member of that week's ranking through `NameFirstPioneer` and grants them the achievement. The seats table handles the same case differently (`release_player.rb:24`: holder set to nil, row kept), which suggests the intended pattern. Risk: low in volume (needs the winner of a past week to delete their account), but it breaks the "frozen" promise on a boot path that runs unattended. Also relevant: the achievement is a Grade 5 gate for the Exploration service.

**L2. Tests touched by the epic still use the real clock in places. Defer (narrowed check).** F1 and F2 (a fixed `NOW` of 2026-12-09 against claims on the real day; a season published `1.hour.ago` failing 00:00-01:00 UTC) are fixed: `own_metrics_test.rb:11` and `award_seats_test.rb:14` now `travel_to` a fixed instant. 8 of the roughly 50 test files the epic touched use `travel_to`; the others still use `1.hour.ago` and `Date.current` (for example `test/system/own_metrics_test.rb:19,36,57`, `test/controllers/own_metrics_controller_test.rb:23,43`, `test/controllers/season_allocations_controller_test.rb:70`). F1 and F2 were found by a review, not by a gate; this pass did not establish which of the remaining uses are day-boundary sensitive.

**L3. Verification gaps recorded by the plans themselves. Defer.** (a) No system test of the season recap's Comité de direction section ("No allocation system test exists", 47.7 Auto Run Result), yet Done-when 4 names it. (b) "The panel was verified by tests (sizes, one column on a phone, no `style` attribute), not by eye in a browser" (47.6 Residual risks). (c) The four native path-configuration copies carry the star route (`public/configurations/{android,ios}_v1.json`, `mobile/ios/Gameble/path-configuration.json`, `mobile/android/app/src/main/assets/json/path-configuration.json`, each with `^/(en|fr)/brothers/[^/]+/services`) but no test compares the bundled copies to the served ones (47.9 deferred, low).

**L4. A flaky unit-test gate. Fix now (separate fix).** `npm run test:js` exits 1 on an unhandled timer error in `annonce_controller.test.ts` (`annonce.ts:67`) while every test passes. It appears in the Residual risks of 47.2, 47.4 and 47.5, and is already in `_bmad-output/initiative-gameble/deferred-work.md:639` and `:676-677` (reproduced on an older baseline). AGENTS.md says a test that fails at random is a defect to fix or remove. Plans each report "1628 passed" next to a non-zero exit, which trains agents to read the gate as noise. Two other one-off flakes under load were recorded and not reproduced: the `trades_test.rb` counter-proposal toast (47.2) and a visitor check in `own_metrics_test.rb` that 47.8 moved to its own session.

**L5. Version-2 duels may count toward the Stratégie seat. Defer (unverified, medium).** 47.7 deferred: on develop a version-2 practice duel might carry `practice = false`; both seat race and measures filter `NOT practice` (now in `service_figures.rb:11`, a single place). Settle at the first merge of develop's duel tables into this branch.

**L6. Deferred contract step: DROP of `active_title_*`. Defer.** The expand half shipped (47.2 deferred: the columns and `game_player_states_active_title_whole_check` stay, ignored by `Game::PlayerState`); the drop belongs to a release after 1.5.0. The plan says "Nothing else tracks it", and `grep active_title` finds nothing in `deferred-work.md` or `RELEASING.md`.

**L7. Findings deliberately not done (author, 47.9 Boundaries). Accept.** Data export of the new tables (A4); one-week lead of promotion marks in the evolution chart; radar label size; events and locks on the Compute*/Snapshot operations (A3).

**L8. Resolved inside the epic. Accept.** Reorganisation announcement posted with active members who earned no grade, now requires a stored grade (47.9 triage, medium, patched); a graded member gone inactive reads that their post is suspended (commit 19fba6d7); a banned or deleted seat holder read "Poste vacant" (F8); the star's native route, frame request for an unavailable star, and the focus service for "Mes indicateurs" (F3-F5); French "de" elision (46195fe1); first-run flood for a veteran (D1).

### Process findings

Session logs are not in the tree. The sources are the plans' text (cited) and the orchestrator's report of this run on 2026-12-02 (marked "reported").

**P1. Build agents handed back "not finished" while their implementer subagent still ran; tickets 47.2, 47.3 and 47.6 each needed a resume; one stopped build's implementer kept writing into the worktree while a second agent started the same ticket (reported).** Consequence visible in the tree: none in the history (linear, 13 commits), but a double writer on one worktree is a corruption risk that left no trace. Fix: launch prompts must require the agent to wait for its implementer before handing back; before restarting a ticket, confirm the previous implementer is stopped (a stable `git status` over a pause is not proof).

**P2. Two agents shared one test database and hit deadlocks (reported).** Mitigation is visible by 47.9: its Verification gives each runner its own database (`gameble_test_w479t` implementer, `gameble_test_w479_sys` system tests, `gameble_test_w479s` parent) and states "never two runners on one DB"; 47.1 used `gameble_test_w471`. It is a per-launch convention, not a rule anywhere.

**P3. A stale `tmp/migrated_schema.rb` was loaded in place of the migrations (reported).** 47.3 and 47.9 Verification commands now start with `rm -f tmp/migrated_schema.rb`; 47.3's triage refuted a "stale schema" finding only because the schema was rebuilt on a fresh database. The AGENTS.md regeneration command (`RAILS_ENV=test SCHEMA=tmp/migrated_schema.rb bin/rails db:drop db:create db:migrate && cp ...`) does not say to remove the file first.

**P4. Migration numbering across lanes (reported plus plan evidence).** 47.2 patched a medium "migration version 20261202140000 collides with the parallel top-feats branch" (renamed to `20261202150000/150001`); 47.7 renumbered its migrations at the cherry-pick to follow 47.5's (47.7 Residual risks); a migration number ran more than a day ahead of the clock and Rails refused it, and two lanes numbered the same (both reported). The tree now holds versions dated 2026-12-03 (`20261203100000`, `110000`, `110001`, `120000`) while the clock reads 2026-12-02, and 47.9 reserved `20261203130000` to `20261203160000`. A later migration cut with a real timestamp sorts before these.

**P5. A cross-epic review of the whole diff found what four-lens per-ticket reviews did not.** Eight tickets, 238 per-ticket findings, none high; the sweep's review found F1 (high, a test coupled to the date that fails from 2026-12-10), F2 (a test failing 00:00-01:00 UTC every day), F3 (wrong focus service in "Mes indicateurs": picked from the displayed title, so wrong for "No title", staff title, or dormant), F4 (native path configurations missing the star route), and the first-run and cohort holes (F16, D1-D4) (47.9 Intent). The two test defects sit in the race tests (47.8) and the award tests (47.7), and each ticket reported a green full suite. This confirms the orchestration practice of a cross-epic review before the sweep.

**P6. The spec left the first-run and cohort rules open; the author decided them during the sweep.** First grading silent whatever the day, minimum cohort of 20, nameless non-visible profiles in the race and the Committee, pioneer backfill (47.9 D1-D4), after the early decisions (thresholds at least 1, reorganisation as a Direction feed entry, French elision; epic Notes, 2026-12-02). The epic file's one "Unknown" named only the Bourse and Stratégie thresholds. For a derived-data feature a checklist at inception (small cohort, first run, late joiners, third-party names under privacy, backfill of a new achievement) would have raised four of these before the build.

**P7. Plan hygiene.** Plan frontmatter `deferred` entries use a `settled:` field when closed (47.1 has one), but 47.8's entry, resolved by 47.9, has none. No `<frozen-after-approval>` block was touched by this retrospective.

## Behavior verification

Runtime behavior was not exercised in this run: it is a document review, with no database and no test suite run, by instruction. What the record says, as reported by the build agents in each plan's Auto Run Result and not re-run here: full `bin/rails test` 6920 runs at 47.1 growing to 7104 runs, 0 failures at 47.9; `npm run test:js` 1628 passed (with the unhandled-timer exit noted in L4); system tests run only for touched files (`service_titles_test`, `me_page_test`, `own_metrics_test` 5 runs, `bell_test`, `trades_test`, `bottom_sheet_test` and others); the schema rebuilt from migrations on Postgres 18 matched `db/schema.rb` at each migration-bearing ticket; packwerk, rubocop, `i18n-tasks missing`, `zeitwerk:check`, `check_planning_references`, `check_file_sizes` clean. Re-checked here without running anything: `check_file_sizes` and `check_planning_references` print nothing on HEAD, the native path configurations contain the star route, the SeatRace `service:` filter and the shared `ServiceFigures` are in the code. Not observed by anyone: the panel and star in a browser (L3b), the season recap's Comité section in a system test (L3a), the first grading on production-sized data (A5).

## Previous-retro follow-through

No previous retrospective file exists for the preceding epics in order, 48 (`epic-market-splits-by-rarity`) and 46 (`epic-market-volume`): neither folder holds a `*-retrospective.md`. The last retrospective of the epic line is `epic-duel-capsule-record-and-achievements/epic-duel-capsule-record-and-achievements-retrospective.md` (epic 44); it was not treated as "previous" because epics 46 and 48 sit between. Nothing to follow through on; this is a missing file, not an absence of outstanding items.

## Action items

Proposed, not applied. Spec reconciliations and AGENTS.md edits await the author; code fixes go to the normal dev loop. No ticket was created.

1. **Reconcile AD-64, AD-65, AD-66 and `brotherhood-titles.md` with the as-built** (A1): vacant seats stored as rows, the reorganisation as a feed entry marking the first run, thresholds at least 1, the cohort of 20, the silent first grading per member, nameless non-visible profiles, the weekly pioneer table and backfill, the added tables and notices. Owner: author (applies); evidence in A1.
2. **Stop the weekly-pioneer re-assignment after account release** (L1): keep the row with a null holder as `service_seats` does, or have the backfill skip weeks that were ever named; add a test that releases a winner, runs `BackfillWeeklyPioneers`, and expects no new winner and no new grant. Owner: dev loop.
3. **Measure the first grading and the entrypoint's six data steps on a production-sized copy before cutting 1.5.0** (A5), including the case of one member whose grading raises (it stops the boot). Owner: author with the dev loop.
4. **Track the deferred contract step and the version-2 duel check where the author reads them** (L5, L6): add the `active_title_*` DROP (a `safety_assured` migration in a release after 1.5.0) and the practice-flag check at the first merge of develop's duel tables to `deferred-work.md` or `RELEASING.md`. Owner: author.
5. **Mark 47.8's deferred entry `settled:` by 47.9's service filter** (A6, P7). Owner: author (a plan edit outside this retrospective's scope).
6. **Fix the `annonce_controller.test.ts` timer teardown** so `npm run test:js` exits 0 (L4); the entry already exists at `deferred-work.md:639`. Owner: dev loop.
7. **Add the missing coverage the plans name** (L3): a system test of the season recap's Committee section; a test that compares the four bundled native path configurations to the served ones; an in-browser look at "Mes indicateurs" and the star at phone width before the release. Owner: dev loop for the tests, author for the look.
8. **AGENTS.md edits** (P3, L2): put `rm -f tmp/migrated_schema.rb` into the schema regeneration command; add to Known pitfalls that a test must not mix a fixed instant with claims or timestamps on the real clock, and must hold at every hour of the day (the shapes of F1 and F2). Owner: author (applies).
9. **Settle the event and lock rule for nightly and weekly global rewrites** (A3): state in AGENTS.md or the architecture whether operations like `Compute*` and `Snapshot*` are exempt from "one event per operation" and from the bank-lock rule. Owner: author.
10. **Process rules for the next parallel build** (P1, P2, P4), to go into the launch prompt: the agent waits for its implementer before handing back; a restart is allowed only after the previous implementer is confirmed stopped; one test database name per runner; each lane gets a reserved migration version range taken from `date -u`, never ahead of the clock; plus a check in `bin/ci` for duplicate or future-dated migration versions. Owner: orchestrator (process); author decides the `bin/ci` check.
11. **Add a derived-data checklist to epic inception** (P6): small cohort, first run, late joiners, third-party names under privacy, backfill of a new achievement, announcement mechanism. Owner: author / `bmad-ticket` process.

## Acceptance verdict

**Accepted-with-open-items** (criteria declared; no human override; every ticket finished, so the unfinished-tickets rule does not force **rejected**).

Done-when against the evidence (plan Auto Run Results, commits, code re-read as noted; not re-run here):
1. Every active member wears the post of their highest grade wherever a title shows; no per-set title remains; a threshold rise lowers no grade: met (47.1 job test raises a threshold between two runs; 47.2 "the grep for the retired names returns nothing", one `Game::WornTitle` read for Moi, profiles, feed, trades and settings).
2. Promotion to grade 3 or more in the feed, lower only in the bell, first run silent with one Direction announcement: met (47.3 `Handlers::Promotions`, `GradeMembersJob` first-run marker; hardened by D1 and the stored-grade guard in 47.9).
3. Star opens with the profile's visibility, and only the owner sees Mes indicateurs: met (47.5 `ServiceStar.for(player, viewer)` returning nothing when the viewer may not see the profile; 47.6 `OwnMetricsPolicy`, tested on Moi and the owner's public page only).
4. Publishing a season names the Comité de direction on the recap and in one Direction entry, and the dethroned holder gets a private notice: met by unit and controller tests (47.7 `AwardSeats`, `Handlers::Nominations`, publish to job to seats to one entry chain test); the recap has no system test (L3a).
5. p97 without the top feat stays at grade 4; the week's first pioneer earns the achievement: met (47.4 `Services::FEATS`, `NameWeeklyPioneerJob`), subject to L1 for a released winner.

Open items that keep it from plain **accepted**, none blocking the criteria: spec reconciliation (action 1), the pioneer re-assignment on release (action 2), the unmeasured first grading and boot coupling (action 3), the deferred drop and version-2 check (action 4), unreliable JS gate (action 6), coverage and in-browser gaps (action 7). Closing the epic stays with the author after the release.

## Open questions

- **Data export.** Should grades, standings, snapshots, seats, notices and weekly pioneers appear in the player's data export, given that promotion feed entries already do (A4)? A yes adds an export section and tests per table.
- **Production cohort.** How many members are active today? Under 20 the first run grades nobody and posts nothing, so the reorganisation waits (47.9 residual risk: staging with fewer active members never grades; `GradeMembersJob.perform_now(minimum_cohort:)` is the only override). Does the author want a way to demo titles on staging and development?
- **Direction's mark.** The reorganisation and nomination entries show no byline because the pixel asset does not exist (47.3 Design Notes). Draw it, or keep the bylineless entry?
- **English copy.** The English lines of the promotion bell, the feed entries and the Committee are "ours" (47.3 Residual risks); the French is the author's verbatim. Does the author want to review the English before 1.5.0?
- **Version-2 duels and the Stratégie seat.** Should a version-2 duel count toward the seat (L5)? And may Stratégie grade 5, unreachable until someone has the 100-duel-wins unlock, open during the release-candidate window (47.4 Residual risks)?
- **Event rule** for the Compute*/Snapshot operations (action 9).

## Assumptions

Headless run; every choice made without the user:
- The epic reference resolved from the invocation's folder (`_bmad-output/initiative-gameble/tickets/epic-brotherhood-titles`) in the worktree `/home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles` (HEAD `e320f60d`); `tickets.py status <folder>` worked, but `status` with no folder failed ("no active initiative"), so the previous-epic order was read from `tickets.toml` (ids 46, 48, 47 listed last).
- `pending_tickets` is empty: all nine tickets are `status: built`. Their `state: review` is taken as finished by the build per the workflow's definition; none was marked done here.
- Machine verdict: **accepted-with-open-items**, from the declared criteria and the named open items; no human decision was available and none is recorded as overriding it.
- Process facts marked "reported" come from the orchestrator's brief for this run (2026-12-02) and could not be tied to a file in the tree; the findings P1-P4 keep them apart from plan-sourced facts.
- The `bmad-review` skill was not invoked; the lenses were re-run by hand on a narrowed scope (see Diff-scope lenses). L1 and L2 are by reading and grep, not executed.
- Each action item above is a proposal; the owners are suggestions. No ticket was created, no plan or story edited, no status changed.

## Follow-up of 2026-12-22

The epic is in production since v1.5.0. Each action item, checked against the code of that day:

1. Done: AD-64 and AD-65 say what is built (first run, thresholds of at least 1, cohort of 20, vacant seats as rows, weekly pioneers, members a viewer may not see).
2. Done earlier: a released pioneer keeps the week's row without a player.
3. Moot: the first grading ran in production; no later release repeats it.
4. Done: `DropTheSetTitlesColumns` drops `active_title_*`. The version-2 duel question is moot, the shooting duel left the code.
5. Not done: the 47.8 plan still lacks its `settled:` line; it changes nothing.
6. Done earlier: `annonce_controller.ts` drops its timer and its state on disconnect.
7. Done: the recap's Committee section has a controller test, the bundled native path configurations are compared with the served ones, and the profile and the star were looked at in a browser at 390 px.
8. Open: the two AGENTS.md edits, for the author.
9. Open: whether nightly rewrites are exempt from the one-event rule, for the author.
10. and 11. Process notes, kept here.

The service records are in the data export, and the legal page now names them. The Direction's feed entries still carry no pixel mark, and the author has not reviewed the English lines.
