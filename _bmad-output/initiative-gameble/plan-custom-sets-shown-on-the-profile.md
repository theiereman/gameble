---
title: 'Custom sets shown on the profile, shared by link and copied'
type: feature
ticket: ''
created: '2026-12-22'
status: built
baseline_revision: '10ecadea4783ad7420d3124e31c6478cc3500873'
route: full
route_source: auto
risk: medium
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context:
  - docs/design-system.md
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** A custom set and its name are seen by its author alone (author, 2026-10-30), so a player cannot show the sets they compose or send one to a friend.

**Approach:** Replace that rule (author, 2026-12-22): each custom set stays private until its author shows it. A shown set appears on the author's profile, has a link to its album, and can be copied by another player. Its name can be reported, and staff keep or refuse it.

**Success signal:** a player shows a set, a friend opens its link, sees the owner's progress and copies it; the copy follows the friend's own cards.

## Boundaries & Constraints

**Always:**
- Private by default; no existing set is revealed. The Steam library set is never shown.
- A shown set follows the profile's visibility (`Game::ProfileAccess.visible?`): what hides the profile hides its sets and links.
- The shown album reads the owner's holdings, read-only, with none of the owner's goal marks, reserved copies or new marks.
- A copy is an independent private custom set of the copier; it takes one of their set slots and never follows later edits of the original.
- A name refused by staff makes the set private and deletes nothing. The author cannot show it again until its name changes.
- A private, unknown or library set's token answers exactly as a missing page, so it reveals nothing.

**Never:** a set followed by several players together; a community page of sets; goals on custom sets shown on a profile; a Claude check of set names; a notification to the owner on a copy.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E1 | Show, then hide | Author, private set | On the profile and its link opens; hidden again, both gone | None |
| E2 | Show or hide, not the author's or a library set | Other player's token | Nothing changes | `:custom_set_not_found` |
| E3 | Show a refused name | Name equals the refused one, any case | Stays private | `:name_refused` |
| E4 | Edit a shown set | New name or games | Stays shown, new content visible | None |
| E5 | Open a link | Friends-only profile, viewer not a friend | Profile unavailable page, 404 | None |
| E6 | Copy | Signed in, slot free | New private set, same name and games; opens its album | None |
| E7 | Copy, name already used | Copier has "Name" | Named "Name (2)", then "(3)", cut to 40 characters | None |
| E8 | Copy, slots full | At the limit | No set created | `:too_many_sets` |
| E9 | Copy own, hidden or invisible set | Such a token | No set created | `:custom_set_not_found` |
| E10 | Copy, some games left the catalog | Fewer than 3 remain | Remaining games copied, else refused | `:too_few_games` |
| E12 | Copy a set already copied (author, 2026-12-22, after the build) | The copier still has their copy | No set created; the album links to the copy instead; possible again once it is deleted | `:already_copied` |
| E13 | Copy of a copy (author, 2026-12-22, after the build) | A shown copy | The new copy names the first set and its author, who earn the achievements at 1, 5 and 10 sets copied | A player who has the set, its author included: `:already_copied` |
| E11 | Staff refuses / keeps | Name seen still current | Refused: private, name barred; kept: still shown; reports closed both ways | `:name_changed` if renamed since |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/models/game/custom_set.rb`, `operations/game/custom_set_steps.rb`, `create_custom_set.rb` -- table `game_custom_sets`; reuse `lock_bank`, `room_left`, `name_free`, `insert_games`, `locked_custom_set`, `published`. Move `room_left` to the shared steps.
- `app/domains/game/app/queries/game/custom_set_standings.rb` -- standing of a player's sets; takes any owner. `set_showcases.rb` `.custom_sets` also takes any owner: reuse, do not change.
- `app/domains/game/app/queries/game/profile_access.rb` -- the only visibility rule.
- `app/controllers/public_profiles_controller.rb` -- `load_owner` renders the 404 page; `set` is the read-only album to follow. `concerns/set_album_loading.rb` `load_album_slots(viewing_owner: nil)` drops new and reserved marks; `concerns/custom_set_faces.rb` builds members; `concerns/profile_loading.rb` loads the sections.
- `app/controllers/cards_controller.rb` (282 lines, limit 400) -- `custom_set_browse` reads the current player only; needs the `brother` owner through `album_owner`.
- `app/views/library/_album.html.erb` (`actions:`, `context:`), `_set_progress_tile.html.erb` (`href:`, `last_gained: false`), `_custom_sets.html.erb` (the lock and "Visible to you only"), `public_profiles/_sets.html.erb`, `custom_sets/show.html.erb`.
- `app/views/cards/_share_sheet.html.erb`, `app/frontend/controllers/share_controller.ts` -- link field and copy button, reused as is; `app/helpers/public_urls_helper.rb` for the public base.
- `app/domains/accounts/app/models/accounts/report.rb` `SUBJECT_KINDS`, `report_player.rb` (`renamed_since` reopens a renamed squad), `handle_reports.rb`, `queries/accounts/pending_reports.rb`; check constraint `accounts_reports_subject_kind_check`.
- `app/controllers/reports_controller.rb` `squad`, `app/domains/game/app/queries/game/squads/name_for_report.rb`, `app/domains/game/app/operations/game/squads/decide_name_flag.rb`, `app/controllers/staff_queue_names_controller.rb`, `app/models/staff_queue.rb`, `app/views/staff_queues/_row.html.erb` -- the pattern to follow for reported names. Do not change squad behaviour.
- `app/views/back_office/reports/index.html.erb` -- labels every non-profile subject as a squad name; add the set's.
- `app/domains/game/app/queries/game/export_of.rb`, `app/models/player_export.rb`; legal text `visibility` in both locale files.

## Tasks & Acceptance

**Execution:**
- [x] `db/migrate/` -- add nullable `shared_at` and `refused_name` to `game_custom_sets`; check that a library set has neither; widen the report subject check with `custom_set_name`; checks validated in a second migration; regenerate `db/schema.rb` -- expand only
- [x] `app/domains/game` -- `ShowCustomSet`, `HideCustomSet` with their events; `CopyCustomSet` publishing `CustomSetCreated`; `SharedCustomSets` query (an owner's shown sets, or one by token); `shared` on the standing; tests for E1 to E10
- [x] `app/domains/accounts` -- `custom_set_name` subject kind, reopened after a rename as a squad name is; tests
- [x] `app/domains/game` -- `CustomSetNameForReport`, `KeepCustomSetName`, `RefuseCustomSetName`, both closing the reports; tests for E11
- [x] `config/routes.rb`, controllers, policies -- show and hide by POST and DELETE; `brothers/:token/custom-sets/:set_token` album, its copy and its report; staff keep and refuse
- [x] `app/views/custom_sets/show.html.erb` -- show button; once shown, share (link sheet) and hide; one line in the sheet when the profile is not public, saying who can open the link
- [x] `app/views/public_profiles` -- a "Custom sets" tile section before "Sets", absent when none is shown; the read-only album with copy and report; copy leads to the slot purchase when a slot can be bought
- [x] `app/views/library/_custom_sets.html.erb` -- drop "Visible to you only"; a shown set's tile says it is on the profile
- [x] `app/controllers/cards_controller.rb` -- previous, next and back inside another player's shown set
- [x] `app/models/staff_queue.rb`, `app/views/staff_queues`, `app/views/back_office/reports` -- the reported set name with keep and refuse
- [x] `config/locales/en.yml`, `fr.yml` -- every string, operation failures, the legal visibility line; `export_of.rb`, `player_export.rb` -- when a set was shown
- [x] `_bmad-output/initiative-gameble` -- update CAP-27, AD-35, `EXPERIENCE.md` and `DESIGN.md` (MES SETS, public profile) with the 2026-12-22 decision

**Acceptance Criteria:**
- WHEN a visitor without an account opens a shown set of a public profile, the system shall show its album, with copy greyed as other account actions are.
- WHEN a viewer opens a card from a shown set, the system shall browse that set's cards and lead back to its album.
- The system shall expose no database id in the new pages, links and DOM ids.
- WHEN an account is deleted or banned, the system shall no longer open its sets' links.

## Implementation Notes

## Plan Change Log

## Review Triage Log

Pass 1 (quick): medium 1, low 4.

- medium, defer: staff can keep or refuse a report on their own set name. Real, and `Squads::DecideNameFlag` has the same gap, so both are fixed together later.
- low, reject: only the last refused name stays barred. The approved rule bars the name until it changes.
- low, reject: an edit back to the refused name hides the set with no message. Unlikely, and showing it again says why.
- low, reject: the copy route ignores the owner's token. Only a hand-made address reaches it, and visibility is checked on the real owner.
- low, patch: four new descriptive comments removed.

## Design Notes

- Two nullable columns rather than a visibility enum: the profile's setting already decides who sees, so a set only needs shown or not. `refused_name` holds the barred name, compared without case, so renaming lifts the bar with no extra step.
- A new pair of staff operations rather than widening `DecideNameFlag`: a squad name has a Claude review state machine that sets do not have.
- A copy publishes `CustomSetCopied`, which re-checks the achievements of the copier and of the first author; the copy still counts for the achievement on creating a set of 10 games.

## Verification

**Commands:**
- `bin/rails test app/domains/game/test app/domains/accounts/test test/controllers test/policies` with `PARALLEL_WORKERS=4` -- expected: green
- `bin/rails zeitwerk:check`, `bundle exec packwerk check`, `bundle exec i18n-tasks health`, `bundle exec rubocop` -- expected: clean
- `script/check_cross_domain_sql`, `script/check_cross_domain_writes`, `script/check_operation_steps`, `script/check_file_sizes`, `script/check_planning_references`, `script/check_test_placement` -- expected: clean
- `npm run format:check && npm run lint:css && npm run lint:js && npx vitest run` -- expected: clean

**Manual checks:**
- In the running app, at phone and desktop widths: show a set, open its link as another player, copy it, report its name, refuse it as staff.
