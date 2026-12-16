---
epic: epic-deferred-duels
date: 2026-12-16
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: Deferred duels

## Epic summary

- Tickets, all `done` (`pending_tickets` empty): 51.1 deferred challenges and deadlines, 51.2 Duels screen, 51.3 bell notices, 51.4 pushes and reminder, 51.5 refactor sweep.
- No ticket is left at `built`.
- Trace (`tickets.py trace`): clean. R1 to R6 are all covered, with no dangling `covers`. The epic declares no OKRs or invariants.
- Plan ranges: the five plans are stubs (title, ticket, status only). They have no `baseline_revision`, no Review Triage Log and no Implementation Notes. Ranges were therefore recovered from commit subjects on 2026-12-02 and 2026-12-03:
  - 51.1: `a8ec2cf49`.
  - 51.2: `d9b15eefa` and `98466788e`.
  - 51.3: `17259ceca`.
  - 51.4: `e65043351`.
  - 51.5: `b8a1a0d5a`.
  - Later work: `d13ce1654` (reminder and shots reach open pages) and `df6b02bf4` (challenge sheet, live or deferred).
  - `git_evidence.py` was not run, because there are no plan baselines to feed it.
- Evidence available: the epic file, `tickets.toml`, the stub plans and commit history. Missing: story files, session logs, run folders, a previous retrospective.

## Findings

1. **Epic partly superseded by the lanes duel** (accept). The epic's Notes (2026-12-08) say epic 59 replaces entry 1's days per shot, first-shot window and missed-shot forfeit, entry 2's unseen-shot playout and entry 4's `RemindDuelShot`. Source: `epic-deferred-duels.md`, Notes. In the code, `RemindDuelShot` is gone, `RemindDuelTurn` and `DuelReminderJob` stand in `app/domains/game/app/jobs/game/duel_reminder_job.rb`, and `game_duel_notices` stands in `app/domains/game/app/models/game/duel_notice.rb`. R2, R4 and R5 are therefore judged against the superseding epic's behaviour.
2. **Verification evidence is test-shaped** (accept). Deferred behaviour is covered by `app/domains/game/test/lanes_deferred_duel_test.rb`, `deferred_duel_notices_test.rb` and `lanes_duel_clock_test.rb`, with `DuelDeadlineJob` and `ForfeitByAbsence` exercised in tests. Source: grep of `app/domains/game/test`. The `verify` lines ask for system tests with time travel. Whether those exist as system tests was not checked, and nothing was run.
3. **Plans carry no build record** (defer). All five plans are bare stubs, so decisions, review triage and baselines cannot be audited. The stakes epic's sweep (`4310c252b`) shows that a sweep touches this epic's code. Source: the `*-plan.md` files.
4. **Small cleanup after the fact** (accept). Commit `b8a1a0d5a` removed unused deferred-duel helpers and shared the notice upsert. Commit `d13ce1654` fixed live updates, so the first build had a reload gap. Source: git log.
5. **Done-when 1 to 4** appear implemented in code and tests: the Duels tab badge in `98466788e`, one bell line per duel in `17259ceca`, pushes and reminder in `e65043351`, the 48-hour lapse and forfeit in `a8ec2cf49`. This rests on commit and test evidence, not on a run.

## Behavior verification

Runtime behavior was not exercised in this headless run. The verdict rests on commits, code presence and test files.

## Previous-retro follow-through

None. There is no previous retrospective file for the preceding epic in this slice.

## Action items

1. (Owner: PO, proposed) Reconcile entries 51.1, 51.2 and 51.4 in `tickets.toml` with the epic 59 supersession so a reader sees the as-built lanes behaviour.
2. (Owner: dev, proposed) Before release, confirm one time-travel system test covers the deferred challenge, a lapse at 48 hours and a missed-turn loss (`verify` of 51.1), and run the touched system test files only.
3. (Owner: process, proposed) Have `bmad-build` write a plan with `baseline_revision` and Implementation Notes, so the next retrospective can compute diff ranges.

## Decision records

None proposed. The plans hold no frozen-after-approval decisions or Design Notes.

## Acceptance verdict

Accepted-with-open-items (criteria declared). All five tickets are finished and trace is clean. Done-when items 1 to 4 are backed by commits and tests. Open: the superseded entries are not reconciled, system-test coverage is unconfirmed, and the plans are stubs.

## Open questions

- Do system tests with time travel exist for the deferred journey, or only domain tests?

## Assumptions

- The epic folder came straight from the invocation.
- `pending_tickets` was empty.
- The verdict was machine-rendered with no human decision, so it is not a human acceptance.
- Commit ranges were attributed from subjects, because the plans have no baselines.
- The `bmad-review` diff pass and the behavior check were skipped, which narrows the scope to the evidence above.
