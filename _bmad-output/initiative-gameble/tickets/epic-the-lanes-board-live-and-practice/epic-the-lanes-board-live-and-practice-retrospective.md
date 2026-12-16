---
epic: epic-the-lanes-board-live-and-practice
date: 2026-12-16
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: The lanes board, live and against the bot

## Epic summary

- Epic file: [epic-the-lanes-board-live-and-practice.md](epic-the-lanes-board-live-and-practice.md), with Requirements R1 to R11 and five `Done when` criteria (criteria declared, not profiled).
- Tickets: 14 of 14 finished (`state: done`, plan `status: done`): 58.1 lanes view, 58.2 board at rest, 58.3 PlaceCards, 58.4 placing, 58.5 resolve, 58.6 hands and journal, 58.7 result, 58.8 server clock, 58.9 clock on the board, 58.10 bot, 58.11 phone fit, 58.12 Duels screen and rules page, 58.13 keyboard and screen reader, 58.14 refactor sweep. `pending_tickets` is empty; no ticket is left at `built`.
- Ranges (inferred, plans ordered by baseline, all baselines on HEAD's history, all dated 2026-12-10 or 2026-12-11): 58.1 `53e3d700e`, 58.2 `fcac7a54e`, 58.3 `9925ea29a`, 58.4 `c1ca641e5`, 58.5 `6c80f4369`, 58.6 and 58.8 share `63c7e6582`, 58.7 `adfc1c470`, 58.9 `d1a7b6cb9`, 58.10 `1681364b2`, 58.11 and 58.12 share `ab1d6e19c`, 58.13 `30e27884b`, 58.14 `5f9645d70`. Later commits on the same range belong to epics 59 and 60 (deferred duels, record, release), so the last range was not run to HEAD.
- Trace (`tickets.py trace`): all of R1 to R11 covered, no uncovered ids, no dangling covers, no OKR or invariant declarations (legacy shape, noted cleanly). `plan_coverage` lists every plan as "missing" its R ids: the plans never cite them, which the project policy on planning ids in code asks for; not a defect.
- Evidence read: epic file, `tickets.py status` and `trace`, all 14 plans (Intent, Implementation Notes, Review Triage Log, Verification, Auto Run Result), the commit subjects from `53e3d700e` on. Not read: story files (none, tickets are entries), session logs (absent: process lessons skipped), run folders and companions (none), full diff content (see Assumptions).

## Findings

Each finding cites its plan under [tickets/](tickets/).

1. Accessibility floor completed late and with regressions of earlier behaviour (defer). The floor was meant to be built by every board entry and completed by 58.13. The 58.13 plan's Auto Run Result lists "two changes to earlier behaviour": focus no longer moves to the next hand card after placing nor to the hand on RÉVÉLER. The 58.14 plan then says "focus goes to the first hand card when a turn opens, as the UX says". Source: story-the-board-is-playable-with-the-keyboard-and-a-screen-reader-plan.md, Auto Run Result; story-refactor-sweep-plan.md, Implementation Notes. Disposition: accept, since the final behaviour matches the UX; no evidence of a screen reader pass by a person.
2. Review coverage is thin where the risk was declared high (defer, process). Reviews ran only for 58.1, 58.3, 58.4 and 58.8 (Review Triage Log 2026-12-10). 58.11 (risk high, the phone fit) ran "no lenses launched"; 58.5, 58.6, 58.7, 58.9, 58.10, 58.12 and 58.13 show empty triage logs or "Review: none". The epic's Notes assign the final read to "the end review" and the 58.14 plan defers "the full lane's focus ring, the reticle and the score row" to it. Source: plans cited, story-refactor-sweep-plan.md. Disposition: defer to the cross-epic review.
3. Phone fit is met only by a margin of one pixel and never seen on a device (defer). 58.11 states the board fits 360 x 640 "with about a pixel to spare", is not tried on a real phone, and an announcement banner above the board makes 640 px scroll; 58.14 leaves the banner to the author. Done-when 4 and the epic's high-risk check (author on a real 360 x 640 phone) are therefore only covered by the system tests. Source: story-the-board-fits-a-phone-without-scrolling-plan.md, Implementation Notes and Auto Run Result; story-refactor-sweep-plan.md.
4. Bot meets its floor with margin (accept). 58.10 measures 92.0 to 93.1 % wins over 2,000 seeded duels in four slices each held to 85 %, 9 ms for a first turn, and 69.3 % against the whole-budget strategy the mockup lost to. Done-when 2 is met. The seeded test costs about 70 s of one worker, a standing cost for the suite. Source: story-the-practice-bot-plays-the-lanes-duel-plan.md, Implementation Notes.
5. Secrecy, the epic's critical point, has a recorded review (accept). 58.3 holds a "Review record: every broadcast, page and JSON of a lanes duel, as read" before 58.4 started, as the epic required; 58.1's review found one real leak (a challenged view carrying a catalog card database id), patched and asserted. One medium finding, a late push overwriting a newer board, was deferred to placing and is reported closed in 58.14 ("stale pushes are dropped"). Source: 58.3 and 58.1 plans; story-refactor-sweep-plan.md.
6. Residual copy and design items left open (defer). From 58.12: the "Règles du duel" link under the record is absent (removed by the 2026-12-03 hub redesign), left to the author in 58.14. From 58.14: dash afterimages, impact sparks and landing dust are not drawn; the narrow phone keeps two one-line ellipses. Source: story-the-duels-screen-and-comment-ca-marche-tell-the-lanes-duel-plan.md, Auto Run Result; story-refactor-sweep-plan.md.
7. Open decisions the epic named remain the author's (accept as tracked). The draw pile listed by title versus the spec and AD-54 ("neither pile is shown") is a source conflict entry 58.6 resolved by following the UX; the spec has not been reconciled (action 2). The end-of-duel high point without KO (decision 16) is open. Source: epic Notes (Source conflict, Open question).
8. Test-suite hygiene note (accept). 58.13 updated one secrecy-test expectation and reran it alone after the full run, rather than a clean full rerun. Source: the 58.13 plan, Auto Run Result. Several plans also record `check_package_todo` failing at baseline because the branch trailed `origin/develop`; no package todo was changed.

Lenses: the `bmad-review` pass over the epic diff was not run in this headless run (see Assumptions); findings above come from plan records and commit subjects, not from re-reading code.

## Behavior verification

Runtime behaviour was not exercised in this retrospective. The plans record the verification their builds ran: full `bin/rails test` green (7529 to 7532 runs), `npm run test:js` 1821 passed, 32 lanes system test runs green, rubocop, packwerk, zeitwerk and `script/check_*` clean. The two-device play on staging and the real-phone check named in the epic's High-risk checks are not evidenced here; they belong to epic 60 and the author.

## Previous-retro follow-through

No previous retrospective exists: the preceding epic, `epic-the-lanes-rules-and-decks-at-the-new-price`, has no retrospective file. Nothing to follow through on; this is a missing file, not a record of no outstanding items.

## Action items

All are proposed, none applied.

1. Author: check the phone board on a real 360 x 640 device and decide the announcement banner above the board (finding 3). Owner: author.
2. Spec reconciliation: settle the draw-pile conflict by amending the spec, duel-rules.md and AD-54 to the UX's list-by-title, or reverting entry 58.6 (finding 7). Owner: author, through `bmad-agent-po`.
3. Run one thorough review over the epic's diff weighting the seams between tickets and the full-lane focus ring, reticle and score row (findings 1, 2). Owner: the cross-epic review owner.
4. Decide whether to restore the "Règles du duel" link under the record and which of the undrawn effects ship (finding 6). Owner: author.
5. Process lesson: a high-risk ticket (58.11) should not close with no review lens when its stated unknown ("fits 640 px") is only proven by tests; require either a lens or a named human check in its `verify`. Owner: Sofia, for the next epics.

## Decision records

None proposed. No design decision in the plans passes the test of hard to reverse, surprising and a real trade-off without an existing record: the 45 s and 60 s clock and the phone no-scroll rule are already author decisions in the epic Notes and the architecture (AD-55, AD-56).

## Acceptance verdict

Accepted-with-open-items, criteria declared. Every ticket is finished and R1 to R11 trace to a done ticket. Done-when 1 (secrecy and replay), 2 (bot at 92 percent against the floor of 85), 3 (clock and absence, covered by 58.8's job tests and its reviewed fix) and 5 (keyboard and screen reader, 58.13) are supported by plan evidence; Done-when 4 (360 x 640 without scrolling) is met in tests with a one-pixel margin and no device check. No blocking finding stands. The open items are findings 3, 6 and 7 and the review gap in finding 2, all tracked by the actions above.

## Open questions

- Does the author want the 45 s live turn kept after play on staging (a first setting, per the epic Notes)?
- Which end-of-duel high point replaces the KO (decision 16)?
- Does the banner above the board stay, given it breaks the no-scroll rule at 640 px?

## Assumptions

- The epic resolved from the explicit folder path given on the invocation; `status <folder>` returned 14 of 14 done, `pending_tickets` empty, so the machine verdict was not forced to rejected.
- Verdict accepted-with-open-items is the machine verdict from the evidence, with no human decision recorded.
- `bmad-review` and the end-to-end behaviour check were not run (headless, no subagent review, no running system); findings rest on plan records and commit subjects, and "checked and clean" must not be read for code the retrospective did not open.
- Ranges were inferred from plan baselines; `git_evidence.py` was not run, so per-file churn and god-class or duplication views were not produced.
- Later commits sharing the range (epics 59 and 60) were not attributed to this epic.
- Action items and the absence of decision records are proposals only; nothing was committed, marked or edited outside this file.
