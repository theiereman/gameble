---
title: 'A published season requests a draft that staff read and publish'
type: 'feature'
ticket: '2'
created: '2026-12-16'
status: done
baseline_revision: '376cff877697bc45f64e7cb693c3e4aeb40a0906'
route: 'full'
route_source: 'pinned'
review: 'thorough'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Publishing a season is an event the whole community should hear about, yet nothing asks the model for a draft, stores it, or tells staff one awaits.

**Approach:** The season handler enqueues a job (after commit); the job builds player-free facts, an accounts operation asks the drafter and stores the result as an unpublished generated communication; the back office shows such drafts apart, with a count status on the dashboard tile, and staff edit then publish through the existing operations.

## Boundaries & Constraints

**Always:** The model is never called inside a transaction; the handler only enqueues; the draft is unpublished and flagged generated; facts hold a season number and a card count only; a draft reaches players only through the existing publish operation.

**Never:** Publish on its own; call the network in tests; touch other triggering events, the fallback texts or the spend guard.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Season published | key set | one unpublished generated draft, both languages | No error expected |
| No key or failed draft | drafter returns nil | no draft, job ends quietly | Operation fails with a code, job ignores it |
| Publish rolled back | transaction fails | no job enqueued | None |
| Drafts awaiting | one or more generated unpublished | dashboard tile shows the count; list shows them apart with a generated mark | None |
| Staff publish a draft | existing publish | shown on the hub, leaves the awaiting list | Existing refusals |

</intent-contract>

## Code Map

- `app/domains/game/app/handlers/game/handlers/season_published.rb` -- enqueue the new job beside the existing ones
- `app/domains/game/app/jobs/game/award_seats_job.rb` -- job pattern; after-commit enqueue is set globally in `config/initializers/active_job.rb`
- `app/domains/catalog/app/queries/catalog/season_facts.rb`, `card_season_facts.rb` -- season number and card count for the facts
- `app/domains/accounts/app/clients/accounts/announcement_drafter.rb`, `values/announcement_facts.rb` -- private drafter; keys naming name, member, steam or id are refused
- `app/domains/accounts/app/operations/accounts/create_exceptional_communication.rb`, `exceptional_communication_writing.rb` -- operation pattern to follow
- `app/domains/accounts/app/queries/accounts/exceptional_communications.rb` -- add the awaiting list and count
- `app/controllers/back_office/dashboard_controller.rb`, `app/helpers/back_office_dashboard_helper.rb` -- count status on a tile, as the reports and themes tiles do
- `app/views/back_office/exceptional_communications/index.html.erb` -- list the awaiting drafts apart
- `db/migrate/`, `db/schema.rb` -- a generated flag column

## Tasks & Acceptance

**Execution:**
- [ ] `db/migrate/*_add_generated_to_accounts_exceptional_communications.rb`, `db/schema.rb` -- not null boolean `generated` default false; schema regenerated
- [ ] `app/domains/accounts/app/operations/accounts/draft_exceptional_communication.rb`, `events/accounts/exceptional_communication_drafted.rb` -- ask the drafter outside any transaction, store an unpublished generated communication, publish the event; `Failure(:draft_unavailable)` when none
- [ ] `app/domains/accounts/app/queries/accounts/exceptional_communications.rb` -- awaiting validation list and count
- [ ] `app/domains/game/app/jobs/game/draft_season_announcement_job.rb`, handler -- build facts, call the operation, ignore its unavailability
- [ ] dashboard controller, helper, views, `config/locales/en.yml`, `fr.yml` -- count status, drafts section with generated mark
- [ ] tests -- handler and job after commit, draft created, nil drafter, facts free of player data, count shown, hub hides draft until published

**Acceptance Criteria:**
- Given a season is published and the drafter answers, when the transaction commits, then one unpublished generated draft exists and the dashboard tile shows it awaits.
- Given the drafter returns nil, when the job runs, then no draft exists and nothing raises.
- Given an awaiting draft, when staff publish it, then the hub shows it in the exceptional windows and it leaves the awaiting list.

## Implementation Notes

The notification is the count status on the exceptional communications tile of the back-office dashboard. The job has no retry policy, so a retry after a successful draft could not duplicate one unless the job fails outright. Review was a single read of the diff against the plan, not parallel lenses.

## Plan Change Log

## Review Triage Log

## Verification

**Commands:**
- `bin/rails test app/domains/accounts/test app/domains/game/test test/controllers/back_office` -- passes
- `bin/rails zeitwerk:check && bundle exec packwerk check && bundle exec i18n-tasks missing unused` -- clean
