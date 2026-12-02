---
title: 'The duel capsule returns'
type: 'feature'
ticket: '1'
created: '2026-12-02'
status: 'built'
baseline_revision: '333694b0de9f577f0e654a896f3eb17e6fdabc3d'
route: 'oneshot'
route_source: 'pinned'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Duels grant nothing; the spec gives the winner's first win of the UTC day a duel capsule (3 cards, daily bonus odds), a win by absence included, never for practice or a removed opponent.

**Approach:** The single duel-ending seam (`DuelShooting#conclude`) grants it through `Game::DuelCapsule` and stores `capsule`; the finished board shows the granted or already-won-today line.

</intent-contract>

## Implementation Notes

Oneshot: small, rules fully in spec and architecture. The pack kind, duel_day index and capsule column stayed in the schema, so no migration. Restored DuelCapsule (without the alpha automatic-move case), the capsule partial and CSS, and the board result line. Fixed `duel_ending_line`, which compared the symbol ending to the string "absence" and crashed the finished board of a win by absence.

## Plan Change Log

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 4 findings — high 0, medium 0, low 3, false 1, maybe-false 0
- findings:
  - `[false]` `[reject]` missing BankLock in award — lock_duel takes both players' bank locks (TradeLocks.players) before conclude.
  - `[low]` `[reject]` no badge refresh for the winner's capsule counter — fix needs a new broadcast.
  - `[low]` `[reject]` test gaps (KO path, draw, banned winner) — award is covered directly for practice, removed and absence.
  - `[low]` `[reject]` how-it-works copy not restored — not in the ticket.

## Auto Run Result

Duel capsule granted by DuelShooting#conclude via Game::DuelCapsule, stored in duels.capsule; the board shows the line. Fixed a symbol/string bug in duel_ending_line. Tests green. No patches. Residual: the winner's tab badge is not live-refreshed.
