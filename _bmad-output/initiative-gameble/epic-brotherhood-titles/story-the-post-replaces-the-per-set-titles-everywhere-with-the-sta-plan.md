---
title: 'The post replaces the per-set titles everywhere, with the staff titles'
type: 'feature'
ticket: '2'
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
  - '{project-root}/docs/design-system.md'
warnings: [oversized]
deferred:
  - summary: >-
      The retired active_title_kind, active_title_key and active_title_rank columns and their check still need dropping in a later release.
    evidence: |-
      This story is the expand half only: Game::PlayerState ignores the three columns and no code reads or writes them, but they and game_player_states_active_title_whole_check stay in db/schema.rb. AD-64 and RELEASING.md ("the version before can always run on the schema after") put the drop in its own release after 1.5.0, as one safety_assured remove_column migration plus the check removal. Nothing else tracks it.
    location: >-
      app/domains/game/app/models/game/player_state.rb, db/schema.rb (game_player_states)
    severity: low
---

<intent-contract>

## Intent

**Problem:** Only the public profile shows the worn post. Moi, the friend profile, the feed, trades and settings still show the per-set title ("Adepte · Valve"), and the picker still lists set titles. Staff cannot wear their staff title.

**Approach:** `Game::WornTitle` becomes the one title read for every surface. It returns the post, the staff title, or nothing, following a new `title_display` choice (`post`, `none`, `staff`; default `post`). `Game::ChooseTitleDisplay` writes that choice. The Moi title sheet offers "Mon poste", "Aucun titre" and, for staff, their staff title. The per-set title code, copy and stored choice are retired expand/contract.

## Boundaries & Constraints

**Always:**
- `WornTitle` rule: when `title_display` is `staff` and the player is staff, the staff title (`titles.staff.administrator` "Conservateur des Archives" / "Archives Curator", `titles.staff.moderator` "Officier" / "Officer"), shown even when inactive. Otherwise, unless `none`, the post of `worn_service` at its grade, only for an active member with a grade row. Otherwise nothing. A player with `staff` who is no longer staff falls back to the post. No state row means `post`. One SQL query for `for_players`.
- The title shows alone in the `.profile-title` chip (`active_title_tag`): no middle dot, no rank mark, no set name, no grammatical agreement. The chip stays plain text. It does not open the star (that is the next story).
- Picker (Moi title sheet, also the `me/sheets/title` page): intro "Votre poste s'affiche sur votre profil, dans le fil d'activité et dans vos échanges." / "Your post shows on your profile, in the activity feed and in your trades.". The choices are filter-chip buttons, in this order: "Mon poste : %{post}" / "My post: %{post}" (only when the member has a post, read whatever the display is), "Aucun titre" / "No title", and for staff their staff title. The worn choice is a `type=button` with `aria-current=true` that closes the sheet. The others PATCH `personalization_title_path` with `title` = `post` / `none` / `staff`. With no post, the line "Aucun poste pour l'instant. Montez en grade dans un service pour en obtenir un." / "No post yet. Rise in a service to earn one." shows. A non-staff member with no post sees only that line and no choices. Toasts stay "TITRE ÉQUIPÉ" (with the worn title's text) and "TITRE RETIRÉ".
- `ChooseTitleDisplay(player:, display:)` is a `Game::Operation`. It returns `Failure(:unknown_title)` for a value outside the three, and `Failure(:not_staff)` for `staff` from a non-staff player. Otherwise it upserts the state row and sets `title_display` under the bank lock, publishes `Game::ProfileTitleChosen` (data `{ player_id:, display: }`; keep the class, since the store holds old events of it), and returns `WornTitle.call(player)`. Add both error keys under the same `errors` path as `title_not_earned` in both locales, and remove `title_not_earned`.
- Expand/contract (AD-64, RELEASING.md: "the version before can always run on the schema after"). Migration 1 adds `game_player_states.title_display` (string, default `post`, null false) and its check `IN ('post','none','staff')` with `validate: false`. Migration 2 validates the check. `Game::PlayerState` ignores `active_title_kind`, `active_title_key` and `active_title_rank`. No code reads or writes them. Their drop is a later release step, not this story.
- Set tiers, card backs, menu themes, the set-tier feed entries and `rank_mark`/`SetLabel` stay; only the per-set *title* leaves.
- Worktree rules: work only in `/home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles`. Every test command uses `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w472` and `PARALLEL_WORKERS=4`, and system tests also `CHROME_BIN=/usr/bin/chromium`. Run only the system test files touched. Never commit, never touch `config/*.key`, never fetch or push.

**Never:** the service star or a button chip (next story); top feats; seats or `titles.<service>.seat`; standings, snapshots, metrics; dropping the `active_title_*` columns or their check; a new event class; title data in the export; changing `GradeMember`'s mutation rule (already strict and tested by "a tie keeps the worn service…" in `test/domains/game/grade_members_job_test.rb`).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Post worn | active, archives 2, display `post` | "Archiviste junior" on Moi, public and friend profile, feed, trades, settings | — |
| None | same, display `none` | no chip anywhere; picker marks "Aucun titre" current | — |
| Staff | moderator, display `staff` | "Officier" everywhere, even with no claim in 30 days | — |
| Demoted staff | display `staff`, role now `player`, has a post | the post | — |
| Inactive | post, last claim 31 days ago | no chip; picker shows the no-post line | — |
| Set-tier holder | `game_set_tiers` rows, no grade | no chip anywhere; picker shows the no-post line | — |
| Bad choice | `title=bogus` / non-staff `staff` | 422-style refusal as today (`personalization_refused`) | `unknown_title` / `not_staff` |

</intent-contract>

## Code Map

- `app/domains/game/app/queries/game/worn_title.rb` -- add `Staff = Data.define(:role)`, honour `title_display` and role in one query (LEFT JOIN `game_service_grades` on `worn_service`; activity as a SQL boolean from `DailyBonusClaim.of_active_members(now)`), and add `post(player, now:)` (the post ignoring display) for the picker.
- `app/helpers/profile_titles_helper.rb` -- `profile_title_text` handles `Post` and `Staff` only; drop the set branch. Keep `post_after_de`.
- `app/domains/game/app/operations/game/choose_profile_title.rb` -- replace with `choose_title_display.rb` (same shape: `store` via insert + update_all).
- `app/controllers/profile_titles_controller.rb` -- call `ChooseTitleDisplay` with `display: params[:title]`; `announce` keeps its toasts.
- `app/controllers/concerns/title_sheet_loading.rb` -- set `@owner_title` (`WornTitle.call`) and `@owner_post` (`WornTitle.post`); no pagination. Callers: `own_profiles_controller.rb` (`load_title_sheet(1)` → no argument) and `own_profile_sheets_controller.rb`.
- `app/views/own_profiles/_title_sheet.html.erb`, `_title_choice.html.erb` (reuse it), `own_profile_sheets/show.html.erb` -- the new sheet. Delete `_title_choices`, `_title_ranks`, `_title_pages` and `own_profile_sheets/show.turbo_stream.erb` (title pagination only).
- `app/controllers/friend_profiles_controller.rb:11`, `settings_controller.rb:19` -- `WornTitle.call`.
- `app/domains/game/app/queries/game/feed_entries.rb:84`, `trades_of.rb:49` -- `WornTitle.for_players`.
- `app/helpers/feed_helper.rb` `feed_rank` -- becomes `active_title_tag(title, class_name: "feed__rank")`. Remove the now-dead `.feed__rank-*` / `.feed__rank--<rank>` rules in `app/frontend/styles/feed.css` (keep what `.feed__rank` and `feed-post.css:93` still need). Remove `.me-sheet__ranks`/`.me-sheet__heading` in `me.css` if nothing else uses them.
- Delete `queries/game/active_profile_title.rb`, `queries/game/profile_titles.rb` and their tests (`active_profile_title_for_players_test.rb`, `profile_titles_test.rb`, `choose_profile_title_test.rb`).
- `app/domains/game/app/models/game/player_state.rb` -- `ignored_columns` and a `TITLE_DISPLAYS` constant.
- `config/locales/{fr,en}.yml` -- add `titles.staff.*`, the picker strings, and the two errors. Change the intro. Remove `profile_titles.ranks`, `profile_titles.title`, `personalizations.show.profile_title.pages_label` and the old `empty`.
- `test/support/active_titles.rb` -- rewrite as `wear_post(player, service: "archives", grade: 2)`: a recent claim, a grade row and `worn_service`, inserted directly. `ACTIVE_TITLE_TEXT = "Junior Archivist"`. Its users are `active_title_display_test.rb` and `system/trades_test.rb`.
- Tests asserting set titles to rewrite: `own_profiles_controller_test.rb` (sheet tests at ~131 and ~152; restore the title in the visitor parity test at ~213, as before 47.1 narrowed it), `own_profile_sheets_controller_test.rb` (pagination tests go), `profile_titles_controller_test.rb`, `profile_titles_helper_test.rb`, `active_title_display_test.rb`, `system/me_page_test.rb` (~60, ~193), `system/trades_test.rb`. Query-count tests may shift; keep the count honest.

## Tasks & Acceptance

**Execution:**
- [x] `db/migrate/20261202150000_add_title_display_to_game_player_states.rb`, `20261202150001_validate_game_player_states_title_display.rb` -- expand and validate. Regenerate `db/schema.rb` from migrations (Verification).
- [x] `player_state.rb`, `worn_title.rb`, `choose_title_display.rb` (delete `choose_profile_title.rb`, `active_profile_title.rb`, `profile_titles.rb`) -- the read and the write.
- [x] `profile_titles_controller.rb`, `title_sheet_loading.rb`, `own_profiles_controller.rb`, `own_profile_sheets_controller.rb`, `friend_profiles_controller.rb`, `settings_controller.rb`, `feed_entries.rb`, `trades_of.rb`, `feed_helper.rb`, `profile_titles_helper.rb` -- every surface reads `WornTitle`.
- [x] Views and CSS listed in the Code Map -- the new sheet, the deletions, the dead CSS.
- [x] Both locales -- as in the Code Map.
- [x] Tests: `test/domains/game/worn_title_test.rb` (matrix rows Staff, Demoted staff, None, `post` ignoring display, one query for several players); `test/domains/game/choose_title_display_test.rb` (each display, both failures, event data, a missing player); `profile_titles_helper_test.rb` (post and staff text, fr and en); `active_title_display_test.rb` (post on Moi, friend profile, feed, trade, settings; set-tier holder shows nothing; staff title in the feed); the controller tests above; `test/system/me_page_test.rb` (pick "Aucun titre" then "Mon poste", band and toast follow); `test/system/service_titles_test.rb` (one test reading the post in the feed, a trade, the friend profile and settings).

**Acceptance Criteria:**
- Given a member graded archives 2 and active, when they open Moi in French, then the band and the "Titre" opener read "Archiviste junior", and the sheet offers "Mon poste : Archiviste junior" (current) and "Aucun titre", with no set title.
- Given the moderator fixture chose "Officier", when anyone reads the feed, the moderator's trades or profile, then the chip reads "Officier".
- Given a player holding only set tiers, when any screen renders their name, then no title chip shows.

## Implementation Notes

- Built by the implementing subagent from the Code Map. The diff matches the Code Map file for file.
- Not listed but required:
  - The French "Mon poste : %{post}" uses a narrow no-break space before the colon, because the French typography test requires it.
  - `trades_test.rb` only loses the `ActiveTitles` include, which it no longer uses.
- Migrations moved from 20261202140000/140001 to 20261202150000/150001. The parallel top-feats branch already uses 20261202140000. The schema was regenerated from the migrations.
- Review patches:
  - `WornTitle` decides staff with `Accounts::Player.acting_staff?` on the players it is given. This replaces a raw join on `accounts_players.role` and a copied role list. A banned or deleted staff member no longer wears the staff title.
  - New tests: a staff member with an active post who chose the staff title; a banned staff member; the three-choice sheet with the staff title current, on Me and on the sheet's own page.

## Plan Change Log

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 28 findings — high 0, medium 1, low 19, false 8, maybe-false 0
- findings:
  - `[false]` `[reject]` (intent) The tie between two services is not tested in this diff — the rule lives in `GradeMember`/`Services.worn`, which this diff does not touch. The branch's test "a tie keeps the worn service, a strictly higher grade replaces it" in `grade_members_job_test.rb` runs in the full suite (green), and every surface reads the stored `worn_service`.
  - `[low]` `[reject]` (intent) Choosing the staff title has no system test — the picker's system test covers its two universal choices. The staff branch is pinned by controller tests (choice, toast, band, current chip) and operation tests; a browser test adds runtime for no new path.
  - `[low]` `[reject]` (intent) "No screen shows a per-set title" is asserted on the friend profile, feed and trades, not on every screen — the per-set code, copy and CSS are deleted, and a grep in Verification returns nothing. Assertions per screen would only test deleted code.
  - `[false]` `[reject]` (intent) A non-staff member with no post gets no choices — EXPERIENCE.md "Title picker": "A member with no post sees one sentence and no group".
  - `[false]` `[reject]` (intent) The staff title should be the default — AD-64 gives `title_display` the default `post`; the staff title is a choice ("A staff member wears either").
  - `[false]` `[reject]` (intent) The old columns are not dropped and old choices are not migrated — AD-64 puts the drop in its own release step; the drop is deferred (frontmatter). Set titles cannot map to posts, so `post` for everyone is AD-64's default (Design Notes).
  - `[low]` `[reject]` (intent) The evidence is mostly integration tests, not browser tests — the browser covers the picker round trip and the four places; the rest is server-rendered HTML the integration tests read directly.
  - `[low]` `[patch]` (verification-gap) No test of a staff member with an active post who chose the staff title — added to `worn_title_test.rb`: it wears `Staff`, and `post` still returns the post.
  - `[low]` `[patch]` (verification-gap) No test that the sheet marks a worn staff title current — added in `own_profiles_controller_test.rb`: "Officer" is the current `type=button`, and post and none are forms.
  - `[false]` `[reject]` (verification-gap, other) A lapsed member reads "No post yet. Rise in a service to earn one." — this is the author's copy for "a member below grade 2 or inactive" in EXPERIENCE.md "Title picker". Open item for the author.
  - `[low]` `[reject]` (edge) Choosing `post` with no active post stores it and shows "Title removed" — `post` is the default anyway, and the sheet offers it only with a post. Reaching this takes a forged request or a post lapsing between render and click, and the toast correctly says nothing shows.
  - `[low]` `[patch]` (edge) A banned or deleted staff member keeps the staff title — `WornTitle` now uses `Accounts::Player.acting_staff?` (new banned test).
  - `[low]` `[reject]` (edge) "No title" shows as current when `post` is stored but no post is active — nothing shows either way, and the post appearing once earned is the intended default.
  - `[false]` `[reject]` (edge) A graded but inactive member reads the wrong line — same refutation as the verification-gap "other" finding: the author's copy covers inactive members.
  - `[low]` `[reject]` (edge) A form from before the deploy sends `""` and gets a 422 — only during the switchover, a reload fixes it, and old `rank:kind:key` values would fail anyway; a compatibility branch would outlive its use.
  - `[low]` `[reject]` (edge) The deleted turbo_stream template breaks a turbo-stream request to the sheets — only the removed title "Load more" link sent one; the avatar and back sheets have no turbo-stream link.
  - `[medium]` `[patch]` (blind) The migration version 20261202140000 collides with the parallel top-feats branch — renamed to 20261202150000/150001 and schema regenerated from migrations.
  - `[low]` `[reject]` (blind) Pages opened before the deploy now get an error — same as the edge stale-form finding.
  - `[low]` `[reject]` (blind) Choosing `post` with no post says the title was removed — same as the edge finding.
  - `[low]` `[reject]` (blind) The title sheet runs the `WornTitle` query twice — one extra indexed query on the owner's Moi page; merging them adds a third public method for one caller.
  - `[low]` `[patch]` (blind) Who counts as staff is decided in two places, through a raw join on `accounts_players.role` — same fix as the edge banned-staff finding: `acting_staff?` on the given players, the join and `STAFF_ROLES` removed.
  - `[false]` `[reject]` (blind) A lapsed member is told the wrong thing — same refutation as above (author's copy).
  - `[low]` `[defer]` (blind) The drop of the old columns is not tracked — recorded in the frontmatter `deferred` list for a release after 1.5.0.
  - `[low]` `[reject]` (blind) The sheet partial reads `current_player` instead of a declared local — other Moi partials do the same; moving it adds a local without changing behaviour.
  - `[low]` `[reject]` (blind) The staff title in a trade, on the friend profile and on the public profile is not asserted — every surface reads the same `WornTitle` value through `active_title_tag`, and the feed test pins the staff branch end to end.
  - `[low]` `[patch]` (blind) The three-choice case is untested — same new controller test: order "My post: …", "No title", "Officer", with Officer current.
  - `[low]` `[patch]` (blind) The standalone title page lost its coverage — the same test runs on `me_sheet_path(:title)`.
  - `[false]` `[reject]` (blind) The intro wrongly speaks only of the post — it is the author's copy in EXPERIENCE.md "Title picker".

## Design Notes

- Existing set-title choices are not migrated. Everyone starts on `post` (AD-64's default). A player who had chosen no set title now shows their post if they hold one, and can pick "Aucun titre".
- `ProfileTitleChosen` stays as the event class with new data. Nothing subscribes to it, and old events of that class stay readable.
- "Mon poste : …" carries the post's text in one string, so the button needs no second element.

## Verification

**Commands:**
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && rm -f tmp/migrated_schema.rb && RAILS_ENV=test DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w472 SCHEMA=tmp/migrated_schema.rb bin/rails db:drop db:create db:migrate db:schema:dump && cp tmp/migrated_schema.rb db/schema.rb` -- expected: the schema diff holds only `title_display` and its check
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w472 PARALLEL_WORKERS=4 bin/rails test` -- expected: green
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && CHROME_BIN=/usr/bin/chromium DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w472 bin/rails test test/system/me_page_test.rb test/system/service_titles_test.rb test/system/trades_test.rb` -- expected: green
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && bundle exec packwerk check && bin/rubocop && bundle exec i18n-tasks missing && script/check_planning_references && script/check_file_sizes && bin/rails zeitwerk:check && npm run format:check && npm run lint:css && npm run test:js` -- expected: all pass
- `cd /home/teyermann/projets/gameble/.claude/worktrees/brotherhood-titles && grep -rnE "ActiveProfileTitle|ProfileTitles\b|ChooseProfileTitle|active_title_(kind|key|rank)|profile_titles\.(ranks|title)" app config lib test --exclude-dir=migrate | grep -v "ignored_columns"` -- expected: no output

## Auto Run Result

- **Change:**
  - `Game::WornTitle` is the one title read for Moi, the public and friend profiles, the feed, trades and settings. It gives the staff title ("Conservateur des Archives" / "Officier") when an acting staff member chose it, otherwise the active member's post unless they chose "Aucun titre", otherwise nothing. This takes one query for any number of players.
  - `Game::ChooseTitleDisplay` stores the choice in the new `game_player_states.title_display` (`post` / `none` / `staff`, default `post`).
  - The Moi title sheet offers "Mon poste : …", "Aucun titre" and, for staff, their staff title. Without a post it shows the author's no-post line.
  - Per-set titles are gone, along with their query, operation, picker pagination, rank copy and CSS. The feed shows the title alone.
  - The stored choice is retired expand-only. The old `active_title_*` columns are ignored, and their drop is deferred to a later release.
- **Files:**
  - Schema: migrations `20261202150000_add_title_display_to_game_player_states.rb` and `20261202150001_validate_game_player_states_title_display.rb`, plus `db/schema.rb`.
  - Domain:
    - `player_state.rb`: ignored columns and `TITLE_DISPLAYS`.
    - `worn_title.rb`: staff, display, `post`.
    - New `choose_title_display.rb`.
    - Deleted `choose_profile_title.rb`, `active_profile_title.rb`, `profile_titles.rb`.
    - `feed_entries.rb`, `trades_of.rb`.
  - Web:
    - `profile_titles_controller.rb`, `title_sheet_loading.rb`, `own_profiles_controller.rb`, `friend_profiles_controller.rb`, `settings_controller.rb`.
    - `feed_helper.rb`, `profile_titles_helper.rb`.
    - `_title_sheet.html.erb` and `own_profile_sheets/show.html.erb`. Deleted `_title_choices`, `_title_ranks`, `_title_pages`, `own_profile_sheets/show.turbo_stream.erb`.
    - `feed.css`, `me.css`.
    - Both locales.
  - Tests:
    - New `choose_title_display_test.rb`.
    - Rewritten `worn_title_test.rb`, `profile_titles_helper_test.rb`, `active_title_display_test.rb`, `profile_titles_controller_test.rb`, `own_profiles_controller_test.rb` (the owner/visitor parity test checks the title again) and `own_profile_sheets_controller_test.rb`.
    - `test/support/active_titles.rb` now provides `wear_post`.
    - System tests: `me_page_test.rb` and `service_titles_test.rb` (the four places); `trades_test.rb` drops an include.
    - Deleted the three per-set title tests.
- **Review:** 28 findings: 1 medium, 19 low, 8 false.
  - Patched: 1 medium (migration version collision) and 6 low (staff decided by `acting_staff?` with the banned case, plus test gaps: staff with a post, the staff chip current, the three-choice sheet on Me and on its own page).
  - Deferred: 1 low (dropping the old columns in a later release).
  - Rejected: the rest, each with its reason in the Review Triage Log.
- **Follow-up review:** `false`. No high was patched and only one medium was, a rename verified by a schema rebuilt from the migrations.
- **Verification:**
  - Schema rebuilt from migrations on a fresh Postgres 18 database is identical to `db/schema.rb`; its diff holds only `title_display` and its check.
  - Full `bin/rails test`: 6933 runs, 0 failures, 0 errors (after the patches).
  - System tests `me_page_test.rb`, `service_titles_test.rb` and `trades_test.rb`: 14 runs, green.
  - Passing: packwerk, rubocop, `i18n-tasks missing`, `check_planning_references`, `check_file_sizes`, `zeitwerk:check`, `format:check` and `lint:css`.
  - `npm run test:js`: 1628 passed, no errors.
  - The grep for the retired names returns nothing.
  - The I/O matrix audit found a passing test for every row.
- **Residual risks and open items for the author:**
  - Dropping `active_title_kind/key/rank` and their check is a later release step (deferred).
  - A graded member who stops claiming for 30 days reads the author's line "Aucun poste pour l'instant. Montez en grade dans un service pour en obtenir un." That reads oddly for someone who holds a grade; the author may want a separate line.
  - Every player starts on "Mon poste". A player who had deliberately chosen no set title now shows their post until they pick "Aucun titre".
  - Two failures appeared only while other test runs loaded the machine, and both passed on rerun. Neither involves code this change touches:
    - `trades_test.rb` "on a desktop the picker places cards…" missed its counter-proposal toast once.
    - `npm run test:js` reported an unhandled `annonce_controller` timer error once.
