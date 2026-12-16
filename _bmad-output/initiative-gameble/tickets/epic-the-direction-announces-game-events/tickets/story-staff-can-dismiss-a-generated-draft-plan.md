---
title: 'Staff can dismiss a generated draft'
type: feature
ticket: 4
created: '2026-12-16'
status: built
baseline_revision: '36ed366706f5879f91e0eb66e6f83c2b533ca3de'
route: full
route_source: pinned
risk: low
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Traces:** none

**Problem:** No action sets a generated draft aside, and a generated communication that is published then withdrawn returns to the drafts to read and the dashboard count.

**Approach:** A nullable `dismissed_at` marks a row as no longer awaiting; a new administrator-only operation sets it, and withdraw sets it too, so `awaiting_validation` is "generated, unpublished, not dismissed".

## Boundaries & Constraints

**Always:** One operation, one event inside its transaction, row locked; POST by token; Pundit policy; strings in both locales.

**Never:** Change the daily rotation or the publish flow; add a dismissed list or an undo.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| D-1 | Dismiss draft | generated unpublished draft | dismissed_at set, event published, not awaiting, count drops | none |
| D-2 | Dismiss published | published row | refused | Failure(:communication_already_published) |
| D-3 | Dismiss twice | dismissed row | refused | Failure(:communication_already_dismissed) |
| D-4 | Withdraw generated | published generated row | withdrawn and dismissed_at set, not awaiting | none |
| D-5 | Fallback after dismissal | event whose draft was dismissed | offer does not reappear; explicit fallback refused as already drafted | Failure(:announcement_already_drafted) |

</intent-contract>

## Code Map

- `app/domains/accounts/app/models/accounts/exceptional_communication.rb` -- `awaiting_validation` scope
- `app/domains/accounts/app/operations/accounts/withdraw_exceptional_communication.rb` -- sibling to mirror, also sets dismissed_at
- `app/domains/accounts/app/operations/accounts/exceptional_communication_writing.rb` -- shared helpers
- `app/controllers/back_office/exceptional_communications_controller.rb`, `app/policies/back_office/exceptional_communications_policy.rb`, `config/routes/back_office.rb`, `_communication.html.erb` -- action, policy, route, button

## Tasks & Acceptance

**Execution:**
- [x] `db/migrate` -- add nullable dismissed_at (expand); regenerate schema
- [x] model, withdraw op, new `DismissExceptionalCommunication` + `ExceptionalCommunicationDismissed` event
- [x] controller action, policy, route, button, locales (en, fr) incl. error code and notice
- [x] tests: operation, controller, policy

**Acceptance Criteria:**
- WHEN staff dismisses a draft, the system shall drop it from the list and the dashboard tile count.
- WHEN a generated communication is withdrawn, the system shall not count it as awaiting.
- IF the communication is published or already dismissed, THEN the operation shall fail with a coded failure and publish no event.
- WHEN a non-administrator posts the dismissal, the system shall refuse it.

## Implementation Notes

Withdraw sets dismissed_at on generated rows only. Dismissed rows remain in the general list.

## Plan Change Log

## Review Triage Log

### 2026-12-16 - Review pass
- verdicts: 6 findings - high 0, medium 1, low 2, false 1, maybe-false 0 (2 rejected as noted)
- findings:
  - `[medium]` `patch` dismissed row still shows Dismiss in the general list -- button now hidden when dismissed_at is set
  - `[low]` `patch` withdraw marked manual communications -- now only generated ones; test added
  - `[low]` `reject` dismissed rows stay in the general list with Publish -- kept on purpose: the plan forbids a dismissed list and staff may still publish one deliberately
  - `[low]` `reject` publish keeps dismissed_at -- harmless, awaiting needs unpublished; not worth a branch
  - `[false]` `reject` concurrency in dismiss -- lock! reloads the row before the checks
  - `[low]` `reject` fallback_offers not tested at HTTP level -- it reads the same drafted? query tested

## Design Notes

A dismissed draft keeps its `event`: the unique index and `drafted?` still claim the event, so the fallback offer does not return and an explicit fallback is refused as already drafted. This is the simplest consistent rule; a draft is never deleted.

## Verification

**Commands:**
- `bin/rails test app/domains/accounts/test test/controllers/back_office/exceptional_communications_controller_test.rb test/policies/back_office/exceptional_communications_policy_test.rb` -- expected: pass

## Auto Run Result

Status: built

- Summary: dismissed_at column, DismissExceptionalCommunication operation and event, admin-only POST dismiss by token, button on generated drafts, withdraw of a generated communication dismisses it, awaiting_validation excludes dismissed.
- Review: 2 patches applied, 4 rejected (see triage log), none deferred.
- Follow-up review recommended: false
- Verification: accounts domain tests, back office controller tests and policy test pass; zeitwerk, packwerk, rubocop, i18n missing clean.
- Residual risk: a dismissed row stays visible in the general list and can still be published.
