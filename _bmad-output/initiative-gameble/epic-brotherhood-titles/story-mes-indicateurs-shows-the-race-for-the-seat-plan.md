---
title: 'Mes indicateurs shows the race for the seat'
type: 'feature'
ticket: '8'
created: '2026-12-02'
status: 'built'
baseline_revision: 'b5f8c87b032f68c3855f6bd27ee713d9b7ebfc01'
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
      Every owner GET of Moi or the own profile runs the all-services SeatRace union query and keeps one service.
    evidence: |-
      Race.for calls SeatRace.call(from:, to:) which computes the five services in one SQL over sets, ledger, trades, discoveries and duels, uncached. Production volume is small (a few dozen members) and the planner may push the window predicate into the union, but the cost was not measured. Settle with EXPLAIN ANALYZE on a production-sized copy; the fix is a services filter on SeatRace (which the award does not need) or a short cache keyed by the window start.
    location: >-
      app/domains/game/app/queries/game/own_metrics/race.rb:9
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** The owner's panel "Mes indicateurs" shows grades, conditions, mutation and evolution, but not the one thing a grade never protects: the season race for the service's seat. The member cannot see who leads, who is behind, or by how much.

**Approach:** `Game::OwnMetrics.for` gains a `race`, built by a new collaborator `Game::OwnMetrics::Race` that calls `Game::SeatRace` (the ranking the seat award uses) over the running season's window, for the focus service. The panel renders it as a "Course au Comité" card: the number one, the member and the member behind, with the gaps.

## Boundaries & Constraints

**Always:**
- Reuse `Game::SeatRace.call(from:, to:)`; never re-implement its ranking, its candidate rule or its tie-break. Window: `from` = `Catalog::PublishedSeason.call&.published_at` (nil when no season is published), `to` = the `now:` already passed to `OwnMetrics.for`. This is the window `Game::AwardSeats` will use at the next publication (previous = the latest published season). The race closes at the publication of season `(Catalog::Season.published.maximum(:number) || 0) + 1`.
- Race service = the focus service of `OwnMetrics` (worn service, else best percentile). `Race` is a `Data` in `app/domains/game/app/queries/game/own_metrics/race.rb` (`Race.for(player, focus, now:)`), exposed as `Metrics#race` (always present on a measured member). Fields: `service`, `closing_season`, `state`, `entries`, `ahead_gap`, `behind_gap`. States:
  - `:ineligible`: the focus grade is nil or below `SeatRace::SEATED_GRADE`; `SeatRace` is not called, no entries.
  - `:vacant`: grade 3+ and the service's standings are empty; no entries.
  - `:outside`: grade 3+, standings exist, the member is not in them (no figure counted this season); entries = the number one only.
  - `:running`: the member is in the standings; entries = number one, the member, the member behind, deduplicated and in rank order (the member is the number one: entries = member, member behind; last: no behind).
- An entry is `Data(rank, player, figure, me)`; `rank` is the 1-based position in `SeatRace`'s list, `figure` its figure (the season figure, integer), `player` the `Accounts::Player` (one query for the shown ids), `me` true for the owner. Gaps are figure differences: `ahead_gap` = number one's figure minus the member's (nil when the member leads or is outside), `behind_gap` = the member's minus the one behind (nil when nobody is behind). A gap of 0 is a tie decided by `SeatRace`'s order.
- Verify line: the ranks, figures and gaps the panel shows equal what `Game::AwardSeats` computes at that moment. A test seeds a season, reads the race with `now:`, then awards the seat of a season published at that same instant and asserts the holder is the race's number one and the ranks and gaps equal `SeatRace.call(from:, to:)`.
- Rendering: a section `own-metrics__race` after the "next grade" section and before the evolution, shown at every grade (grade 5 too), only inside the existing panel (owner only; nothing new on any other page). Heading kicker `h3.own-metrics__kicker` "Course au Comité, <service>", the closing line, then by state: the ranked list (`ul`; each `li` shows the rank, the name or "Vous", an `aria-hidden` SVG bar whose `rect` width is the figure over the number one's, as an attribute and never a `style`, and the figure with its unit through `service_stars.figures.<service>` with `count`), a basis line, and the gap lines; the owner's `li` carries `own-metrics__racer--me`. The rank is also spoken ("Rang n" in a `visually-hidden` span). Names are `Accounts::PersonaName.clean(persona_name)`, else `t("feeds.show.nameless")`. No link and no token on other members. The card does not use the class `own-metrics__card`, so the existing card counts stay; its CSS joins the card selectors.
- Gap lines: member not number one → `ahead` ("<name> a <gap> d'avance sur vous."); member with someone behind → `behind` ("<name> est à <gap> derrière vous."); a gap of 0 → `tied` instead ("À égalité avec <name> : le plus ancien dernier relevé passe devant."); member alone in the list → `alone`. Gaps carry the service's unit.
- Copy for both locales under `own_metrics.race.*`: `title`, `closing`, `basis`, `ineligible`, `vacant`, `outside`, `you`, `rank`, `ahead`, `behind`, `tied`, `alone`. French (vous, tone of `brotherhood-tone.md`): title "Course au Comité, %{service}" (service from `service_stars.services`), closing "Clôture à la publication de la saison %{number}.", basis "Chiffres de la saison, membres du grade 3 et plus dans ce service.", ineligible "Le siège de ce service se dispute à partir du grade 3.", vacant "Personne n'est encore en course : le siège est à prendre.", outside "Vous n'êtes pas encore en course : rien n'est compté pour vous dans ce service cette saison.", you "Vous", rank "Rang %{rank}". English: "Race for the Executive Committee, %{service}", "Closes when season %{number} is published.", "Season figures, members of grade 3 or more in this service.", "The seat of this service is contested from grade 3.", "Nobody is in the race yet: the seat is up for grabs.", "You are not in the race yet: nothing counted for you in this service this season.", "You", "Rank %{rank}", "%{name} is %{gap} ahead of you.", "%{name} is %{gap} behind you.", "Level with %{name}: the older last count goes first.", "You are alone in the race.". French for the last four: ahead "%{name} a %{gap} d'avance sur vous.", behind "%{name} est à %{gap} derrière vous.", tied "À égalité avec %{name} : le plus ancien dernier relevé passe devant.", alone "Vous êtes seul en course." None needs a plural form (the unit is inside `%{gap}`). Use the French narrow no-break space before a colon as the neighbouring keys do.
- Stylesheet: extend `app/frontend/styles/own-metrics.css` (tokens only, under its 500-line limit, phone layout under 720px: rank, name and figure on one row, the bar on the next).
- A GET writes nothing; `ReadOnlyRequestsTest` and the controller's written-statements test stay green. `Game::SeatRace`, `Game::AwardSeats`, `Game::ServiceStar` and the live tables are not changed.

**Never:** a new screen, a new route, a new write, a second ranking, stored race standings, a `style` attribute, a database id in HTML, a planning id or restating comment in code, a file over its size limit.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Running, middle | grade 3 in exploration, ranks 1 A (412), 2 me (328), 3 B (316) | rows 1 A, 2 Vous, 3 B; ahead gap 84, behind gap 12 | none |
| Number one | me first with B behind | rows 1 Vous, 2 B; no ahead line; behind line | none |
| Last | me last of several | rows 1 leader, me; no behind line | none |
| Alone | me the only candidate | one row, "alone" line | none |
| Tie | me and B level, B's last count earlier | B ranked above me, gap 0, `tied` line | none |
| Below grade 3 | grade 2 or none in the service | `ineligible` line, no list | none |
| Nobody | grade 3, no candidate | `vacant` line | none |
| Not counted | grade 3, figure 0 in the window | number one only plus `outside` line | none |
| Season window | an event before the latest publication | not counted | none |
| Equals the award | race read at `now`, season published at `now` | `AwardSeats` seats the race's number one | none |
| Grade 5 | highest grade | no next conditions, the race still shows | none |
| Not measured | no standing | one "not measured" line, no race | none |
| Other viewers | friend, stranger, signed out | no panel, so no race | none |

</intent-contract>

## Code Map

- `app/domains/game/app/queries/game/seat_race.rb` -- `SeatRace.call(from:, to:)` returns `{ service => [Standing(player_id, figure, last_counted_at)] }` ordered as the award does; `SEATED_GRADE` = 3. Reuse, do not change. Its test is `test/domains/game/seat_race_test.rb` (copy its seeding style).
- `app/domains/game/app/operations/game/award_seats.rb`, `test/domains/game/award_seats_test.rb` -- the award; use it in the equality test (`previous_publication` is the latest published season below the new one).
- `app/domains/game/app/queries/game/own_metrics.rb` -- add `:race` to `Metrics` and build it from `focus`; siblings in `own_metrics/` (`conditions.rb`, `mutation.rb`, `evolution.rb`) show the collaborator style (`module`, `Data`, `self.for`, `private_class_method`).
- `app/domains/catalog/app/queries/catalog/published_season.rb` (`PublishedSeason.call`), `Catalog::Season.published` -- window and closing season.
- `app/views/public_profiles/_metrics.html.erb` -- add the race section between the next-grade section (which is skipped at grade 5) and the evolution; a new partial `app/views/public_profiles/_metrics_race.html.erb` (and `_metrics_racer.html.erb` if needed).
- `app/helpers/own_metrics_helper.rb` (about 150 lines) -- gap and name helpers, bar width; `service_stars_helper.rb#service_star_figure` shows the unit key usage; `app/helpers/season_allocations_helper.rb` names a member with `Accounts::PersonaName.clean(...) || t("feeds.show.nameless")`.
- `app/frontend/styles/own-metrics.css` (342 lines) -- `.own-metrics__card`, `__status`, `__note`, the phone block at the end.
- `config/locales/en.yml`, `fr.yml` -- `own_metrics:` block (alphabetical keys, `race:` goes between `mutation` and `rise`); `service_stars.figures.*` (plural keys with `zero`).
- Tests to extend: `test/domains/game/own_metrics_test.rb` (helpers `stand`, `snapshot`, `metrics`, constant `NOW`), `test/controllers/own_metrics_controller_test.rb` (`measure`, `panel`, `written_statements`), `test/helpers/own_metrics_helper_test.rb`, `test/system/own_metrics_test.rb`, `test/support/active_titles.rb`, `test/support/service_grades.rb`.
- Docs to touch: none required; if `docs/design-system.md` lists the panel's pieces, add the race card there.

## Tasks & Acceptance

**Execution:**
- [ ] `app/domains/game/app/queries/game/own_metrics/race.rb`, `own_metrics.rb` -- the race read model and `Metrics#race`
- [ ] `app/helpers/own_metrics_helper.rb` -- name, bar width and gap-line helpers
- [ ] `app/views/public_profiles/_metrics.html.erb`, `_metrics_race.html.erb` -- the section and its states
- [ ] `app/frontend/styles/own-metrics.css` -- list, bar and phone layout
- [ ] `config/locales/en.yml`, `config/locales/fr.yml` -- copy, both locales; run `i18n-tasks missing`
- [ ] tests: `test/domains/game/own_metrics_test.rb` (every matrix row incl. equality with `AwardSeats`), `test/controllers/own_metrics_controller_test.rb` (rendered states, no ids, no write, no race for others), `test/helpers/own_metrics_helper_test.rb`, `test/system/own_metrics_test.rb` (race card on desktop and phone, no `style` attribute, no overflow)

**Acceptance Criteria:**
- Given a grade 3 member with a figure this season, when they open Moi or their own profile, then the panel lists the number one, themselves and the member behind with ranks and gaps equal to `SeatRace` for the window since the latest publication.
- Given a season published at the instant of the read, when `AwardSeats` runs for it, then the seat goes to the number one the panel showed.
- Given a member below grade 3 in their service, when the panel loads, then it says the seat is contested from grade 3 and lists nobody.
- Given any GET of the owner's pages, then nothing is written, and no other viewer sees the race.

## Implementation Notes

- Tests: the implementer uses the `gameble_test_w478b` database for the Ruby suite (`DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w478b`, `PARALLEL_WORKERS=4`); the parent session uses `_w478`; system tests use `_w478_sys` with `CHROME_BIN=/usr/bin/chromium`, only the touched file. Work only in `/home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles-47-8`; never commit, fetch or push; never touch `config/*.key`; if the rtk hook refuses git, use `/usr/bin/git`.

## Plan Change Log

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 21 findings — high 0, medium 3, low 12, false 6, maybe-false 0 (one patch applied, one deferral shared by three rows, the rest rejected)
- findings:
  - Blind hunter
    - `[medium]` `[defer]` all-services SeatRace per GET, uncached — real cost, unmeasured at production volume; recorded in `deferred` as medium (unverified) with what settles it.
    - `[false]` `[reject]` `fetch(focus.service)` can raise KeyError — SeatRace returns every `Services::KEYS` key.
    - `[false]` `[reject]` division by zero in `race_bar_width` — SeatRace keeps only figures of at least 1 (`HAVING SUM >= 1`), so the leader's figure is never 0.
    - `[low]` `[patch]` the single tied line does not say who wins the tie-break on either side — split into `tied_ahead` and `tied_behind` in both locales, helper and tests; also reported by the edge hunter.
    - `[low]` `[reject]` "X is N ahead of you" read as the member directly above — the leader is the row shown first and the statement is true.
    - `[low]` `[reject]` duplicated `count_sets`/`rival` test fixtures and large set ids — tests only, no named divergence; the ids pass the bigint column.
    - `[low]` `[reject]` flaky visitor system test changed to a named session — a fix to a defect on the baseline, kept.
    - `[low]` `[reject]` uppercase kicker assertion — the existing assertions of the same file read the same way.
    - `[low]` `[reject]` SVG height and CSS magic values repeated, selector in two rule groups, dense one-liner — cosmetic.
    - `[low]` `[reject]` aria-hidden bars, row 2 grid placement, "seul" masculine, closing line under the ineligible note — the text values carry the information; copy was fixed in the plan.
  - Edge case hunter
    - `[low]` `[reject]` an owner inactive 30 days reads "nothing counted for you" — the live standings that make the owner measured are rewritten nightly and a claim makes the owner active again; the window is at most a day and the fix adds a state.
    - `[medium]` `[defer]` per-GET full SeatRace scan — same root cause as the blind hunter's.
    - `[false]` `[reject]` a standing's player deleted between the two reads raises KeyError — the ranking only holds active, undeleted members and the lookup runs milliseconds later.
    - `[low]` `[reject]` closing season and window from two reads — a publication between them is a single-request skew.
    - `[false]` `[reject]` published season with nil `published_at` — published seasons carry it and the award relies on the same.
    - `[low]` `[patch]` tie text — see above.
    - `[false]` `[reject]` the alone line fires only on one entry — entries collapse to one only when the member is the only candidate.
    - `[low]` `[reject]` huge set ids in the system test — see above.
  - Verification gap
    - `[low]` `[reject]` inactive grade 3 member told "outside" — see the edge hunter's row.
    - `[medium]` `[defer]` per-GET SeatRace cost — same as above.
  - Intent alignment
    - `[false]` `[reject]` descriptive readings: the diff reads the intent as the seat award's own ranking over the running season for the focus service; the equality is asserted at the query layer against AwardSeats, and the rendered text is asserted for known fixtures; the window ends at the read instead of at the next publication, which is inherent to "at that moment".

## Verification

**Commands:**
- `bin/rails test test/domains/game/own_metrics_test.rb test/controllers/own_metrics_controller_test.rb test/helpers/own_metrics_helper_test.rb` -- expected: pass
- `bin/rails test test/system/own_metrics_test.rb` -- expected: pass
- `bundle exec rubocop`, `bundle exec packwerk check`, `bundle exec i18n-tasks missing`, `npm run format:check`, `npm run lint:css`, `script/check_planning_references`, `script/check_file_sizes`, `bin/rails zeitwerk:check` -- expected: clean

## Auto Run Result

- Summary: the owner's panel shows "Course au Comité" for the focus service: the number one, the member and the member behind with ranks, figures and gaps, read through `Game::SeatRace` over the window since the latest published season (the window the next award uses), with states for below grade 3, nobody, and not counted.
- Files: `app/domains/game/app/queries/game/own_metrics/race.rb` (read model), `own_metrics.rb` (`Metrics#race`), `app/helpers/own_metrics_helper.rb` (names, bar, gap lines), `app/views/public_profiles/_metrics.html.erb`, `_metrics_race.html.erb`, `_metrics_racer.html.erb`, `app/frontend/styles/own-metrics.css`, `config/locales/en.yml` and `fr.yml`, and tests in `test/domains/game/own_metrics_test.rb`, `test/controllers/own_metrics_controller_test.rb`, `test/helpers/own_metrics_helper_test.rb`, `test/system/own_metrics_test.rb` (which also moves one flaky visitor check to its own session).
- Review: thorough, four lenses; 1 patch applied (tie wording split in two), 1 item deferred (all-services SeatRace cost per GET, medium unverified), every other finding rejected with its reason in the triage log.
- Follow-up review recommended: false (no high patched, one low patched).
- Verification: full `bin/rails test` 7070 runs, 0 failures; own-metrics, controller, helper and read-only tests re-run after the patch (73 runs, 0 failures); `test/system/own_metrics_test.rb` 5 runs, 0 failures; rubocop, packwerk, i18n-tasks missing, format:check, lint:css, check_planning_references, check_file_sizes, zeitwerk:check clean; vitest 1628 passed.
- Residual risks: SeatRace cost per owner GET unmeasured at production volume; an owner inactive for 30 days reads "not in the race" for up to a day.
