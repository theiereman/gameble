---
title: 'A finished mission is announced, and its capsule waits 14 days'
type: feature
ticket: '5'
created: '2026-12-25'
status: built
baseline_revision: '906483c040e15d694f24991c7cfc07387b1bfa66'
route: full
route_source: auto
risk: medium
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context: [_bmad-output/initiative-gameble/tickets/epic-personal-missions/tickets/story-a-finished-mission-is-announced-and-its-capsule-waits-14-day.md, _bmad-output/initiative-gameble/spec-gameble/personal-missions.md, docs/design-system.md]
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E65-REQ-08, E65-REQ-09, E65-REQ-10, E65-REQ-11, INV-1

**Problem:** A player away from the hub does not learn that a mission is finished, and a capsule not collected before the change is lost.

**Approach:** A finished mission shows one notice on the screen the player is on and turns its hub line to "Récupérer" live. At the change, finished missions not collected wait 14 days on one line at the top of the panel, and one click collects them all.

## Boundaries & Constraints

**Always:**
- INV-1: one capsule per mission, whatever two clicks or two jobs do at once.
- Architecture rules AD-87 and AD-13 as written: the notice is `Game::MissionCompleted`'s, sent by the private stream's job; waiting is derived, no job expires it; all waiting capsules in one transaction, each of its own kind.
- The author's decisions in the story's Notes, texts included.

**Never:** A phone notification, a bell line or a reminder. Any change to the collection of a running mission, the daily capsule, the quota's reward or the completion figures.

## I/O & Edge-Case Matrix

The story's Verification table is the matrix, row for row; each row needs a test in the layer it names.

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E65-REQ-09 | Two missions at once | One trade finishes the day's and the week's | Two notices | none |
| E65-REQ-09 | Collected first | Collected before the job runs | No record twice, no late notice | none |
| E65-REQ-11 | Last day | Changed on 2 January 00:00 UTC | Offered to 15 January 23:59:59, gone on 16 January | Refused, nothing given |
| INV-1 | Two clicks | Same instant | Each capsule once | Second refused |
| E65-REQ-10 | No season | Capsules waiting | Line kept | No-season refusal |
| E65-REQ-10 | Release recording | Run twice | One record, no notice | none |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/**/missions/*` -- `Complete` already publishes `MissionCompleted` only on an insert; `CollectCapsule` holds the draw of each kind, to share; `MissionCapsulesCollected` carries `pack_ids`
- `app/models/player_stream.rb`, `app/jobs/player_stream_job.rb`, `app/views/player_streams/_update.turbo_stream.erb` -- the notice follows the achievements' (`after_reveal: true`, both locales); topic `bank` already refreshes the hub (`live-refresh`, signal `bank-updated`)
- `test/domains/game/achievement_toasts_test.rb`, `test/jobs/player_stream_job_test.rb` -- the tests to follow
- `app/views/missions/_panel.html.erb`, `_line.html.erb`, `missions_focus_controller.ts`, `bonus_arc_controller.ts`, `styles/missions.css` -- the waiting line above the first section
- `app/controllers/mission_capsules_controller.rb`, `concerns/missions_streaming.rb`, `config/routes.rb` -- a second POST for the waiting ones
- The hub at midnight UTC: `countdown_controller.ts` (`refresh`) and `missions_focus_controller.ts` (`leaving`, `morphed`) -- see what story 65.2 already does before adding anything
- Release recording: `app/domains/game/app/jobs/game/backfill_achievements_job.rb`, `app/domains/game/lib/tasks/game.rake`, `bin/docker-entrypoint:5` -- idempotent one-off tasks run at boot; a later boot must not record anything the first one did not
- `app/views/pages/how_it_works.html.erb`, both locales

## Tasks & Acceptance

**Execution:**
- [x] notice -- event to private stream, one toast per mission, held during a reveal, hub refreshed
- [x] `CollectWaiting`, waiting query, route, stream, refusals -- all or nothing, 14 days
- [x] waiting line, focus after it goes, flight, styles, both locales, How it works
- [x] release recording -- silent, idempotent, run at the deploy
- [x] tests -- every row of the story's Verification table

**Acceptance Criteria:**
- E65-REQ-10: WHEN the hub is compared with the mockups, the waiting line shall match them at 1440px and 390px.
- WHEN the recording runs on a later boot, no notice shall leave and no completion figure of a past period shall change.

## Implementation Notes

- Author's instruction (2026-12-25): the five stories are built in a chain, so this plan went on without a stop for approval; it has no open question.

## Plan Change Log

## Review Triage Log

| Finding | Verdict | Route | Evidence |
|---------|---------|-------|----------|
| A first boot that records nothing leaves the next one free to record, which could swallow a notice | low | reject | True only while no completion exists at all; the capsule itself is never lost. A marker of its own would cost a column for that single case. |
| A mission finished between the recording and the traffic switch is not recorded | low | reject | The hub reads progress live, so the player still collects it until the day or week ends; only the 14-day wait is missed, for the moments of one deploy. The author asked for a single recording. |
| Two "Récupérer" buttons in a row touch on a phone (seen in the screenshots) | low | patch | 4px added between two lines that both hold a button. |

## Design Notes

- Only the live broadcast shows the notice, so an absent player never gets one.
- System tests: only the live notice on another screen, the live line on the hub and midnight with the hub open.

## Verification

**Commands:**
- `bin/rails test` and the system tests of the hub -- expected: green
- `npx vitest run`, `npx tsc --noEmit`, `npm run lint:js`, `npm run lint:css`, `npm run format:check` -- expected: clean
- `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `bin/rubocop`, `bundle exec i18n-tasks missing` -- expected: clean

**Manual checks:**
- The waiting line and the notice against the mockups, in French and English.
