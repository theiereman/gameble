---
type: story
title: "A finished mission never loses its waiting capsule"
context: [_bmad-output/initiative-gameble/spec-gameble/personal-missions.md, _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md]
after: []
refined: true
hitl: false
risk: medium
---

# A finished mission never loses its waiting capsule

## Description

A mission is recorded by a background job when it is finished. If that job fails and the player does not collect the capsule before the change, the capsule is lost instead of waiting 14 days. After each change, the game shall record by itself the finished missions that have no record.

## Requirements

- **REQ-01 — Day's catch-up:** WHEN a UTC day ends, the game shall record every mission of that day a player finished and that has no record.
- **REQ-02 — Week's catch-up:** WHEN a week ends on Monday 00:00 UTC, the game shall do the same for that week's missions.
- **REQ-03 — Waiting capsule:** WHEN the catch-up records a mission, its capsule shall wait on the Missions panel for the rest of its 14 days.
- **REQ-04 — Silent:** The catch-up shall show no "Mission accomplie" notice.
- **REQ-05 — Repeated run:** IF the catch-up runs twice for the same period, THEN the second run shall change nothing.
- **REQ-06 — Players left out:** The catch-up shall record nothing for a banned or deleted player.
- **REQ-07 — One player fails:** IF recording fails for one player, THEN the game shall report the error and go on with the others.
- **REQ-08 — Retries:** IF the recording job meets a passing database error, THEN the game shall try it again.
- **REQ-09 — Mission already recorded:** IF a counted action follows a mission already recorded, THEN the recording job shall end without locking the player's reserve.

## Invariants & Boundaries

- Must not change: one capsule per mission at most (INV-1 of the missions epic).
- Must not change: what each mission counts, tied accounts and duels ended by absence included.
- Must not change: the rule that a mission of a past day is refused from its own line; it is collected from the waiting line.
- Must not change: `Calendar::FIRST_FRIENDS_WEEK`, which no release may move.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| REQ-01, REQ-03 | Mission finished, recording job never run, day over, catch-up run | "1 capsule en attente", one capsule once collected | Domain test |
| REQ-02 | The same for a weekly mission, across a Monday | The weekly capsule waits | Domain test |
| REQ-04 | The first case, player connected | No notice | Domain test on the events published |
| REQ-05 | Catch-up run twice; mission already collected | One record, no second capsule | Domain test |
| REQ-06 | Banned player; deleted player | No record | Domain test |
| REQ-07 | One player's recording raises | Error reported, the other player recorded | Job test |
| REQ-08 | A connection error on the first try | The job is run again and records the mission | Job test |
| REQ-09 | The 21st capsule of a day at 20 / 20 | No lock taken, no second record | Domain test |

Verify: finish a mission with the recording job stopped, pass midnight UTC, run the catch-up: the capsule waits on the hub and is collected once.

## References

- parent — none
- source — _bmad-output/initiative-gameble/tickets/epic-personal-missions/epic-personal-missions-retrospective.md, findings 4 to 7
- spec — _bmad-output/initiative-gameble/spec-gameble/personal-missions.md, section Rewards
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-87 (progress, completion, waiting)

## Notes

- Decision (author, 2026-12-27): a tie between two accounts is read when the catch-up runs, so a mission finished only because staff set a tie aside before the change is recorded too.
- Decision (author, 2026-12-27): the catch-up covers the periods that have just ended, not older ones.
- Note: read in the code on 2026-12-27; no lost capsule was observed.
