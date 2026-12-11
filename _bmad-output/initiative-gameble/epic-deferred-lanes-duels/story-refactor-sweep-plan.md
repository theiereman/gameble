---
title: 'Refactor sweep'
type: 'refactor'
ticket: 6
created: '2026-12-11'
status: built
baseline_revision: '18693c968'
route: 'oneshot'
route_source: 'pinned'
review: 'none'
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

**Problem:** Cleanup of what the epic's build records and deferred findings name.

**Approach:** Check each deferred finding against the code; fix what is still open.

</intent-contract>

## Implementation Notes

- Closed by later stories: a lapsed trade duel settles its stake and trade; a first placement that moves the deadline queues the reminder again, and the reminder checks the time left.
- Closed by the switch task: a shooting trade duel lapsed after its acceptance leaves a trade whose screen has no duel to read; the task closes those stranded trades, so no guard is added to a screen of the leaving duel.
- Left as built: the tab count's SQL states the rule of `DeferredDuels.awaited_roles` a second time, and the query tests hold the two together.
- Left to the author: the notice and push copy is not reviewed; a reveal pushes both players, where the UX assumption spares the one on the duel; a phone hides the hand once the cards are placed in a deferred duel.
- One test outside the epic named a private model and failed `packwerk check`, which every sweep must pass: it uses the fixture instead.

## Auto Run Result

- Verification: full `bin/rails test` 7583 runs, 0 failures; the cards controller test rerun after its change; rubocop, packwerk, `zeitwerk:check` and every `script/check_*` clean. No system test file touched, no frontend script or style changed.
