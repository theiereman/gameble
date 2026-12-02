---
title: 'Clicking a title opens the service star'
type: 'feature'
ticket: '5'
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
deferred: []
---

<intent-contract>

## Intent

**Problem:** A title chip is plain text. Nobody can see where a member stands in each service, and no stored percentile exists to show (`game_service_standings` was left to this story).

**Approach:** The nightly job also replaces each active member's standing per service (figure, percentile). `Game::ServiceStar.for(player, viewer)` reads standings and grades, nothing when the viewer may not see the profile. A GET `brothers/:token/services` renders the star (server-drawn five-branch radar plus a readable table). Every title chip whose owner the viewer may see becomes a link to it, opened in place in a `BottomSheetComponent` (dialog on desktop, bottom sheet on a phone) whose turbo-frame loads the link.

## Boundaries & Constraints

**Always:**
- Standing: one row per active member and service (`ServiceMeasures` members only), replaced every night after the thresholds. `percentile` = floor(100 × members of that service with a strictly lower figure ÷ active members), integer 0–99; shown as "top n %" with n = 100 − percentile (1–100). Same figures as `Measure#figures`.
- Visibility is `Game::Visibility.visible?(viewer, owner)` (default `staff_sees_all: true`), the public profile's rule. Not visible (private, friends-only non-friend, banned, deleted, unknown token) → the page answers the existing `public_profiles/unavailable` 404, and the chip stays a plain `span`. The chip is a link only where its owner is visible to the viewer.
- Star content, top to bottom (mock section 2 of `ux-gameble/.working/profile-titles-stats-star.html`): kicker "Poste dans la Confrérie" / "Post in the Brotherhood" (the sheet's title); heading = the worn title's text (`profile_title_text`), "Aucun poste" / "No post" when none; under a post, "Service de …" of the worn service; the radar; then a table, one row per service in `Services::KEYS` order: service name, post at its grade or "Aucun poste", the figure in words, "top n %", and a thin `GaugeComponent` (lit = `GaugeComponent.lit(percentile, 100)`). The worn service's branch, dot, label and row are gold.
- Radar: inline `<svg role="img">` drawn by ERB from a helper's coordinates (viewBox `-70 -6 440 312`, centre 150,150, radius 104, archives at the top then clockwise, rings at 25/50/75/100 %, branch length = percentile). Its `aria-label` is a sentence composed from the figures ("Archives : top 28 %, Bourse : top 60 %, …"). No `style` attribute anywhere; no markup built in script.
- A member with no standing rows (inactive, new, or before the first night) shows the heading and one line "Pas encore de relevé pour ce membre." / "Not measured yet." instead of radar and table.
- Chip link: `href` = `brother_services_path(token:)`, `aria-haspopup="dialog"`, `aria-label` "Voir les services de %{name}" / "See %{name}'s services" (`public_profile_title`), and `data-bottom-sheet-opens="service-star-sheet"` except in the Hotwire Native app (plain link there). Where no sheet is on the page (landing), the link opens the star as a page.
- In-page sheet `service_stars/_sheet` on: feed (`feeds/show`), public and own profile (`public_profiles/_profile`), friend profile, trades (`trades/_screen`), fortune register (its player cards). Opening it sets its frame's `src` to the opener's href (Turbo loads it); stale content is hidden while the frame is `[busy]`; after load, focus moves to the star's heading (EXPERIENCE: arrival on the title). Close button and Escape close it (already in the sheet).
- No database id in URLs, DOM ids, frame ids or HTML; the frame id is `service-star`.
- Both locales for every string; French plural keys with `zero`; U+202F before `:` in French (`test/config/french_typography_test.rb`).
- Worktree: only `/home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles`. Every test command: `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w475b PARALLEL_WORKERS=4`; system tests `CHROME_BIN=/usr/bin/chromium DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w475_sys`, only the files touched. Migration timestamps from `20261203100000`. Never commit, never fetch/push, never touch `config/*.key`.

**Never:** seats or "Comité de direction" (no seats exist yet); weekly snapshots, Mes indicateurs, next-grade conditions; a chip link in settings or on the Moi title opener; a percentile computed per request; a new event.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Standings | 4 active members, archives figures 0,0,3,7 | percentiles 0,0,50,75 | — |
| Public post | member archives 2, public, standings | star: "Archiviste junior", "Service des Archives", archives row gold | — |
| Private | owner `private`, viewer another player | chip plain text; GET star 404 | unavailable page |
| Friends-only | owner `friends_only`; viewer friend / stranger | 200 / 404 | — |
| Owner | own Moi band chip | opens own star | — |
| Staff viewer | moderator views a private member | 200 (as the profile) | — |
| Banned owner | non-staff viewer | 404 | — |
| Unmeasured | no standing rows | heading + "not measured yet" line, no radar | — |
| Staff title | moderator wearing "Officier" | heading "Officier", no service line, no gold branch | — |
| Signed out | public owner, from the landing feed | star page renders | — |

</intent-contract>

## Code Map

- `db/migrate/20261202120000_create_game_service_grades.rb` -- pattern for the new table (SERVICES check, player FK to `accounts_players`, unique `[player_id, service]`).
- `app/domains/game/app/models/game/services.rb` -- add `Services.percentiles(figures)` (pure; sorted + `bsearch_index` for the count below) beside `thresholds`.
- `app/domains/game/app/operations/game/compute_service_thresholds.rb` -- pattern (`ApplicationOperation`, one transaction, no event). New `compute_service_standings.rb` replaces all rows (`delete_all` + `insert_all!`).
- `app/domains/game/app/jobs/game/grade_members_job.rb` -- call the standings operation right after the thresholds.
- `app/domains/game/app/operations/game/release_player.rb:20` -- delete standings beside grades. `test/controllers/accounts_controller_test.rb:37` maps player-keyed tables to delete-dialog copy: add `game_service_standings` like `game_service_grades`.
- `app/domains/game/app/queries/game/worn_title.rb` -- `WornTitle.call` gives the heading (`Post`/`Staff`/nil).
- `app/domains/game/app/models/game/visibility.rb` -- `visible?`.
- `app/controllers/public_profiles_controller.rb` -- pattern: `include PublicRead`, `authorize :page, :show?`, `Accounts::PlayerByToken`, `render "public_profiles/unavailable", status: :not_found`.
- `config/routes.rb:159` -- add `get "brothers/:token/services" => "service_stars#show", as: :brother_services` with the same token constraint.
- `app/controllers/own_profile_sheets_controller.rb`, `app/views/own_profile_sheets/show.html.erb` -- pattern for a sheet shown as a page (`layout "sheet"`, `BottomSheetComponent page: true`).
- `app/components/bottom_sheet_component.rb` / `app/frontend/controllers/bottom_sheet_controller.ts` -- the sheet; `openFrom` opens on `a[data-bottom-sheet-opens=<id>]` and calls `preventDefault` (so a `data-turbo-frame` link would not load). Add an optional `frame` target: in `openFrom`, `if (this.hasFrameTarget) this.frameTarget.src = opener.href`; on the frame's `turbo:frame-load`, focus the loaded `[data-bottom-sheet-arrival]` element when the sheet is open. Keep the file under 400 lines.
- `app/helpers/profile_titles_helper.rb` -- `active_title_tag(title, class_name:, star: nil)`: with `star:` (the owner player) render the link above, else the current span.
- Call sites: `app/views/public_profiles/_summary.html.erb:20` (`star: owner`), `public_profiles/summary.html.erb:10` (`star: @owner`), `friend_profiles/show.html.erb:11` (`star: @owner`; the page already requires visibility), `trades/_side.html.erb:14` (new local `star:`; `trades/_board.html.erb` passes `trade.friend` when `Game::Visibility.visible?(current_player, trade.friend)` and `current_player` for the own side), `app/helpers/feed_helper.rb` `feed_name` (`star: player if links`; entries are already visibility-filtered) and `feed_sale_buyer` (`star:` only when `Game::Visibility.visible?(viewer, item.player)`, since sale buyers are not filtered). `settings/_profile_summary` and `own_profiles/_title_opener` unchanged.
- `app/frontend/styles/profile-title.css` -- link variant of the chip (accent, focus-visible ring, hover); `feed.css:155` `.feed__rank` keeps working.
- `app/components/gauge_component.rb` -- the thin bar.
- `test/system/service_titles_test.rb`, `test/support/active_titles.rb` (`wear_post`) -- extend.

## Tasks & Acceptance

**Execution:**
- [ ] `db/migrate/20261203100000_create_game_service_standings.rb` -- `game_service_standings` (player FK, service, figure bigint ≥ 0, percentile smallint 0–99, timestamps; unique player+service; service check). Regenerate `db/schema.rb` (Verification).
- [ ] `app/domains/game/app/models/game/service_standing.rb`, `services.rb` (`percentiles`), `operations/game/compute_service_standings.rb`, `grade_members_job.rb`, `release_player.rb` -- store standings nightly.
- [ ] `app/domains/game/app/queries/game/service_star.rb` -- `ServiceStar.for(player, viewer)` → nil unless visible, else `Star(title, worn_service, rows)` with `Row(service, grade, figure, percentile)` (grade nil below 2; figure and percentile nil without a standing); `Star#measured?`.
- [ ] `config/routes.rb`, `app/controllers/service_stars_controller.rb` (GET only, `PublicRead`, `authorize :page, :show?`, `layout "sheet"` for a full visit), `app/views/service_stars/show.html.erb` (`BottomSheetComponent page: true` holding `turbo_frame_tag "service-star"` with `_star`), `_star.html.erb`, `_radar.html.erb`, `_sheet.html.erb`, `app/helpers/service_stars_helper.rb` (radar geometry, figure words, top share, aria sentence).
- [ ] `profile_titles_helper.rb`, `feed_helper.rb`, the views in the Code Map, and the sheet render on the six screens -- chips open the star.
- [ ] `bottom_sheet_controller.ts` -- frame target and arrival focus.
- [ ] `app/frontend/styles/service-star.css` (imported like the other screen sheets), `profile-title.css` -- styles from mock section 2 with design tokens.
- [ ] `config/locales/fr.yml`, `en.yml` -- `service_stars.*`: kicker, open label, no_post, unmeasured, table caption and headers, service names (fr Archives/Bourse/Échanges/Exploration/Stratégie; en Archives/Exchange/Trades/Exploration/Strategy), "Service des Archives / de la Bourse / des Échanges / de l'Exploration / de la Stratégie" and "Archives / Exchange / Trades / Exploration / Strategy service", figures with zero/one/other ("%{figure} set complété(s)", "PiCoin(s) de chiffre d'affaires", "échange(s)", "découverte(s)", "duel(s)"; en "set(s) completed", "PiCoin(s) of turnover", "trade(s)", "discovery/discoveries", "duel(s)"), "top %{share} %", radar sentence.
- [ ] Tests: `test/domains/game/services_test.rb` (percentiles row of the matrix, ties, single member); `test/domains/game/grade_members_job_test.rb` (standings written for active members, replaced on rerun, inactive member's rows gone); `test/domains/game/service_star_test.rb` (visibility rows, rows and grades, unmeasured, staff title); `test/controllers/service_stars_controller_test.rb` (matrix rows public, private, friends-only, staff viewer, banned, signed out, unknown token; the page holds no db id; percentages shown equal `ServiceStar`'s); `test/helpers/service_stars_helper_test.rb` (radar points at 0 and 100 %, aria sentence) and `profile_titles_helper_test.rb` (link vs span); `test/controllers/active_title_display_test.rb` or the trades/feed controller tests (private friend's chip is a span; a sale buyer who is private has a span); `delete_player_test.rb` (standings go); `test/system/service_titles_test.rb` (open from the feed and from a public profile: sheet shows heading, five rows, "top n %" equal to `ServiceStar`; a private friend's chip in a trade is not a link).

**Acceptance Criteria:**
- Given a public member graded archives 2 after the job, when another member clicks their title in the feed, then a dialog shows "Archiviste junior", "Service des Archives", a radar and five service rows whose "top n %" equal 100 − `ServiceStar`'s percentile, and Escape closes it with focus back on the chip.
- Given the same member, when a visitor clicks the title on their public profile, then the same star opens in place; on a phone width it is a bottom sheet.
- Given a private friend in a trade, when the viewer reads the trade, then the friend's title is plain text and `brothers/<token>/services` answers 404.

## Implementation Notes

- Built by the implementing subagent from the Code Map.
- Not listed but required:
  - The friends page loads one friend-profile frame per friend, so its sheet sits once on `friends/show` and the friend profile page renders its own outside its frame (a sheet inside the frame would repeat the id).
  - The fortune register renders the sheet only when it shows player cards.
  - `own_profiles_controller_test` (a visitor's profile has no bottom sheet) and `fortune_registers_controller_test` (counts `dialog.modal`) now leave the star sheet out of their counts.
- The service table is a real `<table>`; each gauge sits in a full-width row hidden from screen readers under its service row.
- A frame request renders without a layout; a full visit uses the `sheet` layout; an invisible owner gets `public_profiles/unavailable` (404) in the application layout.

## Plan Change Log

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 32 findings — high 0, medium 0, low 21, false 11, maybe-false 0
- findings:
  - `[low]` `[reject]` (blind) A star frame that answers 404 (owner turned private or was banned after the chip rendered) shows Turbo's "Content missing" in the sheet and throws — real (turbo 8 `#throwFrameMissingError`), but it needs a visibility change while the page is open; the fix adds a frame-specific branch and copy.
  - `[low]` `[patch]` (blind) The chip's aria-label "Voir les services de …" drops its visible title (WCAG 2.5.3) — the label now starts with the title: "%{title}, voir les services de %{name}".
  - `[low]` `[patch]` (blind) `aria-haspopup="dialog"` on links that navigate (native app, landing) — set only with `data-bottom-sheet-opens`; the landing now hosts the sheet.
  - `[low]` `[patch]` (blind) The worn service's axis is not gold — `service-star__axis--worn` with a gold stroke.
  - `[low]` `[reject]` (blind) A lapsed member's star hides the posts they hold and says "not measured yet" — the heading claim is false (`WornTitle` gives no post to an inactive member, so no chip opens it); hiding posts while "en disponibilité" follows the spec, and only a URL or a staff title reaches it.
  - `[low]` `[reject]` (blind) `feed_sale_buyer` runs a friendship query per friends-only sale buyer — `PlayerNameComponent` already runs the same per sale entry; passing a friends set adds a parameter through the feed helpers for a few indexed queries.
  - `[low]` `[patch]` (blind) The sheet's frame logic has no test; nobody reopens or switches stars — grouped with the verification-gap reopen finding: the feed system test now reopens the same star.
  - `[false]` `[reject]` (blind) The share tests compare the page with the query it renders — the ticket's check is literally "the percentiles shown equal the query's"; correctness is pinned by `services_test` (literal percentiles), the job test (stored pairs) and the first controller test (literal "top 50 %").
  - `[low]` `[patch]` (blind) The standings step before the grading loop can stop the night's grading — standings now run after the loop.
  - `[low]` `[reject]` (blind) A frame request renders the page wrapper Turbo discards — a few hundred bytes per open; no user-visible effect.
  - `[false]` `[reject]` (blind) The star never says when it was measured — neither the ticket nor EXPERIENCE "Service star" asks for a date.
  - `[low]` `[patch]` (blind) Bare label offsets and `fetch(...).drop(1)` hide intent — named constants, standings plucked to `{ service => [figure, percentile] }`.
  - `[low]` `[reject]` (edge) Frame 404 writes "Content missing" — same as the blind finding.
  - `[low]` `[reject]` (edge) Reopening the same href after a failed load never retries — follows the rare 404 above; a reload of the page retries.
  - `[low]` `[patch]` (edge) Landing chips carry `aria-haspopup` but navigate — the landing renders the sheet outside its cache block.
  - `[low]` `[patch]` (edge) Native clients are told a dialog pops up — same fix as the blind `aria-haspopup` finding.
  - `[low]` `[reject]` (edge) Broadcast and cached feed HTML fixes one `hotwire_native_app?` value for every client — both variants work everywhere (the feed page hosts the sheet in the app's web view too; a plain link opens the star page), so a mismatch only changes how the star opens.
  - `[low]` `[patch]` (edge) Two overlapping runs raise on the unique (player, service) index — standings are upserted on (player_id, service) and the rows of players outside the run deleted, in one transaction.
  - `[low]` `[patch]` (edge) A standings failure skips every member's grading — same fix as the blind ordering finding.
  - `[low]` `[reject]` (edge) An account deleted mid-run gets its standings written again — the deleted account is invisible (`Visibility` refuses it) and the next night drops the rows; a filter adds a query for a seconds-wide window.
  - `[low]` `[patch]` (edge, claim) Landing chips navigate away instead of opening in place — same fix as the landing finding.
  - `[low]` `[patch]` (verification-gap) The friend-profile and player-card chips' links and the friends page's sheet are untested — assertions added in `active_title_display_test.rb`.
  - `[low]` `[patch]` (verification-gap) The reopen branch of `loadFrame` is untested — the feed system test reopens the star and checks focus on the heading.
  - `[false]` `[reject]` (verification-gap, other) `ComputeServiceStandings` publishes no event — the rule bounds an operation to one event; the house's nightly rewrites (`ComputeServiceThresholds`, `Market::RefreshAltSignals`) publish none and nothing listens.
  - `[false]` `[reject]` (intent) No seat is shown — no seat exists before the seats story; the star shows none, as the build was told.
  - `[false]` `[reject]` (intent) The star shows "top n %" rather than the raw percentile — EXPERIENCE "Service star" specifies "top n %"; the radar draws the percentile.
  - `[false]` `[reject]` (intent) Shares are checked against the query, not an independent computation — same refutation as the blind share-test finding.
  - `[false]` `[reject]` (intent) The desktop dialog is clicked only from the feed and the phone sheet only from a profile — both surfaces use one partial and one controller; the ticket asks for feed and profile, both clicked.
  - `[false]` `[reject]` (intent) The private case is clicked only in a trade — a private member's entries never reach the feed (filtered before rendering) and their profile is unavailable; the sale-buyer span is pinned in `feed_sales_test`.
  - `[false]` `[reject]` (intent) The native app navigates to a page — the house's sheets do the same in the app (`bottom_sheet_opener` with `page:`).
  - `[false]` `[reject]` (intent) Settings and the Me opener stay plain, and the chip is a link — EXPERIENCE lists profile, feed, trades and friend profile; a link with `aria-haspopup` falls back to the page.
  - `[false]` `[reject]` (intent) The sheet's title is a kicker with the job title inside — this is the mock's layout (kicker in the head, the job title as the heading).

## Design Notes

- Percentile counts strictly lower figures, so tied members share a percentile and zero-figure members read "top 100 %"; it is computed in Ruby from the measures the job already holds (dozens of members), like the thresholds.
- One sheet per screen loading a frame, not one dialog per player: the feed can name thirty players. The link's href is the star page, so screens without the sheet and the native app still reach it.

## Verification

**Commands:**
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && rm -f tmp/migrated_schema.rb && RAILS_ENV=test DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w475b SCHEMA=tmp/migrated_schema.rb bin/rails db:drop db:create db:migrate && cp tmp/migrated_schema.rb db/schema.rb` -- expected: schema diff holds only `game_service_standings`
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w475b PARALLEL_WORKERS=4 bin/rails test` -- expected: green
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && CHROME_BIN=/usr/bin/chromium DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w475_sys bin/rails test test/system/service_titles_test.rb` plus any other system file touched -- expected: green
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && bundle exec packwerk check && bin/rubocop && bundle exec i18n-tasks missing && script/check_planning_references && script/check_file_sizes && bin/rails zeitwerk:check && npm run format:check && npm run lint:css && npm run test:js` -- expected: all pass

## Auto Run Result

- **Change:**
  - The nightly `Game::GradeMembersJob` now also stores each active member's standing per service in `game_service_standings` (figure and percentile, the share of active members strictly below). It runs after grading, through `Game::ComputeServiceStandings` (an upsert, plus deletion of members no longer measured).
  - `Game::ServiceStar.for(player, viewer)` reads standings and grades, and returns nothing when the viewer may not see the profile.
  - A GET `brothers/:token/services` renders the star: the worn title, the "Service de …" line, a server-drawn five-branch radar (worn branch in gold, an `aria-label` sentence) and a table with one row per service (post or "Aucun poste", figure in words, "top n %", gauge). A member with no standing gets a one-line "not measured yet". An owner the viewer may not see answers the unavailable page (404).
  - Every title chip whose owner the viewer may see is a link to the star. It opens in place in a `BottomSheetComponent` (dialog on desktop, bottom sheet on a phone) whose turbo-frame loads the link, with focus arriving on the heading. This covers the feed, landing, public and own profile, friend profile and friends page, trades and the fortune register's player cards. Settings and the Me title opener stay plain. In the native app the chip is a plain link to the star page.
- **Files:**
  - Schema: migration `20261203100000_create_game_service_standings.rb` and `db/schema.rb`.
  - Domain: `service_standing.rb`, `services.rb` (`percentiles`), `compute_service_standings.rb`, `grade_members_job.rb`, `release_player.rb` (deletes standings), `service_star.rb`.
  - Web: `service_stars_controller.rb` and route; views `service_stars/show`, `_star`, `_radar`, `_sheet`; `service_stars_helper.rb`; `profile_titles_helper.rb` and `feed_helper.rb` (chip link); the sheet rendered in `feeds/show`, `landings/_live`, `public_profiles/_profile`, `friend_profiles/show`, `friends/show`, `trades/_screen`, `fortune_registers/show`; chip callers `public_profiles/_summary`, `public_profiles/summary`, `trades/_board`, `trades/_side`.
  - Frontend: `bottom_sheet_controller.ts` (optional frame target, arrival focus), `service-star.css`, `profile-title.css`, `application.css`.
  - Both locales.
  - Tests:
    - New: `service_stars_controller_test`, `service_star_test`, `service_stars_helper_test`.
    - Extended: `services_test`, `grade_members_job_test`, `profile_titles_helper_test`, `active_title_display_test`, `feed_sales_test`, `delete_player_test`, `landing_page_test`, `accounts_controller_test`, `fortune_registers_controller_test`, `own_profiles_controller_test`, and the system test `service_titles_test`.
- **Review:** 32 findings: 21 low and 11 false.
  - Patched (14 low rows): the label now starts with the visible title; `aria-haspopup` appears only on sheet openers; the landing hosts the sheet; the worn axis is gold; standings run after grading and are safe when two runs overlap; readability fixes; and test gaps (friend-profile and player-card links, the friends page's sheet, reopening the same star).
  - Deferred: none.
  - Rejected: the rest, each with its reason in the Review Triage Log.
- **Follow-up review:** `false`. No high or medium finding was patched (0 high, 0 medium, 14 low rows).
- **Verification:**
  - The schema rebuilt from migrations on Postgres 18 is identical to `db/schema.rb`.
  - Full `bin/rails test`: 6970 runs, 0 failures (after the patches).
  - System tests: `service_titles_test`, `landing_live_feed_test`, `bottom_sheet_test` and `friends_test` (10 runs), plus `trades_test`, `me_page_test`, `feed_reactions_test`, `market_feed_test` and `trade_board_test` before the patches, all green.
  - Passing: packwerk, rubocop, `i18n-tasks missing`, `check_planning_references`, `check_file_sizes`, `zeitwerk:check`, `format:check` and `lint:css`.
  - `npm run test:js`: 1628 passed. One run reported the known `annonce_controller` timer error, which is not touched here; a rerun was clean.
  - The I/O matrix audit found a passing test for every row.
- **Residual risks and open items for the author:**
  - The chip's accessible name is now "Archiviste junior, voir les services de Léa". EXPERIENCE named it "Voir les services de {name}", and the title was added for label-in-name; the author may reword it.
  - If an owner turns private or is banned while a page with their chip is open, the star sheet shows Turbo's "Content missing" (rejected as rare).
  - Seats are not shown; the seats story adds them to `ServiceStar` and the star.
  - Standings have no date on the star, and an inactive member's star reads "Pas encore de relevé pour ce membre." even when they were measured before.

