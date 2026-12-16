---
epic: epic-the-shooting-duel-live-and-practice
date: 2026-12-16
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: the shooting duel, live and against the bot

## Epic summary

All 9 tickets are done (`tickets.py status`: total 9, done 9, `pending_tickets` empty, none left at `built`): 50.1 rules engine, 50.2 duel tables and version-1 duels ended, 50.3 practice bot, 50.4 drag to aim and impact, 50.5 live challenges, 50.6 live clock and absence, 50.7 banned and deleted players, 50.8 Duels screen, 50.9 refactor sweep.

Key context: the epic was superseded on 2026-12-08 by the lanes duel (rules version 3). The epic's own Notes record it: entries 3 and 4 and the per-shot part of entry 6 are replaced by epic 58, and the shooting play left the code in commit `63d1e595d` (ticket 60.8). Entries 5, 7, 8 stand as capabilities carried by 57.9, 57.10 and 58.12. Entry 2's tables stay for history.

Ranges: 50.2 (`ec277559b`), 50.3 (`32618832b`), 50.4 (`a67dc5610`) and 50.5 (`65d5b9f49`) record a baseline; 50.1 has an empty baseline; 50.6 to 50.9 plans are stubs (frontmatter only: `story-the-live-clock-and-absence-plan.md`, `story-refactor-sweep-plan.md`, ...). Per-range `git_evidence.py` was not run: later lanes work rewrote or deleted most of these files, so a plan range no longer describes the code. Scope narrowed to plans, epic file and git log subjects.

Trace (`tickets.py trace`): R1 to R10 all covered by a ticket; no uncovered id, no dangling covers or invariants, no OKRs or invariants declared. `plan_coverage` lists R ids missing from plans 50.1 to 50.5, which is consistent with the repository policy of not writing planning ids outside the ticket files.

Evidence inventory. Available: epic file, tickets.toml, 9 plans (4 stubs), git log. Missing: session logs, run folders, companions, review output for tickets 6 to 9, per-range diffs.

## Findings

F1. The epic's Done when 1 to 3 describe a shooting duel that no longer exists. Source: epic Notes (2026-12-08 decision); commits `63d1e595d` (shooting play leaves the code), `58becb655` and `b346f802b` (open shooting duels end at the switch). Disposition: accept; the criteria are carried by epics 57 and 58.
F2. Done when 5 (version-1 duels cancelled at deploy, still readable) was delivered by 50.2 and its intent kept by the switch task. Source: plan `story-version-2-duel-tables-and-version-1-duels-ended-plan.md` (done); `58becb655`. Disposition: accept.
F3. Ticket 50.3 shipped with accepted residual risks: the practice finish still counts in the metrics counter and sends a player-stream notice, a double-tapped pass shows a not-your-move notice, and the bot queue order is slot order and leaks positions if the engine ever shuffles. Source: plan `story-practice-against-the-thinking-bot-plan.md`, Auto Run Result. Disposition: accept for the first two; the third is moot once the shooting bot is gone, but check that the lanes bot (`DuelBotJob`, `place_bot_cards_test.rb`) has no equivalent leak. Defer.
F4. The same quick review caught a real defect before merge: the planner ran inside the duel lock, and a failing bot job retried forever. Both were patched. Source: same plan. Disposition: accept; a good outcome of per-ticket review.
F5. Tickets 50.6 to 50.9 carry no plan content: the clock, absence, ban and deletion, Duels screen and sweep have no recorded design notes, review log or verification. Source: the four stub plans. Disposition: defer; R7 (60 s absence) and R8 are said to stand (`ForfeitByAbsence`, 57.10), and their current evidence lives in the lanes epics.
F6. Rule engine left behind. `Game::DuelRules::V2` and its tests (`app/domains/game/test/duel_rules_v2_test.rb`) remain, kept as the reader of finished version-2 duels, as the Notes say. Table removal is planned in 60.12, which the project memory lists as the last release item. Disposition: defer to 60.12.
F7. Unpinned dependency: `tickets.py` reports `unpinned_after` on epic-duel-values-and-decks-of-8 (EffectiveDeck, DeckBuilder). Disposition: accept; the work shipped and the dependency is moot.

## Behavior verification

Not exercised. The shooting duel was removed from the code (`63d1e595d`), so its flows cannot be run, and the lanes duel belongs to other epics. Test files for the retained rules reader exist; they were not run in this headless pass.

## Previous-retro follow-through

No previous retrospective was matched: the epic order names no earlier sibling retro for this epic. The older `epic-live-friend-duels-retrospective.md` covers the alpha duel, a different lineage, and was not followed through.

## Action items

| # | Item | Owner | Kind |
|---|---|---|---|
| A1 | Confirm the lanes bot's queue and view do not leak the player's order (the F3 residual risk), with a test if none exists. | dev loop | remediation |
| A2 | When 60.12 removes the shooting tables, also remove `DuelRules::V2` only if no finished version-2 duel needs reading, and reconcile this epic's Done when. | author | spec reconciliation |
| A3 | Process: a ticket that is superseded before its release should record in its plan what was kept, so its stub plans (50.6 to 50.9) are not read as missing work. | PO | process |

All are proposed; none is applied.

## Decision records

None written. The one candidate (a version-keyed `DuelRules.for(version)` contract that keeps old duels readable) is already recorded in the architecture and was not proposed again.

## Acceptance verdict

**Accepted-with-open-items**, criteria declared. Every ticket is finished, so the rejected rule does not apply. Requirements R1 to R10 are all covered by done tickets. Done when 4 and 5 are met by the work (frozen decks at send or accept, version-1 duels ended), and Done when 1 to 3 were met in 2026-12 and then deliberately replaced by the lanes duel (epic Notes, 2026-12-08), so they cannot be re-verified. Open items: A1 to A3 and F5.

## Open questions

- Was the shooting duel's live play ever staged before the 2026-12-08 switch? No staging evidence was found.

## Assumptions

- The epic came from the invocation's folder path.
- `pending_tickets` was empty; no confirmation was needed.
- The machine verdict was formed on plans and git subjects only, with no per-range diff; the narrowing is recorded under Epic summary.
- No decision record was proposed, so none was written.
