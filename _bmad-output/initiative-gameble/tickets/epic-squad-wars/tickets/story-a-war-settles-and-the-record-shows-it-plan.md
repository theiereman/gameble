---
title: 'A war settles, and the record shows it'
type: feature
ticket: '5'
created: '2026-12-16'
status: in-review
baseline_revision: '81b4dcdfd71a6ce42a990ab85ac983b7093ad35b'
route: full
route_source: auto
risk: high
review: quick
review_source: pinned
context:
  - _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md
  - _bmad-output/initiative-gameble/spec-gameble/squad-wars.md
  - _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** R5

**Problem:** A war never ends: no winner is decided, the squad page's record stays empty and no member hears the result.

**Approach:** `SettleWar` stores each side's figures, the winner and what decided it; `WeeklyWarsJob` runs it first for every running war past its end plus the grace; the squad page's PALMARÈS lists settled wars; each roster member gets the `war_result` bell line.

## Boundaries & Constraints

**Always:** most fronts wins, ties go to capsules, then fees, then the older squad; only duels that ended before `ends_at` count; a settled war is never recomputed; the settlement writes no row of a player.

**Never:** granting the war capsule (the per-member grant is a later entry of the epic); the Direction's copy for the victory (R7, awaiting the author).

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R5 | A war settles | running war past end plus 5 minutes | status settled, winner, decided_by, figures stored, event published | none |
| R5 | A rerun | settled war | nothing changes, no event | none |
| R5 | Too early | before end plus grace | refused | Failure(:war_not_ended) |
| R5 | Absence after the end | war duel ended by absence after `ends_at` | counts for nobody | none |
| R5 | The record | settled wars | PALMARÈS rows, head counts wins, bell line per roster member | none |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/operations/game/squads/settle_war.rb`, `queries/game/squads/war_verdict.rb` -- the settlement and the pure tiebreak rule over `WarFigures`
- `app/domains/game/app/jobs/game/squads/weekly_wars_job.rb` -- settles first, under the week lock, whatever the pairing window
- `app/domains/game/app/handlers/game/handlers/squad_war_notices.rb`, `queries/game/squad_notices.rb`, `bell_items.rb`, `app/helpers/bell_helper.rb` -- the `war_result` notice and line
- `queries/game/squads/war_wins.rb`, `war_record.rb`, `directory.rb`, `squads/record.html.erb`, `squad.css` -- the record

## Implementation Notes

- The capsule sentence of the bell line shows for a winner still on the roster; the grant itself is the later entry's.
- `[ASSUMPTION]` strings: the age tiebreak words ("départagée à l'ancienneté", "Départagé à l'ancienneté", "decided by the older squad") and the record row's accessible sentence order.

## Plan Change Log

## Review Triage Log

- quick review: none beyond the checks below.

## Verification

**Commands:**
- `bin/rails test app/domains/game/test/squads/settle_war_test.rb test/controllers/squads_controller_test.rb test/helpers/bell_helper_test.rb` -- expected: pass
