---
title: 'The winners receive a war capsule'
type: feature
ticket: '6'
created: '2026-12-16'
status: in-review
baseline_revision: 'e002ea8130479c253c37f864848344e770033e81'
route: full
route_source: auto
risk: high
review: quick
review_source: pinned
context:
  - _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md
  - _bmad-output/initiative-gameble/spec-gameble/squad-wars.md
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** R6, R8

**Problem:** A war settles and the bell promises a capsule, but no winner receives one and the export knows nothing of the war.

**Approach:** The handler of `SquadWarSettled` enqueues one `GrantWarCapsuleJob` per winning roster member still on it; `GrantWarCapsule` takes the bank lock then the roster row, grants once, and publishes `WarCapsuleGranted`; the export lists the player's roster rows and their capsules.

## Boundaries & Constraints

**Always:** once per member per war; a member with `left_at`, a banned or deleted player and a member of the losing side get none; the draw is the weekly reward odds with one Epic or better, from the season published at grant time; roster rows stay on account deletion.

**Never:** a grant inside `SettleWar`; a handler that publishes; the Direction's copy for the victory.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R6 | A winner on the roster | settled war, no `left_at` | one war pack of 3 cards, `capsule_pack_id` set, event published | none |
| R6 | A rerun | `capsule_pack_id` set | nothing granted | none |
| R6 | Left, banned, deleted, loser | any of these | nothing granted | none |
| R6 | No published season | no pool | nothing granted, roster row free | Failure(:no_season) |
| R6 | Unopened at a later publication | earlier-season war pack | redrawn by HealBanksJob | none |
| R8 | Export | roster member | war, outcome, `left_at`, capsule token listed | none |
| R8 | Account deletion | winner with capsule | pack dropped, roster row kept, `capsule_pack_id` cleared | none |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/operations/game/squads/grant_war_capsule.rb` -- the per-player grant; `jobs/game/squads/grant_war_capsule_job.rb` runs it
- `app/domains/game/app/handlers/game/handlers/war_capsules.rb`, `events/game/subscriptions.rb`, `war_capsule_granted.rb` -- the fan-out
- `app/domains/game/app/queries/game/export_of.rb`, `app/models/player_export.rb` -- `squad_wars` rows / `squadWars`
- `app/domains/game/app/operations/game/release_player.rb` -- clears `capsule_pack_id` before packs are deleted
- `app/models/player_stream.rb` -- the grant refreshes the bank live

## Implementation Notes

- `[ASSUMPTION]` strings: the deletion dialog's kept item "vos guerres d'escouade" / "your squad wars"; export keys `squadWars`, outcome values `won`, `lost`, `running`.
- A failed grant (no season) raises from the job, so it is reported and not retried by a later run; one failed member blocks no other.

## Plan Change Log

## Review Triage Log

- quick review: none beyond the checks below.

## Verification

**Commands:**
- `bin/rails test app/domains/game/test/squads/grant_war_capsule_test.rb test/models/player_export_test.rb test/controllers/accounts_controller_test.rb` -- expected: pass
