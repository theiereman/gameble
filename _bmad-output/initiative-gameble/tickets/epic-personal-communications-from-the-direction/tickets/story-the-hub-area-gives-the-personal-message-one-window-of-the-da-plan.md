---
title: 'The hub area gives the personal message one window of the day'
type: feature
ticket: '5'
created: '2026-12-16'
status: done
baseline_revision: '281deb547e4f16cf25d4bfb6847c1b6ce95bc467'
route: full
route_source: pinned
risk: high
review: thorough
review_source: pinned
lenses_ran:
  - blind-hunter
  - edge-case-hunter
  - verification-gap
  - intent-alignment
review_loop_iteration: 0
followup_review_recommended: false
context:
  - AGENTS.md
  - docs/design-system.md
warnings: []
deferred:
  - summary: >-
      The personal choice reads live week facts, so a state change inside the window (pack opened, trade) can change the shown message on reload.
    evidence: |-
      Only the history read is pinned to the day start; PlayerWeekFacts runs at now. Pinning facts to the window would make the quoted rank stale, a product decision.
    location: >-
      app/domains/game/app/queries/game/hub_personal_message.rb:9
    severity: medium
---

<intent-contract>

## Intent

**Traces:** R5, R6

**Problem:** The hub area shows only the daily library message and a staff exceptional communication; the personal message chosen by Game::PersonalMessageChoice is never shown, and a beacon posted after midnight UTC records the message in the next day's window.

**Approach:** The hub area keeps four UTC windows a day. The third window (12:00 to 17:59 UTC) shows the player's personal message when there is one, else the daily message exactly as today; the area carries the `seen` beacon of the shown window so the view is recorded after display, never during the GET.

## Boundaries & Constraints

**Always:** Windows 00:00 and 12:00 are never exceptional; the exceptional communications keep 06:00 and 18:00 unchanged. Nothing about the personal message is computed outside the 12:00 window, nor for a locale with no personal templates. A GET never writes. The personal text is rendered only from the reviewed library (no model call). Facts, situation and choice are computed for the current player only. Strings in en.yml and fr.yml.

**Never:** No change to the 64.1-64.4 selection rules, the library, the exceptional communications' windows, or the rotation of the daily messages. No browser storage, no new Stimulus controller (reuse `seen`). No `style` attribute, no script-built markup.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R6 | Personal window | French player with facts and a situation, 12:00 to 17:59 UTC | Area shows the chosen template text, a personal-communication tag, and a `seen` beacon to the message's endpoint with the shown window | None |
| R6 | Other windows | Same player at 00:30, 06:30, 18:30 UTC | Daily message (or the exceptional text at 06:00 and 18:00 when active); no tag, no beacon, no facts query | None |
| R6 | No personal message | Private, banned, bot player, or no situation, 12:30 UTC | Daily message of that window, no tag, no beacon | None |
| R6 | English | English player at 12:30 UTC | Daily message, and no facts query | None |
| R5 | Stability | Reload in the window, before and after the beacon | Same text and mechanism | None |
| R4 | Late beacon | Beacon with the shown window posted after midnight UTC | Recorded inside the shown day, not the new day | Window not a day start, in the future, or older than two days: Failure(:unknown_window), 422 |

</intent-contract>

## Code Map

- `app/controllers/pages_controller.rb` -- `home` sets `@direction_communication`; add `@personal_message` only in the personal window.
- `app/domains/accounts/app/queries/accounts/direction_communication.rb` -- owns the windows (`EXCEPTIONAL_WINDOWS = [1, 3]`); add the personal window (number 2 of 4) and `personal_window?(time)`.
- `app/domains/game/app/queries/game/personal_message_choice.rb` -- `window_start(now)` (one UTC day), `call(player:, facts:, window_start:, locale:)`; history read is `before: window_start`, so the choice is stable all day and the day's own views never change it.
- `app/domains/game/app/queries/game/player_week_facts.rb`, `player_situation.rb`, `personal_templates.rb` -- reuse; facts return nil for private, banned, deleted and bot players.
- `app/domains/game/app/operations/game/record_personal_message_seen.rb` -- records the view at `now`, window = `window_start(now)`; add the shown window.
- `app/controllers/personal_message_seens_controller.rb`, `config/routes.rb:100` -- POST endpoint; read an optional `window` param (epoch seconds).
- `app/views/pages/_direction_communication.html.erb`, `app/views/pages/home.html.erb:20`, `app/frontend/styles/direction-communication.css` -- the area; `data-controller="seen"` with `data-seen-url-value` is the beacon (see `app/views/pages/_welcome.html.erb`, `app/frontend/controllers/seen_controller.ts`).
- `test/controllers/hub_direction_communication_test.rb`, `test/controllers/pages_controller_test.rb` (`PLAYER_HUB_QUERIES = 55`, the count test travels to a Thursday at 12:00, inside the new window), `test/system/hub_test.rb`, `test/system/exceptional_communications_test.rb` (travel to 12:30 must still see the daily message), `app/domains/game/test/record_personal_message_seen_test.rb`, `test/controllers/personal_message_seens_controller_test.rb`.

## Tasks & Acceptance

**Execution:**
- [x] `app/domains/game/app/queries/game/hub_personal_message.rb` -- new query `call(player, locale:, now:)` returning `Game::PersonalTemplates::Template` plus its window start (a small Data), or nil: nil unless the locale has personal templates (`I18n.exists?`), facts exist and `PersonalMessageChoice` returns one -- keeps the hub free of the pipeline, one facts read.
- [x] `app/domains/accounts/app/queries/accounts/direction_communication.rb` -- add the personal window and `personal_window?(time)`; `at` unchanged.
- [x] `app/controllers/pages_controller.rb` -- compute `@personal_message` only when `personal_window?(now)`, use one `now` for both calls.
- [x] `app/domains/game/app/operations/game/record_personal_message_seen.rb` and `personal_message_seens_controller.rb` -- accept the shown window; validate (day start, not future, within two days, else `:unknown_window`); `seen_at` is `now` capped to the last second of the shown day; "already seen" looks at the shown day; controller maps `unknown_window` to 422.
- [x] `app/views/pages/_direction_communication.html.erb`, `home.html.erb`, `direction-communication.css`, `config/locales/en.yml`, `fr.yml` -- show the personal text with a small muted kind line ("Personal communication" / "Communication personnelle") under the existing h2, and a hidden `seen` beacon element whose url is `personal_message_seen_path(situation:, register:, mechanism:, window:)`; the area keeps its heading and discreet style.
- [x] Tests -- hub controller test in every window (personal player, private player, English player, exceptional active at 18:30, reload stable, no write on GET via the read-only guard, beacon URL), operation and endpoint tests for the shown window (late beacon lands in the shown day, bad windows refused), hub query-count tests (move the existing count test out of the personal window; add one in the window with a fixed count independent of history, and assert no extra query at other hours and for English), system test with time travel (12:30 personal, 00:30 daily, beacon records the view, same after reload); fixture test stays frozen at 9:00 (regenerate only with `HTML_FIXTURES=write`).

**Acceptance Criteria:**
- R6: WHEN the hub loads at 12:00 to 17:59 UTC for a player with a personal message, the area shall show that text, the personal-communication tag and the beacon.
- R6: WHEN the hub loads in any other window, the area shall show the daily or the active exceptional message, as before, with no personal computation.
- R6: WHEN the player has no personal message, or reads English, the area shall show the daily message and run no facts query.
- R5: WHEN the hub reloads in the window, the area shall show the same message.
- R4: WHEN a beacon for a shown day arrives after midnight UTC, the system shall record the view inside the shown day.

## Implementation Notes

## Plan Change Log

## Review Triage Log

### 2026-12-16 — Review pass (follow-up, four independent lenses)
- verdicts: 24 findings — high 0, medium 3, low 4, false 7, maybe-false 0 (10 rejected as negligible or settled elsewhere, counted below)
- findings:
  - `[medium]` `[defer]` stability: facts read at now can change the pick on reload after a state change (blind, edge) — real but pinning facts makes the quoted rank stale; deferred.
  - `[medium]` `[patch]` count test recorded views inside the current day, which the history read (before day start) never sees (verification-gap) — views now recorded on earlier days.
  - `[medium]` `[patch]` no test that a French player reads no facts outside the personal window (verification-gap) — added.
  - `[low]` `[reject]` huge or negative window raises 500 (blind, edge) — false: Time.at accepts it and the range check returns Failure(:unknown_window), 422.
  - `[low]` `[reject]` Integer accepts "1_0" or spaces (edge) — only a valid day start passes the range check, harmless.
  - `[low]` `[reject]` area not rendered but personal computed when no direction communication (edge) — false: the daily message always exists.
  - `[low]` `[reject]` beacon can record any known template for the last two days (edge) — the endpoint always accepted any known message; not caused by this change.
  - `[low]` `[reject]` seen_at capped to day end blurs history (blind) — intended by R4.
  - `[low]` `[reject]` banned, bot, no-situation, no-choice and 06:30 exceptional test gaps, weak system reload assertion, no direct HubPersonalMessage test — covered by 64.1-64.4 tests or negligible.
  - `[low]` `[reject]` locale key order, French wording, tag accessibility, controller line length — cosmetic.
  - `[false]` `[reject]` no test asserts no model call (verification-gap, alignment) — the library renders text and the code has no model client.
  - `[false]` `[reject]` plan hygiene (empty logs, unticked tasks, lenses_ran empty) — settled by this pass; window count and rank quote belong to earlier tickets.
  - Also fixed outside the review: the four packwerk privacy offenses; the endpoint test now reads through Game::PersonalMessageHistory.

## Design Notes

The 64.4 history window is one UTC day and the choice reads history strictly before that day's start, so a view recorded during the day never alters the day's choice: stability holds by construction. The beacon carries the shown day's start so a cached page replayed later still records into its own day. The personal window knowledge sits in `Accounts::DirectionCommunication` next to the exceptional windows (Game depends on Accounts, not the reverse); the controller composes both.

## Verification

**Commands:**
- `bin/rails test test/controllers/hub_direction_communication_test.rb test/controllers/pages_controller_test.rb test/controllers/personal_message_seens_controller_test.rb app/domains/game/test/record_personal_message_seen_test.rb app/domains/accounts/test/direction_communication_test.rb` -- expected: green
- `bin/rails test test/system/hub_test.rb test/system/exceptional_communications_test.rb` -- expected: green
- `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `bundle exec rubocop` on touched files, `bundle exec i18n-tasks missing unused` (never `normalize`), `script/check_planning_references`, `script/check_file_sizes`, `script/check_cross_domain_sql`, `script/check_operation_steps`, `npm run format:check`, `npm run lint:css` -- expected: clean

## Auto Run Result

Status: done

Follow-up pass with four independent lenses. Patched: 2 medium (history-independent query count test, French no-facts outside the window). Deferred: 1 medium (live facts can change the pick within the window). The rest rejected with reasons in the triage log. Packwerk now clean: the endpoint test reads through Game::PersonalMessageHistory.
Files changed: test/controllers/pages_controller_test.rb, test/controllers/hub_direction_communication_test.rb, test/controllers/personal_message_seens_controller_test.rb, this plan.
Verification: touched tests green; packwerk, zeitwerk, rubocop, prettier, eslint, stylelint and script/check_* clean.
Follow-up review recommended: false (no high patched).
