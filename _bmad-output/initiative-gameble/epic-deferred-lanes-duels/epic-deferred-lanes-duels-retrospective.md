---
epic: epic-deferred-lanes-duels
date: 2026-12-16
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: Deferred lanes duels

## Epic summary

- Epic file: [epic-deferred-lanes-duels.md](epic-deferred-lanes-duels.md), with Requirements R1 to R6 and five `Done when` criteria (criteria declared).
- Tickets, all `done`, none at `built`, `pending_tickets` empty:
  - 59.1 A deferred lanes duel awaits both players each turn (high risk)
  - 59.2 A trade played as a lanes duel settles, lapses and shows on its trade (high risk)
  - 59.3 Opening a deferred duel plays out the last revealed turn
  - 59.4 The Duels screen and the tab count say whose turn it is
  - 59.5 The bell, the pushes and the reminder follow each player's turn
  - 59.6 Refactor sweep
- Ranges (baselines recorded in each plan, all on the history of HEAD): 59.1 `30e27884b`, 59.2 and 59.4 `faf0d7e26`, 59.3 `f23c8c8d9`, 59.5 `ae694fe56`, 59.6 `18693c968`. Feature commits found by subject: `faf0d7e26` (lapse, late acceptor), `0d373f22e` (trade duel), `e0bec68c2` (deferred strip and play-out). I did not run `git_evidence.py` or compute per-range file churn; see Open questions.
- `tickets.py trace`: R1 to R6 all covered, no uncovered ids, no dangling covers, no OKRs or invariants declared. It lists each plan's `missing_ids` (plans do not restate R ids, which the repo policy forbids in code), so I read that as a convention, not a defect.
- Evidence read: epic file, `tickets.toml` status, the five plans and the sweep plan. No story files, no run folders, no companions, no session logs (process-lesson analysis skipped). Previous retro for this epic's predecessor was not consulted (see Previous-retro follow-through).

## Findings

Each finding cites its source. Nothing in the diff itself was read in this run.

1. **The high-risk stranded-trade defect is closed.** Plan 59.1 deferred it (trade duel lapsed after acceptance keeps stake reserved and the trade closed); 59.2 settles it as a draw does, in one transaction, with a test that every holding's `reserved` equals its live reservations after each ending ([59.2 plan](tickets/story-a-trade-played-as-a-lanes-duel-settles-lapses-and-shows-on-i-plan.md), Auto Run Result; commit `0d373f22e`). Disposition: accept. Satisfies Done when 2 and 3 as claimed by the plan; not re-run here.
2. **Review was thin on four of six tickets.** Tickets 59.3, 59.4 and 59.5 ran `review: none`; 59.1 and 59.2 ran one `quick` pass. The 59.1 plan states a high-severity patch (trade screen stop-gap) "was not reviewed again" and `followup_review_recommended: true` ([59.1 plan](tickets/story-a-deferred-lanes-duel-awaits-both-players-each-turn-plan.md), Auto Run Result). The epic Notes asked for "a thorough review" of 59.2. Disposition: defer to one thorough epic-level review (consistent with the fast-builds-then-deep-pass practice).
3. **Duplicated rule.** The tab count SQL restates `Game::DeferredDuels.awaited_roles`; held together only by query tests ([59.4 plan](tickets/story-the-duels-screen-and-the-tab-count-say-whose-turn-it-is-plan.md) Residual risk; [59.6 plan](tickets/story-refactor-sweep-plan.md) "Left as built"). Disposition: accept as-is, with the tests as the guard.
4. **Author decisions left open, built on assumptions.** (a) A reveal pushes both players (AD-69) although the UX document spares the player on the duel; (b) the phone hides the hand once cards are placed; (c) late-acceptance rule (acceptance plus days per turn) is an `[ASSUMPTION]`; (d) the new notice and push copy and the trade-duel strings are not reviewed by the author ([59.5 plan](tickets/story-the-bell-the-pushes-and-the-reminder-follow-each-player-s-tu-plan.md), [59.3 plan](tickets/story-opening-a-deferred-duel-plays-out-the-last-revealed-turn-plan.md), [59.6 plan](tickets/story-refactor-sweep-plan.md), epic Notes). Disposition: defer to the author.
5. **Shooting trade duels stranded in production remain until the switch task.** Closed by the epic 60 `CloseStrandedTrade` task, as the epic Notes state; 59.6 added no guard ([59.6 plan](tickets/story-refactor-sweep-plan.md)). Disposition: defer, tracked in epic 60.
6. **Two plans carry sparse Auto Run Results.** 59.3's result is one line with no file list or run counts; its Verification lists commands without outcomes ([59.3 plan](tickets/story-opening-a-deferred-duel-plays-out-the-last-revealed-turn-plan.md)). Disposition: accept; process lesson below.
7. **Reminder timing.** Deferred in 59.1 (the reminder fires 2 hours before 48 hours even after a first placement moved the deadline); 59.6 records it closed by 59.5, where `Game::RemindDuelTurn` checks the time left ([59.6 plan](tickets/story-refactor-sweep-plan.md)). Disposition: accept; the claim comes from the sweep plan, not a re-reading of the code.

## Behavior verification

Not exercised in this run. The plans report full `bin/rails test` runs (7539, 7547, 7550, 7552, 7583; 0 failures at the end), new system tests for 59.1 and 59.2, and green rubocop, packwerk, zeitwerk and `script/check_*`. Those are the plans' claims, not observed here. The epic's own high-risk check, a deferred duel between two accounts on staging, is assigned to epic 60 entry 11 and was not done.

## Previous-retro follow-through

Not checked. The epic order was not queried and no previous retrospective was matched; this records "not checked", not "nothing outstanding".

## Action items

1. Run one thorough review over the epic's diff (range `30e27884b` to the last feature commit), weighting the boundaries between 59.1, 59.2 and 59.4, and the lapse and settlement path. Owner: author or orchestrator. Proposed remediation.
2. Author to settle the open decisions in Finding 4 (push on own reveal, hidden hand on a phone, late-acceptance rule) and review the en/fr copy. Owner: author. Any change is a spec reconciliation through `bmad-agent-po`.
3. Confirm the staging run of a deferred duel between two accounts and the stranded-trade closure happen under epic 60. Owner: author.
4. Process lesson: pin at least a `quick` review on `high` risk tickets that lack one at their last patch, and require the Auto Run Result to list files and run counts (59.1 and 59.3). Owner: orchestrator.

## Decision records

None written; headless runs only propose. Candidate not recorded: the late-acceptance rule (acceptance plus days per turn), which is an unconfirmed `[ASSUMPTION]` and so does not yet pass the test as a settled decision.

## Acceptance verdict

**accepted-with-open-items** (criteria declared). All six tickets are finished, `pending_tickets` is empty, and R1 to R6 are each covered by a done ticket whose plan reports matching behavior and green verification. Open items: the thorough review not yet done, the author's assumptions and unreviewed copy, and the staging check owned by epic 60. No blocking finding stands in the evidence read; the verdict rests mostly on the plans' own reports, which I did not re-verify.

## Open questions

- Did the thin-reviewed tickets (59.3, 59.4, 59.5) hide defects? Only the epic-level review can say.
- Is the reminder fix from 59.5 really in the code (Finding 7)? Not re-read.
- Per-range churn and merge data from `git_evidence.py` were not produced.

## Assumptions

- The epic reference resolved to the folder given in the invocation.
- `pending_tickets` was empty, so no forced rejection applies.
- The run narrowed scope: the diff-scope `bmad-review` pass, the aggregate views script work and the behavior check were not run, so findings come from plans, trace output and commit subjects only. Verdict leans accordingly toward open items rather than clean acceptance.
- Every action item and the absent decision records are proposals only.
