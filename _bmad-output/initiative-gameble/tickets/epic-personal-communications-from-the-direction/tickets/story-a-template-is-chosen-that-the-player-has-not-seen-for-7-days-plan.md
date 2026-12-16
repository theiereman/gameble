---
title: 'A template is chosen that the player has not seen for 7 days'
type: feature
ticket: '4'
created: '2026-12-16'
status: built
baseline_revision: 'a3182ebd7d8635bd391b18d78bc70b687e2758d1'
route: full
route_source: pinned
risk: medium
review: thorough
review_source: pinned
lenses_ran: [blind-hunter, edge-case-hunter, verification-gap, intent-alignment]
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred:
  - summary: >-
      A beacon posted after midnight UTC records a message shown in the previous window in the new window, so the next day's choice may repeat it.
    evidence: |-
      The window is a UTC day and seen_at is the beacon time; the hub ticket owns the window length and may carry the shown window.
    location: >-
      app/domains/game/app/operations/game/record_personal_message_seen.rb
    severity: medium
  - summary: >-
      The seen history is not in the personal-data export, and the privacy retention copy does not state the 30 day purge.
    evidence: |-
      Like the bell reads, the table is erased with the account and named in the delete dialogs; the author decides on export and retention wording.
    severity: low
  - summary: >-
      Two concurrent beacons can write two rows and two events; no unique index guards the window.
    evidence: |-
      The history groups rows, so the choice is unaffected.
    severity: low
---

<intent-contract>

## Intent

**Traces:** R4

**Problem:** Nothing remembers which personal message a player saw, so the same mechanism could be shown again within a week.

**Approach:** A pure choice picks a template of the player's situation whose mechanism was not seen in the 7 days before the window, deterministically from player and window; a per-player table written only by an operation, reached from a POST beacon, records what was seen.

## Boundaries & Constraints

**Always:** A GET never writes; the table is written only by `Game::RecordPersonalMessageSeen`, which publishes one event inside its transaction; the player comes from the session, the message from situation, register and mechanism names validated against the library; no database id is exposed; the history is deleted with the account.

**Never:** No hub UI (the next ticket wires it); no English templates; no write on a GET.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R4-1 | Fresh mechanism | Some mechanisms seen in the last 7 days | One of the others, the same on reload in the window | No error expected |
| R4-2 | All seen | Every mechanism of the situation seen within 7 days | The least recently seen one | No error expected |
| R4-3 | Two players | Same mechanism seen by one only | The other may still be offered it | No error expected |
| R4-4 | No library | Locale or situation without template | nil | No error expected |
| R4-5 | Beacon | Valid message, signed in | 204, one row; again in the window, no new row | Unknown message: 422, nothing written; visitor: refused |

</intent-contract>

## Code Map

- `app/domains/game/app/queries/game/personal_message_choice.rb` -- the choice and the window
- `app/domains/game/app/queries/game/personal_message_history.rb` -- seen mechanisms of a player in a span
- `app/domains/game/app/operations/game/record_personal_message_seen.rb` -- the only writer; `purge_personal_message_views.rb` and its job purge after 30 days
- `app/controllers/personal_message_seens_controller.rb`, policy, route -- the beacon, patterned on the release note view beacon and the bell read
- `app/domains/game/app/operations/game/release_player.rb` -- deletes the rows with the account

## Tasks & Acceptance

**Execution:**
- [x] migration, model, event, schema -- the table
- [x] choice, history, operation, purge operation and job, recurring entry -- the logic
- [x] controller, policy, route -- the beacon
- [x] account deletion, delete dialog texts in both locales -- privacy
- [x] tests for each

**Acceptance Criteria:**
- R4-1..R4-5 as in the matrix; two players can share a mechanism; one player never gets it twice within 7 days.

## Implementation Notes

- The window is one UTC day for now (`PersonalMessageChoice::WINDOW`); the hub ticket may change it. Only history before the window counts, so recording the shown message does not change a reload.
- The beacon identifies the message in the path (situation, register, mechanism), so the existing seen controller works unchanged.
- The history is deleted with the account and named in the delete dialogs; like the bell reads it is not in the personal-data export.
- A concurrent double beacon could write two rows; harmless, the history groups them.

## Plan Change Log

## Review Triage Log

### 2026-12-16 - Review pass
- verdicts: 24 findings - high 0, medium 1, low 4, false 3, maybe-false 0 (rest carried as notes)
- findings:
  - `[medium]` `[defer]` beacon after midnight UTC records in the next window - hub ticket owns the window
  - `[low]` `[patch]` no test that every library key has a route - test added
  - `[low]` `[defer]` export absent, retention copy, concurrent double beacon - see deferred
  - `[false]` `[reject]` same mechanism under the other register - a mechanism is situation plus register plus name by design
  - `[false]` `[reject]` any library message can be marked seen - only the player's own future choices are affected
  - `[low]` `[reject]` lazy history default, pluck-then-delete purge, weak visitor assertion, fallback repeats when exhausted (by design, R4-2) - negligible

## Verification

**Commands:**
- `bin/rails test app/domains/game/test/personal_message_choice_test.rb app/domains/game/test/record_personal_message_seen_test.rb test/controllers/personal_message_seens_controller_test.rb test/policies/personal_message_seen_policy_test.rb test/config/recurring_purge_personal_message_views_test.rb test/domains/accounts/delete_player_game_release_test.rb test/controllers/accounts_controller_test.rb` -- expected: green
- `bundle exec packwerk check`, `bundle exec i18n-tasks missing`, `bundle exec i18n-tasks unused` -- expected: clean

## Auto Run Result

Status: built
- Summary: per-player seen history table, pure deterministic choice with the 7 day rule and least-recently-seen fallback, operation and POST beacon, purge job, deletion with the account.
- Review: 1 patch (route test), 3 deferred, rest rejected. followup_review_recommended: false.
- Verification: listed tests green, packwerk, i18n-tasks, rubocop, planning/size/cross-domain checks, zeitwerk, brakeman clean.
