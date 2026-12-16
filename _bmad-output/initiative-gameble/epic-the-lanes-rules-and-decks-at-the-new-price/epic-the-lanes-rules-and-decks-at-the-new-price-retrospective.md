---
epic: epic-the-lanes-rules-and-decks-at-the-new-price
date: 2026-12-16
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: the lanes rules, and decks at the new price

## Epic summary

- Eleven tickets (57.1 to 57.11), all `done`; `pending_tickets` is empty, none left at `built`.
- Plan baselines (all on `HEAD`'s history): 57.4 `a34384c25`, 57.5 `03551a594`, 57.6 `42cf51f49`, 57.7 `76d5ea930`, 57.8 and 57.9 `e5a6b4515`, 57.3 `b4f12a4a1`, 57.2 `23d0ba432`, 57.10 `bb9d01ed5`, 57.11 `cb42d0851`; 57.1 is a decision gate with no baseline. Ranges are read from plan frontmatter only; `git_evidence.py` was not run (narrowed scope, no per-file churn analysis).
- Trace (`tickets.py trace`): R1 to R9 declared and covered, no dangling or uncovered ids, no OKRs or invariants declared. Its `plan_coverage.missing_ids` lists every plan as missing its R-id: the plans do not restate the ids (a plan-link gap in the record, not a delivery gap).
- Evidence read: epic file, `tickets.toml` status, plan frontmatter, deferred findings, the sweep plan's Implementation Notes, `git log`, targeted greps. Not read: each plan's full review log, session logs (absent, process-lesson analysis skipped), no run folders or companions.

## Findings

1. **R1 gate held.** The author's lock is recorded in the epic Notes (2026-12-09) with both values (both seats absent is a draw with ending `absence`; a returning seat gets the later of the deadline and return plus 45 s). Source: epic file, Notes. Disposition: accept.
2. **Single entry to rules versions (R3, Done when 3).** `Game::DuelRules.for(version)` exists with `V2` and `V3` (`app/domains/game/app/models/game/duel_rules.rb`, `duel_rules/v2.rb`, `v3.rb`). Outside that folder, a grep of `app test config lib` finds `DuelRules::V*` only in domain tests of the rules themselves. The `attack + defence` sum remains only in `duel_rules/v2.rb:42` (the version-2 reader, excepted by the criterion) and in a SQL balance constant in `queries/game/duel_balance.rb:12`, which is a statistic, not a price. Disposition: accept.
3. **Deferred finding on unanswered lanes challenges** (plans 57.9 and 57.10: `DuelDeadlines.settle` skipped non-shooting duels so a challenge never lapsed). The sweep plan records it closed by a later story, and commit `4dc087741` ("an unanswered war challenge lapses...") plus `faf0d7e26` ("a deferred lanes duel lapses unplayed") are in history. Disposition: accept as closed.
4. **Deferred finding on the deck editor controller size** (plan 57.8: 403 lines against 400). The sweep plan states it is under the limit now; not re-measured here. Disposition: accept, one-line check in the action items.
5. **Spec gaps the sweep plan left open** (sweep plan, Implementation Notes): the editor shows a card's DEF as stored, not doubled as the epic's assumption says (commit `9fd45d2ff` "cards, decks and filters show the DEF a card plays with" likely addressed it, to confirm); the balance of the three game-deck recipes was never simulated; deeper review passes (editor touch drag, over-budget states, check expressions) were "left to the end review". Disposition: defer.
6. **Source conflicts and open questions of the epic Notes** (game deck rebuilt at each challenge vs stored rows; Save vs instant save; "new deck starts empty" vs recipe start) were resolved by following the architecture, and the open question about a new deck starting empty stays the author's call. Disposition: defer to the author.
7. **Process.** Plan 57.8 flagged that its sizing rule changed after review and no second reader saw it ("Follow-up review recommended"). No evidence in the plans that this second read happened. Disposition: defer, covered by the end-of-branch deep pass.

## Behavior verification

Runtime behavior was not exercised in this run. The epic's flows (challenge, practice, deck editor, over-budget refusal) are covered by the verification lines recorded in the plans (for example 57.8: 2656 runs, 0 failures; deck editor and duel system tests, 14 runs, 0 failures) and by the lanes duel having shipped through epics 58 to 60. These are recorded claims, not re-run here.

## Previous-retro follow-through

Not determined: the previous epic of this initiative was not resolved in a headless run, so no prior action items were checked ("never checked", not "none outstanding").

## Action items

1. Run `script/check_file_sizes` and confirm `app/frontend/controllers/deck_editor_controller.ts` is at or under 400 lines (owner: dev; proposed remediation if not).
2. Confirm in the editor that a card shows its DEF doubled as the epic's assumption says, and settle the "stored vs doubled" note in the sweep plan (owner: author).
3. Simulate the three game-deck recipes against the production collection sample and record their budget fill (owner: dev, then author).
4. Run the deeper review of editor touch drag, over-budget states and check expressions over the branch (owner: dev, one pass for the branch).
5. Decide the open question on a new deck starting empty versus from a recipe (owner: author, through `bmad-agent-po` for the spec reconciliation).
6. Process lesson: have plans restate the R-ids they cover so `trace` shows plan links (owner: PO).

## Decision records

No decision proposed: the epic's hard-to-reverse choices (the lock values, AD-54, AD-56) are already recorded in the architecture and the epic Notes.

## Acceptance verdict

**Accepted-with-open-items** (criteria declared). All eleven tickets are finished; R1 to R9 are covered by the trace; spot checks of Done when 1 and 3 hold. Criteria 2 and 4 to 6 rest on the plans' recorded verification and the later shipping of the lanes duel, not on a re-run. The open items above are non-blocking and deferred.

## Open questions

- Was the second read of plan 57.8's changed sizing rule ever done?
- Which epic precedes this one for the previous-retro check?

## Assumptions

- The epic was taken from the folder named in the invocation; `pending_tickets` was empty.
- The verdict is the machine verdict; no human decision overrides it.
- Scope narrowed: no `git_evidence.py` run, no `bmad-review` pass, no diff-wide aggregate views; findings come from plans, the epic file, git history and greps.
- Each proposed action item above is a proposal, none is applied.
