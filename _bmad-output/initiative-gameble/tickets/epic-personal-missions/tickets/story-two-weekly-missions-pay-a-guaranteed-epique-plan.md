---
title: 'Two weekly missions pay a guaranteed Épique'
type: feature
ticket: '4'
created: '2026-12-25'
status: built
baseline_revision: '9fc10c353073a4c3748479955defdcf55324ed4a'
route: full
route_source: auto
risk: medium
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context: [_bmad-output/initiative-gameble/tickets/epic-personal-missions/tickets/story-two-weekly-missions-pay-a-guaranteed-epique.md, _bmad-output/initiative-gameble/spec-gameble/personal-missions.md, docs/design-system.md]
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E65-REQ-04, E65-REQ-05, E65-REQ-07, E65-REQ-14, E65-REQ-15, E65-REQ-16, E65-REQ-20, INV-1, INV-2, INV-3, INV-4

**Problem:** The most active players have no longer aim of their own, and the author cannot see whether the targets are right.

**Approach:** The panel gains a week's section with the 350 capsules and, week by week in turn, 3 friends traded with or 5 duels. Each pays a second mission kind drawn like the war capsule, under the same name and look. A back-office page gives each mission's completion rate.

## Boundaries & Constraints

**Always:**
- INV-1 to INV-4 as for the daily missions. One action moves the daily and the weekly mission that both count it.
- Architecture rules AD-87, AD-88 and AD-90 as written: week from Monday 00:00 UTC, distinct mission keys, `weekly_mission` in every list of kinds with its own `game_fortunes` column, `DrawOdds::WEEKLY_MISSION = WAR`.
- The author's decisions in the story's Notes, texts included.

**Never:** Any change to the daily missions and their capsule, the war capsule, or the weekly quota. The notice, the waiting line and the release recording (65.5).

## I/O & Edge-Case Matrix

The story's Verification table is the matrix, row for row; each row needs a test in the layer it names.

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E65-REQ-04 | Week change | Sunday 23:59:59, then Monday 00:00 UTC | Counted in the old week; new counters at 0 | none |
| E65-REQ-05 | Alternation | Four Mondays, one across the new year | Trades, duels, trades, duels | none |
| E65-REQ-05 | Same friend twice | Two trades with one friend | "1 / 3" | none |
| E65-REQ-07 | Guarantee | 1 000 capsules, fixed seed | An Épique or better in each, no Commune | none |
| INV-1 | Double or late collection | Same instant; last week's mission | One capsule at most | Refused |
| E65-REQ-20 | No active player | Empty period | "0" with no share | none |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/**/missions/*` -- calendar, catalogue, `Mission`, `Day` (a week needs the same questions), progress, `Complete`, `CollectCapsule`, `Panel`, `Rules`, the job and the handler; `game_mission_completions` already fits
- `mission_capsules#create` takes `:day` and the mission key: the same route serves a week by its Monday
- `app/views/missions/*`, `styles/missions.css`, `missions_focus_controller.ts`, `hub_fold_controller.ts` (`data-hub-fold-region`), `bonus_arc_controller.ts` -- one section today; two folds, two "i", focus going through both
- Every place `daily_mission` was added by story 65.2 (`grep -rn daily_mission app config script db`) -- `weekly_mission` joins each, on the same `data-origin="mission"`
- `app/domains/game/app/operations/game/squads/grant_war_capsule.rb`, `models/game/reward_draw.rb` -- the draw with its guarantee
- `app/domains/game/app/queries/game/active_members.rb` -- `as_of(time)`
- Back office: `app/controllers/back_office/daily_pixels_controller.rb`, its view, `app/policies/back_office/daily_pixel_policy.rb`, `config/routes/back_office.rb`, `app/helpers/back_office_dashboard_helper.rb:31`, `test/controllers/back_office/daily_pixels_controller_test.rb` -- the page to copy
- `app/views/pages/how_it_works.html.erb` -- section "missions"

## Tasks & Acceptance

**Execution:**
- [x] migration pair and every kind list -- `weekly_mission`
- [x] calendar, catalogue, progress, completion, collection -- weeks, distinct friends, duels
- [x] panel's second section, folds, "i", styles, How it works, luck detail, both locales
- [x] completion figures: query, back-office page, policy, dashboard tile
- [x] tests -- every row of the story's Verification table

**Acceptance Criteria:**
- E65-REQ-14: WHEN the hub is compared with the mockups at 1440px and 390px, the week's section shall match them.
- E65-REQ-20: WHEN the figures are read, the first day and the first week shall be two constants held apart from the lists.

## Implementation Notes

- Author's instruction (2026-12-25): the five stories are built in a chain, so this plan went on without a stop for approval; it has no open question.
- Release week assumed: Monday 2026-12-21, a trades week, and 2026-12-25 for the first day of the figures. Both move with the release.

## Plan Change Log

## Review Triage Log

| Finding | Verdict | Route | Evidence |
|---------|---------|-------|----------|
| The week's section folds to two lines on a French phone | medium | patch | Seen at 390px. Title kept on one line, tighter head when folded, no letter spacing under 290px of content; one line measured at 1440, 800, 390 and 360px. |
| The player's export gives a weekly mission as done on one day | medium | patch | `period_start` came out as `day`. A weekly mission now carries `week`, like the export's other weekly rows. |
| `Panel::Sections#lines` serves only the tests | low | patch | Moved to the test support. |

## Design Notes

- `Week` and `Day` answer the same questions (start, end, window, missions), so progress, completion and collection stay one path.
- The figures read `game_mission_completions` and `ActiveMembers.as_of` the period's end, or now for the period in progress.

## Verification

**Commands:**
- `bin/rails test` -- expected: green
- `npx vitest run`, `npx tsc --noEmit`, `npm run lint:js`, `npm run lint:css`, `npm run format:check` -- expected: clean
- `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `bin/rubocop`, `bundle exec i18n-tasks missing` -- expected: clean
- `db/schema.rb` regenerated from the migrations -- expected: no drift

**Manual checks:**
- The hub against the mockups at 1440px and 390px, in French and English, each section folded alone.
