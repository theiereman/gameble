---
title: 'Each event has a written fallback and a daily spend guard'
type: feature
ticket: '3'
created: '2026-12-16'
status: built
baseline_revision: '45a056d8e9f59397fad1461b34cd01d0106ffff0'
route: full
route_source: pinned
risk: low
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
followup_review_recommended: false
context: ['_bmad-output/initiative-gameble/spec-gameble/brotherhood-tone.md']
warnings: []
deferred:
  - summary: >-
      Two drafts for one event can be created by a double click or a job racing staff, since the event has no unique index.
    evidence: |-
      The already-drafted check is a read before the create; no unique partial index on the event column.
    location: >-
      app/domains/accounts/app/operations/accounts/draft_fallback_communication.rb
    severity: low
---

<intent-contract>

## Intent

**Traces:** R4, R5

**Problem:** With no key or past the budget, a published season has no announcement for staff to publish, and generation has no cost ceiling.

**Approach:** A registry of event kinds maps to hand-written FR/EN fallback keys; staff turn one into an unpublished draft through an operation; generated drafts are capped per UTC day by an environment setting, 0 or off disabling generation.

## Boundaries & Constraints

**Always:** Fallback texts in the Brotherhood voice, at most 280 characters, no invented numbers or rewards; writes only through operations; every string in en.yml and fr.yml.

**Never:** Automatic publication; other event kinds than season published; a scheduling screen.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R4-1 | Use fallback | Recent published season with no draft | Unpublished non-generated draft with the FR/EN fallback | No error expected |
| R4-2 | Unknown or already drafted event | Unregistered kind or event with a draft | Nothing created | Failure(:unknown_announcement_event) or Failure(:announcement_already_drafted) |
| R5-1 | Under limit | Fewer drafts today than the limit | Draft requested | No error expected |
| R5-2 | Limit or switch | Limit reached, or limit 0/off | No draft requested; job logs one line and ends | Failure(:announcement_limit_reached) or Failure(:announcement_generation_off) |

</intent-contract>

## Code Map

- `app/domains/accounts/app/values/accounts/announcement_events.rb` -- registry of kinds to fallback keys
- `app/domains/accounts/app/values/accounts/announcement_spend_guard.rb` -- daily limit from stored generated drafts
- `app/domains/accounts/app/operations/accounts/draft_fallback_communication.rb` -- creates the draft
- `app/domains/accounts/app/operations/accounts/draft_exceptional_communication.rb` -- consults the guard
- `app/domains/game/app/jobs/game/draft_season_announcement_job.rb` -- logs one line when the guard stops it
- `app/controllers/back_office/exceptional_communications_controller.rb`, policy, view, route -- the action
- `config/initializers/anthropic.rb`, `config/deploy.yml`, `.env.example`, `docs/operations.md` -- setting

## Tasks & Acceptance

**Execution:**
- [x] Registry, guard, fallback operation, event column migration
- [x] Back-office action, policy, route, view, locales
- [x] Job log line; deploy.yml, .env.example, docs
- [x] Tests for each

**Acceptance Criteria:**
- R4: WHEN a recent published season has no draft, the back office shall offer "Use the fallback text", which saves an unpublished draft.
- R5: WHILE today's generated drafts reach the limit, or the limit is 0 or off, the system shall request no draft and the job shall log one line.

## Implementation Notes

Reused the stopped build's work (applied from the stash after checking it): the previous plan lived under an old path. Fallback texts are for the author to review.

## Verification

**Commands:**
- `bin/rails test app/domains/accounts/test app/domains/game/test/draft_season_announcement_job_test.rb test/controllers/back_office/exceptional_communications_controller_test.rb` -- expected: pass

## Review Triage Log

### 2026-12-16 - Review pass
- verdicts: 5 findings - high 0, medium 0, low 1, false 0, maybe-false 0 (4 negligible)
- findings:
  - `[low]` `[defer]` duplicate-draft race on the event key - needs a unique index migration; staff-only action, harmless duplicate.
  - `[low]` `[reject]` no log line when no key - matches the ticket; the fallback list is the trace.
  - `[low]` `[reject]` job reads the guard's refusal codes - public values path, packwerk passes.
  - `[low]` `[reject]` fallback offered for the latest recent season only - matches the ticket's "recent season".
  - `[low]` `[reject]` deploy.yml also passes the model - required by the ticket.

## Auto Run Result

Status: built
- Summary: fallback registry and texts, back-office "Use the fallback text" action through Accounts::DraftFallbackCommunication, daily spend guard with job log line, setting wired in initializer, deploy.yml, .env.example, docs/operations.md.
- Review: 0 patches, 1 deferred, 4 rejected.
- Follow-up review recommended: false
- Verification: 533 accounts/job/controller tests pass; zeitwerk, packwerk, rubocop, planning refs, file sizes, cross-domain checks pass; schema regenerated identical.
