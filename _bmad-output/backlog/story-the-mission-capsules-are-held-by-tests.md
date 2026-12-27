---
type: story
title: "The mission capsules are held by tests"
context: [AGENTS.md]
after: []
refined: false
hitl: false
risk: low
---

# The mission capsules are held by tests

## Description

Four behaviours of the personal missions can break without any test failing. The most serious: a mission capsule could be drawn at other odds than those published. Each one gets a test in the layer that owns it; the game does not change.

## Requirements

- **REQ-01 — Published odds:** IF the daily or the weekly mission capsule is drawn at other odds than its published ones, THEN a test shall fail.
- **REQ-02 — Other screens:** IF collecting a mission capsule no longer refreshes the player's other open screens, THEN a test shall fail.
- **REQ-03 — Focus on the hub:** IF the hub loses the wiring that moves the focus after "Récupérer", THEN a test shall fail.
- **REQ-04 — Capsule's name:** IF the capsule screen loses the name "Capsule de mission" after a redraw in the browser, THEN a test shall fail.

## Invariants & Boundaries

- Must not change: the game's behaviour; this story adds tests only.
- Must not add: a system test, since none of the four needs a real browser.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| REQ-01 | Many capsules of each kind drawn from a fixed seed; then the other kind's odds put in the draw | The mean matches the published odds; the test fails | Domain test, as for the war capsule |
| REQ-02 | The collection's event; then the event taken out of the player's stream | A refresh of the reserve is asked for; the test fails | Model test, as for the daily capsule |
| REQ-03 | The hub's own markup; then its wiring removed and the fixture regenerated | The focus moves as today; the test fails | Vitest on the server's fixture |
| REQ-04 | The special reserve shown with a daily, then a weekly mission capsule next | "Capsule de mission" is shown; without its entry the test fails | Vitest on the server's fixture |

Verify: break each of the four behaviours in turn and see its test fail, then restore it.

## References

- parent — none
- source — _bmad-output/initiative-gameble/tickets/epic-personal-missions/epic-personal-missions-retrospective.md, findings 9 to 12
