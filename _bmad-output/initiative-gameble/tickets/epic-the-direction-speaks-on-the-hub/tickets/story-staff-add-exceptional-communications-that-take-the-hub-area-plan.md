---
title: 'Staff add exceptional communications that take the hub area for a time and can return'
type: 'feature'
ticket: 3
created: '2026-12-16'
status: done
baseline_revision: 'a60229a9966bc71e5a6cbcca18f01d4fb1910401'
route: 'full'
route_source: 'pinned'
review: 'thorough'
review_source: 'pinned'
lenses_ran: [blind-hunter, edge-case-hunter, verification-gap, intent-alignment]
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/docs/design-system.md'
warnings: []
deferred:
  - summary: >-
      The hub read loads every published communication and filters in Ruby in the two exceptional windows.
    evidence: |-
      Rows are never deleted, so cost grows with history; small in practice, an SQL pre-filter or a per-window cache would bound it.
    location: >-
      app/domains/accounts/app/queries/accounts/exceptional_communications.rb
    severity: low
  - summary: >-
      The admin list does not show which communication is showing now or wins an overlap.
    evidence: |-
      Staff must reason from dates; a showing-now indicator and a dashboard tile status would help.
    severity: low
  - summary: >-
      The hub fixture test of the hub's menu fails whenever the clock moves the daily message.
    evidence: |-
      Pre-existing from the hub area story: test/controllers/pages_controller_test.rb "the hub's menu is captured" renders the time-dependent daily message into test/frontend_fixtures/hub.html.
    location: >-
      test/controllers/pages_controller_test.rb
    severity: medium
---

<intent-contract>

## Intent

**Problem:** The hub area only shows the daily library, so the Brotherhood cannot say anything out of the ordinary, for a time or on a schedule, without using the red technical banner.

**Approach:** A new record, `Accounts::ExceptionalCommunication`, written by administrators from a plain back-office form (create, edit, publish, withdraw; one operation and one event each). `Accounts::DirectionCommunication.at` returns the most recently activated one active at the time when the time is in the 06:00 or 18:00 UTC window, and the daily library message otherwise.

## Boundaries & Constraints

**Always:** Deterministic from the time; a GET never writes; the daily rotation is read exactly as today, whatever the exceptional ones (it does not shift); tokens in URLs, never ids; texts squeezed with `Announcement.clean`-style cleaning and 1..280 characters in each language; dates are UTC calendar dates; all strings in `en.yml` and `fr.yml` (errors under `errors.accounts.<code>` by hand); policy, rate limit and redirect-on-refusal exactly like the announcements controller.

**Never:** Touch the red announcement banner or its record; add React or scripted markup; add CSS when the announcements' editor classes serve; write a model outside an operation.

## I/O & Edge-Case Matrix

Rules. A published communication is active at `t` when `t` is at or after its start (the start of `starts_on`, or its `published_at` when it has no start date) and strictly before the start of the day after `ends_on` (no end date = never expires). With a repeat (`repeat_every_days` N, `repeat_for_days` M, 1 <= M <= N, required `starts_on`, no `ends_on`), occurrence k starts at `starts_on + k*N days`, lasts M days, and exists while its start date is not after `repeat_until` (none = forever). Its activation is the start of the current occurrence. Several active: the greatest activation wins, a tie goes to the greatest id. Exceptional window: the 6-hour UTC window whose number (`time.to_i / 6h`) mod 4 is 1 or 3, that is 06:00-11:59:59 and 18:00-23:59:59.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Active in window | active one, time 06:00:00 or 18:00:00 UTC through the window's last second | its text in the locale, key `exceptional:<token>` | none |
| Active outside window | active one, time 00:00-05:59:59 or 12:00-17:59:59 | the daily message, same as with none | none |
| Activation instant | starts_on D | not shown 1 second before D 00:00, shown at the next exceptional window | none |
| Expiry instant | ends_on D | shown in D's 18:00 window, not from D+1 00:00 on (daily message) | none |
| Repeat | every 7 days for 2 days from D, until D+14 | shown on D, D+1, D+7, D+8, D+14, D+15; not D+2..D+6, D+9..D+13, D+21 | none |
| Overlap | two active | the one with the later activation shows; the other shows again once the later one ends or is withdrawn | none |
| Withdrawn / never published | `published_at` nil | never shown | none |
| Daily rotation | any time | daily message identical to the one with no exceptional record | none |
| Create ok | both texts 1..280, valid dates | record with token, event created | none |
| Invalid text | a text blank or over 280 | nothing saved | `Failure(:invalid_communication_text)` |
| Invalid schedule | end before start, repeat with only one of the two numbers, M > N, N or M < 1, repeat without start date, repeat with end date, `repeat_until` without repeat or before start, unparsable date | nothing saved | `Failure(:invalid_communication_schedule)` |
| Publish twice / withdraw unpublished / unknown record | | nothing changes | `Failure(:communication_already_published)`, `Failure(:communication_not_published)`, `Failure(:communication_not_found)` |

</intent-contract>

## Code Map

- `app/domains/accounts/app/queries/accounts/direction_communication.rb` -- `at(time, locale:)`: today the daily message via `CommunicationRotation#key_at`; add the exceptional branch (Message gets key `exceptional:<token>`). `CommunicationRotation` is not changed (`window_number` is reused).
- `app/domains/accounts/app/models/accounts/announcement.rb`, `operations/accounts/announcement_writing.rb`, `{create,edit,show,hide}_announcement.rb`, `events/accounts/announcement_*.rb`, `queries/accounts/announcements.rb` -- the pattern to copy (token, `clean`, `stream_name`, operations, one event each, `by_token`).
- `app/controllers/back_office/announcements_controller.rb`, `app/policies/back_office/announcements_policy.rb`, `app/views/back_office/announcements/{index,_fields}.html.erb`, `config/routes/back_office.rb` (token constraint), `app/helpers/back_office_dashboard_helper.rb` (`communication:` tiles), `config/locales/*.yml` (`back_office.announcements.*`, `back_office.dashboard.show.tiles.*`, `errors.accounts.*`), `app/frontend/styles/announcement.css` (`announcement-editor*` classes reused; credit donors reuse them too).
- `db/migrate/20261104180000_create_accounts_announcements.rb` -- migration style (check constraints in `create_table`).
- `app/domains/accounts/app/values/accounts/text_limits.rb` -- add the communication text limit (280).
- `app/domains/accounts/test/announcements_test.rb`, `direction_communication_test.rb`, `test/controllers/back_office/announcements_controller_test.rb`, `test/policies/back_office/announcements_policy_test.rb`, `test/system/hub_test.rb`, `test/support/challenge_scenario.rb` (uses `travel_to`) -- test models.
- Do not change: the announcement banner, `CommunicationRotation`, the hub partial `pages/_direction_communication.html.erb`, `PagesController`.

## Tasks & Acceptance

**Execution:**
- [ ] `db/migrate/<ts>_create_accounts_exceptional_communications.rb` + `db/schema.rb` (regenerated as AGENTS.md says) -- table `accounts_exceptional_communications`: token (unique), text_fr, text_en, starts_on, ends_on (dates), repeat_every_days, repeat_for_days, repeat_until (date), published_at, timestamps; checks for text length 1..280, repeat pair both-or-none and `repeat_for_days BETWEEN 1 AND repeat_every_days`.
- [ ] Model, `Accounts::ExceptionalCommunications` query (`by_token`, `newest_first`, `active_at(time)` computed in Ruby over published rows by the rules above), four events, a writing module (cleaning, parsing blank/`YYYY-MM-DD`/Date and integers, validation), operations `CreateExceptionalCommunication`, `EditExceptionalCommunication`, `PublishExceptionalCommunication`, `WithdrawExceptionalCommunication` -- names may be adjusted to the domain's file size limits.
- [ ] `DirectionCommunication.at` -- exceptional branch.
- [ ] `BackOffice::ExceptionalCommunicationsController`, policy, route `exceptional-communications`, views (index with new form and list, shared fields partial), dashboard tile, en and fr strings (headings, fields, states, notices, tile, three errors above plus the two invalid codes), `i18n-tasks.yml` entries for any dynamic keys.
- [ ] Tests: domain query/operations tests (instants, windows, repeat, overlap, withdrawn, rotation unchanged, validation, events), policy test, controller test (index, create, invalid, edit, publish, withdraw, moderator refused, no `[style]`), system test in `test/system/` (staff creates one in the back office, `travel_to` an 18:30 UTC time, the hub shows it; the next window start shows a daily message) .

**Acceptance Criteria:**
- Given an administrator in the back office, when they fill the form with both texts and publish, then the communication is listed and an event is published.
- Given a published communication active now, when the hub is read in the 06:00 or 18:00 window, then its text in the player's language shows; in the 00:00 and 12:00 windows the daily message shows.
- Given the repeat rules of the matrix, when read at each listed instant, then it shows or not exactly as listed.
- Given two active communications, when the hub is read in an exceptional window, then only the most recently activated shows.
- Given a withdrawn communication, when the hub is read, then it never shows.
- Given a moderator or a player, when they request the back-office pages, then they are refused.

## Implementation Notes

- Dates are UTC calendar dates; with no start date a communication starts when published. A repeat needs a start date and no end date; the database checks the same.
- The tile icon `office-exceptional-communications` was added through the pixel-art script.

## Plan Change Log

## Review Triage Log

### 2026-12-16 — Review pass
- verdicts: 33 findings — high 0, medium 4, low 9, false 20, maybe-false 0
- findings:
  - `[medium]` `patch` repeat day counts above int range raise a 500 — bounded 1..3650 in the operation, form max and a database check; controller test added.
  - `[medium]` `patch` repeat without start date or end before start only guarded in the app, breaking the hub read — database checks added, schema regenerated.
  - `[medium]` `patch` controller wiring of repeat_until and schedule edits untested — create and edit tests assert them.
  - `[medium]` `patch` hub rendering of an exceptional text only covered by a system test — controller test added for both locales and the midday window.
  - `[low]` `patch` repeat_until label contradicts inclusive behaviour — labels say on or before; Time#utc mutation replaced by getutc; system test probes midday instead of midnight.
  - `[low]` `defer` hub read filters in Ruby, no admin showing-now indicator, hub fixture test clock-dependent (pre-existing) — see deferred.
  - `[false]` `reject` the rest (key with a colon leaks: only the text is read; thin events: same as the announcements; magic window numbers: the windows are fixed by the ticket; NUL in text: same as announcements; edit while live: intended; intent readings: one reading implemented).

## Verification

**Commands:**
- `bin/rails test app/domains/accounts/test test/controllers/back_office test/policies/back_office test/controllers/pages_controller_test.rb` -- expected: pass
- `bin/rails test test/system/<new file>.rb` -- expected: pass
- `bin/rails zeitwerk:check`, `bundle exec packwerk check`, `bundle exec i18n-tasks missing`, `bundle exec i18n-tasks unused`, `bundle exec rubocop <touched ruby>`, `npm run lint:css`, every `script/check_*` -- expected: clean

## Auto Run Result

Built.
