---
title: 'The Top Trump play and the duel stats leave develop'
type: 'chore'
ticket: '49.2'
created: '2026-12-02'
status: 'in-progress'
baseline_revision: '8787f306ed02318d2faf600e943a83a01f058535'
route: 'oneshot'
route_source: 'auto'
review: ''
review_source: ''
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** develop still reads game_duel_stats (compute job, subscriber, recurring entries, boot task, feed entry, editor arrows, achievements) and plays the alpha Top Trump rounds, which epic 50 replaces.

**Approach:** Delete every reader of the stats table and the round play with its DEFIER and practice entry points; move the version-1 stat names into DuelRules so finished version-1 duels still render in history. Mechanical deletion across many files, implemented in the main session.

</intent-contract>

## Verification

- bin/rails test with PARALLEL_WORKERS=4, bundle exec packwerk check, npm run test:js, zeitwerk:check, format and lint checks.
- grep finds no DuelStat reader in app/.

## Implementation Notes

(append-only)
