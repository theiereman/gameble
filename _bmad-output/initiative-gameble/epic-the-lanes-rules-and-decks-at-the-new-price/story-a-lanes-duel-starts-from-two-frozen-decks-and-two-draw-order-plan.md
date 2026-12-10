---
title: 'A lanes duel starts from two frozen decks and two draw orders drawn by the server'
type: 'feature'
ticket: 9
created: '2026-12-10'
status: 'built'
baseline_revision: 'e5a6b4515'
route: 'oneshot'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred:
  - summary: >-
      An unanswered lanes challenge never lapses: its deadline job is queued but DuelDeadlines.settle returns for any non-shooting duel, so a live challenge keeps both seats and a trade challenge keeps the stake reserved until someone cancels.
    evidence: |-
      duel_deadlines.rb returns unless duel.shooting?. The ticket tree puts the lanes behaviour of DuelDeadlines.settle in the live-clock story of the next epic, and the branch is not released before it.
    location: >-
      app/domains/game/app/jobs/game/duel_deadlines.rb:5
    severity: medium
  - summary: >-
      script/check_file_sizes fails on a file this change does not touch (403 lines, limit 400).
    evidence: |-
      app/frontend/controllers/deck_editor_controller.ts is unchanged since the baseline.
    location: >-
      app/frontend/controllers/deck_editor_controller.ts
    severity: low
---

<intent-contract>

## Intent

**Problem:** Since decks are priced under the lanes rules, the four start operations refuse with `duel_start_unavailable`, so no lanes duel can exist.

**Approach:** `ChallengeFriend`, `ChallengeFromTrade`, `AcceptChallenge` and `StartPracticeDuel` freeze each seat through `FrozenDeck` (the seat keeps the deck token and an unedited game deck's recipe, `days:` is stored as `turn_days`); the operation that starts the duel draws both orders with `SecureRandom` over the snapshot indexes and sets the first deadline (60 s to accept, 45 s a live turn, 48 hours deferred, 1 s bot). The finishing step, the snapshot and the job enqueuing move from `DuelShooting` to `Game::DuelTurnSteps`, which the shooting operations call.

</intent-contract>

## Implementation Notes

- Oneshot: an interrupted earlier build left the implementation uncommitted in this worktree, so what remained was reading it, verifying it and reviewing it.
- `duel_rules_entry_test.rb` loses only the test asserting the four operations refuse while the lanes rules are current; the `:superseded` accept it also covered has its own test.
- No reveal step: it is built with `PlaceCards`.
- A started lanes duel's pages, streams, deadline handling and removal are not handled here: the next entry tells lanes apart at each `shooting?` call site. `DuelDeadlines.settle` already returns for a non-shooting duel, and the bot and reminder jobs fail without raising.

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: 2 findings — high 0, medium 1, low 1, false 0, maybe-false 0
- findings:
  - `[medium]` `[defer]` unanswered lanes challenges never lapse — real; the intent gives the lanes behaviour of `DuelDeadlines.settle` to the live-clock story, recorded in `deferred`.
  - `[low]` `[patch]` descriptive header comments in `duel_turn_steps.rb` and `lanes_duel_start_test.rb` break the no-comment rule — both removed.

## Verification

**Commands:**
- `bin/rails test` on the duel, challenge, practice, trade and removal test files -- expected: green
- `bundle exec rubocop`, `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `script/check_planning_references`, `script/check_file_sizes`, `script/check_operation_steps` -- expected: clean

## Auto Run Result

- **Summary:** the four start operations start a lanes duel from two frozen snapshots and two server-drawn draw orders, with the first deadline; the finishing step, the snapshot and the job enqueuing live in `Game::DuelTurnSteps`.
- **Files:** `duel_turn_steps.rb` (new, shared steps); `duel_shooting.rb` (shooting-only again); `duel_challenging.rb`, `accept_challenge.rb`, `challenge_friend.rb`, `challenge_from_trade.rb`, `start_practice_duel.rb` (lanes start); `duel_clock.rb` (turn and bot times); `frozen_deck.rb` (recipe); `duel.rb` (`lanes?`); both locales (refusal removed); `lanes_duel_start_test.rb` (new); `duel_rules_entry_test.rb` (obsolete refusal test removed).
- **Review:** 2 findings; 1 low patched, 1 medium deferred, none rejected.
- **Follow-up review recommended:** false.
- **Verification:** duel, challenge, trade, practice and deck domain tests with the duel controller, job and model tests, 777 runs, 0 failures; the new and shooting-entry tests rerun after the comment removal; rubocop, packwerk, zeitwerk and planning references clean; file sizes fail only on the untouched editor controller.
- **Residual risks:** until later stories, a started lanes duel's pages, streams, deadlines and removal are not handled (a ban would treat it as a version-1 duel).
