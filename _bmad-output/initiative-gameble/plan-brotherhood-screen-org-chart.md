---
title: 'La Confrérie screen: the Organigramme tab'
type: 'feature'
ticket: ''
created: '2026-12-14'
status: 'built'
baseline_revision: '43515cc69'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context:
  - '{project-root}/docs/design-system.md'
  - '{project-root}/_bmad-output/initiative-gameble/ux-gameble/mockups/brotherhood-screen/Main.dc.html'
  - '{project-root}/_bmad-output/initiative-gameble/ux-gameble/mockups/brotherhood-screen/Phone.dc.html'
  - '{project-root}/_bmad-output/initiative-gameble/spec-gameble/brotherhood-titles.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Titles exist but no screen shows the Brotherhood as an organisation: who works where, who sits on the Committee, and how much each member brings this season. The author wants that view to raise engagement.

**Approach:** Fill the Organigramme tab of the La Confrérie screen (left as an empty state by the header-and-tabs plan) with "Votre poste", the Direction and the Comité de direction, one column per service, and the members without a post, as the mockup draws them.

## Boundaries & Constraints

**Always:**
- "Votre poste" (signed-in player only): avatar, post title big (`profile_title_text`), "Service <name>" under it; then three figures, value first: the player's season figure in that service (unit from `service_star_figure` wording), their share of the service's season total in %, their rank in the seat race with "à N du 1er" (gap to the first; when first, the gap to the second); a link "Mes indicateurs" to their profile's metrics panel. Below grade 3 the rank reads that the race opens at grade 3. A player with no post reads "Sans poste" and keeps the link. Seat holders read their seat title.
- The Direction: a small faceless box, line "Identité secrète" (author's copy).
- Comité de direction: one card per service in `Services::KEYS` order for the latest season's seats (`Game::Committee`): gold card (avatar, name, seat title) linking to the holder's service star; a vacant seat is a ghost card (transparent, dashed `--color-gold-deep` border, muted text, a dashed "?" square, "Poste vacant", the seat title).
- One column per service: kicker name, "N en poste", the service's season total and unit, then members wearing that service's post (seat holders excluded, they sit above), grouped by grade from 5 to 2, each group headed by the post title and its count when > 1, each member a link (avatar, name, season figure) to their service star, sorted by season figure descending. The viewer's row is highlighted and named "Vous". A member whose profile the viewer cannot see shows as "Membre discret", unlinked.
- Members counted: active members (`DailyBonusClaim.of_active_members`), banned, deleted and bots excluded; a dormant post never shows (as `WornTitle`).
- "Sans poste · N membres": active members with no grade, as small avatars (at most 24, then "+N"), no line of text.
- "Season" = from `Catalog::PublishedSeason.call.published_at` to now, as `OwnMetrics::Race`.
- Desktop: five columns under the Committee with the connector lines; phone (< 720px): Committee as a list of rows, then the service panels stacked. Inside the tab panel blocks have no border of their own.
- Copy in vous, en.yml and fr.yml both.

**Never:**
- No new grading rule, threshold, job or table; reads only.
- No change to the header, the tabs, the inventory or the hub panel.
- No "contribution from other services" line (removed by the author).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| No seats yet | no `ServiceSeat` row | five ghost cards | — |
| Private member | profile not visible to viewer | "Membre discret", no link, figure shown | — |
| Visitor | signed out | no "Votre poste"; rest shown with visibility for a visitor | — |
| Empty service | nobody wears its post | column with total and no group | — |
| Seat holder | holds the Archives seat | in the Committee card only | — |
| No published season | `PublishedSeason` nil | figures from the epoch, like the seat race | — |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/queries/game/seat_race.rb` -- per-player season figures; add a `grade:` keyword (default `Services::SEATED_GRADE`) so the chart can read grade ≥ 2 members.
- `app/domains/game/app/queries/game/service_figures.rb` -- `counted(services)`: SQL branches; the service totals are `SUM(amount)` over it in the season window, all players.
- `app/domains/game/app/queries/game/worn_title.rb` -- `rows`/`held_title`: worn service, grade, current seat, active flag; reuse its SQL rather than a second definition of a post.
- `app/domains/game/app/queries/game/committee.rb` -- seats with visibility already applied.
- `app/domains/game/app/queries/game/own_metrics/race.rb` -- the viewer's rank and gaps (`Race.for`, `ahead_gap`); `own_metrics.rb#focus_row` picks the service.
- `app/helpers/profile_titles_helper.rb`, `app/helpers/service_stars_helper.rb`, `app/helpers/avatars_helper.rb` (`player_avatar`, `preload_avatars`) -- titles, figure wording, avatars, star links (`brother_services_path`).
- `app/controllers/grand_inventories_controller.rb`, `app/views/grand_inventories/show.html.erb` -- the chart tab from the previous plan; render the chart there, load its data only for that tab.

## Tasks & Acceptance

**Execution:**
- [ ] `app/domains/game/app/queries/game/org_chart.rb` -- one read: seats, columns (service, total, grade groups of members with figures), unposted members, for a viewer -- keeps the view plain.
- [ ] `app/domains/game/app/queries/game/seat_race.rb` -- `grade:` keyword.
- [ ] `app/domains/game/test/org_chart_test.rb` -- every matrix row, the grouping and sort, the exclusions.
- [ ] `app/views/grand_inventories/_org_chart.html.erb` (+ `_org_place`, `_org_committee`, `_org_service` partials, each under 300 lines) -- the tab's markup.
- [ ] `app/frontend/styles/org-chart.css` -- columns, connectors, gold and ghost seats, phone stacking; tokens only.
- [ ] `config/locales/en.yml`, `fr.yml` -- all strings, French plurals with `zero`.
- [ ] `test/controllers/grand_inventories_controller_test.rb` -- chart tab HTML for a player, a visitor and a private member; `test/system/grand_inventory_test.rb` -- one desktop and one phone smoke check of the chart.

**Acceptance Criteria:**
- Given a graded player, when they open the Organigramme tab, then "Votre poste" shows their post, season figure, share and race place, and their row is highlighted in their service's column.
- Given a member, when the viewer clicks their name in a column, then their service star opens as it does from a title.

## Implementation Notes

Another session is editing this working tree at the same time (`library/*`, `collection-goals.css`, `friends/*`, invite links, referral code, their hunks in `en.yml`/`fr.yml`, `db/schema.rb`): leave those files and hunks alone and commit nothing. The header-and-tabs plan is built (commit 43515cc69): the chart tab renders `EmptyStateComponent` with `grand_inventories.show.chart_empty`; replace it and drop that key.

## Plan Change Log

## Review Triage Log

### Pass 1 (quick) — high 0, medium 1, low 3, false 0, maybe-false 0; 1 rejected
- medium · patch · `org_race_line` showed "not yet in the race" for a grade-3+ player in a service nobody has counted yet (`OwnMetrics::Race` returns `:vacant`). Patched: a "seat open" line, with a test.
- low · patch · the share label did not name the service, unlike the mockup ("de la Bourse cette saison"). Patched: one key per service.
- low · patch · the Committee heading in gold and the unposted heading in grey broke the design system's kicker rule. Patched: both are standard kickers; the gold stays on the seat cards.
- low · patch · the exclusions test had no deleted member, and its bot assertion could never fail. Patched.
- low · rejected · the chart heading drops the mockup's "· saison N". Which number to show (the published season or the one whose publication closes the race) is not settled, and the header already gives the week; left for the author.

## Verification

**Commands:**
- `bin/rails test app/domains/game/test/org_chart_test.rb test/controllers/grand_inventories_controller_test.rb` -- green
- `bin/rails test test/system/grand_inventory_test.rb` -- green
- `bin/ci`, `bin/rails zeitwerk:check`, `bundle exec packwerk check` -- green
