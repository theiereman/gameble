---
title: 'The staff queue counts what awaits a decision, live'
type: 'feature'
ticket: '5'
created: '2026-12-16'
status: done
baseline_revision: '896b896d5e7e1feb48e536de466a039c1b01e06b'
route: 'full'
route_source: 'auto'
risk: 'medium'
review: 'quick'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/docs/design-system.md'
  - '{project-root}/_bmad-output/initiative-gameble/tickets/epic-trade-threads-and-the-staff-queue/epic-trade-threads-and-the-staff-queue.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** R5

**Problem:** A flagged or reported name, a profile report and a message report wait for staff with nothing to say so, and a flagged name has no staff way out.

**Approach:** `Game::Squads::NamesAwaitingReview` and `Accounts::PendingReports` are merged by the web layer's `StaffQueue`, one item per subject (one per squad whether flagged, reported or both). A staff-only slot before the bell shows the count and lists the items; a job after commit sends the count to each staff player's private stream.

## Boundaries & Constraints

**Always:** Staff only: the slot, the list and the two decisions each have a Pundit policy; the job re-checks the staff role when it runs and sends the value it computed then. A GET writes nothing. The two buttons post the name key the staff saw; a changed name answers a stale row. No database id in a URL, DOM id or stream.

**Never:** The slot in the back-office; a polling count; the native apps' own bar (their client code is outside the web layer).

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R5-1 | Three items | flagged name, profile report, message report | count 3 | none |
| R5-2 | Name kept or refused | staff posts the key they saw | row and count drop, the open reports of the name close | stale row on `:name_changed` |
| R5-3 | Flagged and reported name | both | one item | none |
| R5-4 | Non-staff | player or visitor | no slot, list and decisions refused, no broadcast | forbidden |
| R5-5 | Demoted staff | role removed, page still open | receives nothing more | none |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/queries/game/squads/names_awaiting_review.rb` -- flagged and unchecked live names, plus the reported ones among given tokens; excludes pending and dissolved squads.
- `app/domains/accounts/app/queries/accounts/staff_players.rb` -- staff accounts in good standing.
- `app/models/staff_queue.rb` -- merge, oldest first, `count` from the same call; `staff_queue_stream.rb` -- the events of AD-79, batched after commit; `app/jobs/staff_queue_job.rb` -- count and `staff-queue-updated` signal to each staff private stream per locale.
- `StaffQueuesController#show` (frame) and `StaffQueueNamesController#keep|decline` (`DismissNameFlag`, `ConfirmNameFlag`), policies `StaffQueuePolicy` and `StaffQueueNamePolicy`, routes under `staff-queue`.
- `shell/_staff_queue`, `staff_queues/*`, `staff_queue_names/*.turbo_stream.erb`, `staff-queue.css`, `staff_queue_controller.ts` with `lib/staff_queue.ts` (reload on the signal, focus after a decision), the `inbox` icon in `script/pixel_art/export.mjs`, a row in `docs/design-system.md`.

## Tasks & Acceptance

**Execution:**
- [x] queries, `StaffQueue`, stream and job, subscribed in `event_store.rb`
- [x] controllers, policies, routes, views, locales, css, icon, design-system row
- [x] Stimulus controller and lib; fixtures from the server markup
- [x] model, job, controller, policy, vitest and system tests

**Acceptance Criteria:**
- R5: WHEN a name is flagged, a profile and a message are reported, the count is 3; WHEN the name is refused, it is 2 on an open staff page without a reload.
- R5: WHEN the account is not staff, no slot is rendered and nothing is broadcast to it.

## Implementation Notes

- Profile report whose reasons include an inappropriate name reads "Username reported", any other "Profile reported". A reported squad whose name cannot be decided (pending or dissolved) opens the reports page.
- The decision answer swaps the list and the count in; the list carries no address after that, so the controller gives it one when the signal arrives.
- Native top bar: the slot is in the page but the apps' bar does not read it yet.
