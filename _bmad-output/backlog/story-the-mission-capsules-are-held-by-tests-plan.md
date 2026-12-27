---
title: 'The mission capsules are held by tests'
type: chore
ticket: 'story-the-mission-capsules-are-held-by-tests'
created: '2026-12-27'
status: built
baseline_revision: '7278006555d68733f42402a1eab27fe376bf16b0'
route: 'oneshot'
route_source: 'auto'
risk: 'low'
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context: [AGENTS.md]
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** REQ-01, REQ-02, REQ-03, REQ-04

**Problem:** Four behaviours of the personal missions can break without any test failing: the odds a mission capsule is drawn at, the refresh of the player's other screens after a collection, the hub's wiring that moves the focus, and the name "Capsule de mission" after a redraw in the browser.

**Approach:** One test for each, in the layer that owns it: a domain test on the draw, a model test on the player's stream, and two vitest tests on the server's own fixtures. The game does not change, and no system test is added.

</frozen-after-approval>

## Implementation Notes

- Oneshot: under 100 lines, all of them tests.
- The focus tests now mount the panel inside the hub's own root element, read from its fixture, instead of a copy of its `data-action`.
- Checked by breaking each behaviour, then restoring it: the two odds swapped (2 failures), the event out of the stream's list or without its notice (1 each), the origin's entry removed (2), and each of the hub's four wirings removed with the fixture regenerated (4 to 12).

## Review Triage Log

**Pass 1, 2026-12-27, quick lens: 2 false.** No finding on the four tests themselves.

| Finding | Verdict | Evidence |
| --- | --- | --- |
| The hub's focus wiring is missing from `home.html.erb` | false | The review ran during the break-and-restore checks; the file is identical to `HEAD` since they ended. |
| The reviewed diff differs from the file on disk, so the recorded checks may be of the earlier version | false | The helper was changed to respect `script/check_markup_apis`, and every check was run again on the final version, with the same results. |

## Verification

**Commands:**
- `bin/rails test app/domains/game/test/luck_odds_test.rb test/models/player_stream_test.rb` -- expected: all pass
- `npx vitest run app/frontend/controllers/missions_focus_controller.test.ts app/frontend/controllers/booster_controller.test.ts` -- expected: all pass
- `npm run format:check && npm run lint:js && npx tsc --noEmit && bin/rubocop app/domains/game/test/luck_odds_test.rb test/models/player_stream_test.rb && script/check_test_placement && script/check_planning_references` -- expected: clean

**Manual checks:**
- Break each of the four behaviours in turn: its test fails. Restore it.
