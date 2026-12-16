---
epic: epic-duel-values-and-decks-of-8
date: 2026-12-16
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: Duel values on every card and decks of 8

## Epic summary

All nine tickets are finished: `tickets.py status` reports 9 of 9 done and `pending_tickets` is empty. No ticket is left at `built`.

| Ref | Ticket | State |
|---|---|---|
| 49.1 | ATQ and DEF computed at publication, shown on every card face | done |
| 49.2 | The Top Trump play and the duel stats leave develop | done |
| 49.3 | Decks reserve nothing | done |
| 49.4 | Decks of 8 and the three game decks | done |
| 49.5 | The deck list | done |
| 49.6 | The deck editor | done |
| 49.7 | Cards leaving decks, and the Deck tag | done |
| 49.8 | The deck and value deploy step, rehearsed | done |
| 49.9 | Refactor sweep | done |

Plan baselines recorded for 49.1 (`bb48c6f2`), 49.2 (`8787f306`), 49.3 (`ec277559`), 49.4 (`673d402c`), 49.5 (`a67dc561`) and 49.6 (`6c4af469`). Ranges were not derived with `git_evidence.py`; the ranges are inferred from baselines and were not measured (narrowed scope, see Open questions).

`tickets.py trace`: R1 to R10 declared, none uncovered, no dangling ids. No OKRs or invariants declared (legacy shape, read cleanly). Plan coverage lists R-ids missing from plan text for 49.1 to 49.6; plans carry the ticket's description, not the R-ids, so this is a trace-format note and not an implementation gap.

Evidence inventory:

- Available: epic file, tickets.toml, six full plans (49.1 to 49.6), the previous retrospective, git log of develop.
- Missing: plans 49.7, 49.8 and 49.9 are three-line stubs (`story-cards-leaving-decks-and-the-deck-tag-plan.md`, `story-the-deck-and-value-deploy-step-rehearsed-plan.md`, `story-refactor-sweep-plan.md`), with no baseline, review log or verification. No session logs. No run folders.

## Findings

F1 (verification gap, defer). Plans 49.7, 49.8 and 49.9 carry no record of what was built, reviewed or verified. These cover R7 and R8 (the Deck tag, cards leaving decks), R10 (the deploy step, the only hitl ticket) and the sweep. Done when 4 and 5 rest on this missing evidence. Source: the three stub plans above, each 55 to 82 bytes.

F2 (spec drift, accept). The epic Notes decision of 2026-12-08 says the lanes duel (rules version 3) supersedes R3, R4 and R6 in part and that Done when 3 no longer holds as written. The verdict below judges those items as amended by epic 57. Source: epic file, Notes, last bullet; commits `d37a76c30` (game decks rebuilt under the new price), `63d1e595d` (shooting play leaves the code), `76d5ea930` (editor builds 8 to 12 cards).

F3 (deferred, tracked). 49.5 deferred a low-severity race: `RenameDeck` takes no lock on the player's other decks, so two concurrent renames to one name can save duplicates. Source: `story-the-deck-list-plan.md`, frontmatter `deferred`. Disposition: defer.

F4 (deferred, resolved by later work). 49.2 deferred ten review items to 49.8, 49.9, 50.2, 50.7 and the contract release: queued Solid Queue rows naming removed jobs (`DuelAbsenceJob`, `DuelStreamJob`, `PracticeBotJob`, `ComputeDuelStatsJob`), dead `DuelClock` constants, orphaned locale keys, persisted `duel_stats` feed rows. Whether 49.8 cleared the queued rows is not shown, because its plan is a stub. Source: `story-the-top-trump-play-and-the-duel-stats-leave-develop-plan.md`, Review Triage Log. Disposition: defer, check against the 49.8 deploy step before release.

F5 (performance, defer). 49.5 recorded that the duels page rebuilds game decks per view, about 1.2 s for 2,000 games. The ticket 49.4 unknown ("DeckBuilder's cost on the largest collection, measured here") has this as its only measurement. Source: `story-the-deck-list-plan.md`, Residual line; `tickets.toml` unknown on 49.4. Disposition: defer, measure on the largest production collection.

F6 (accepted). The deck editor plan was a oneshot with a quick review: 6 findings, 3 patched, 3 rejected with reasons. The 403 versus 404 token-existence leak was rejected as identical to existing behaviour with 24-character random tokens. Source: `story-the-deck-editor-plan.md`, Review Triage Log. Disposition: accept.

Aggregate views (architecture delta, duplication map, god-class growth) were not derived: no measured ranges. Behavior check below.

## Behavior verification

Runtime behavior was not exercised in this run. Evidence is the plans' recorded verification (49.5: `test/domains/game` and `test/controllers`, 4508 runs passing, system tests deck_editor, duels and capacity_slots passing one file at a time; 49.6: the listed test, packwerk, lint and size commands). Later commits on develop (`b2a691ce4`, `3327da5dc`) move the deck system tests into controller and happy-dom layers, and the app shipped the deck features in release v1.5.2 line, which is indirect production evidence for R1 to R6.

## Previous-retro follow-through

Previous retrospective: `epic-duel-stats-and-decks-retrospective.md` (accepted-with-open-items, 9 action items). Its items 1 to 9 concern the alpha duel stats and 12-card decks, which this epic replaced. Per item:

1. Fix for the stat percentile gap (author). Superseded: R1 here computes deciles at publication with review count, and `game_duel_stats` is no longer read (49.2). Evidence: 49.1 and 49.2 plans.
2. Staging check of Done when (author). No evidence found.
3. Nullability note on the stats contract. Superseded: an edition without review count has null ATQ and DEF together, enforced by check constraints (49.1 plan).
4. Follow-up review of 42.5 "Retirer". Superseded: `RemoveFromDecks` was deleted in 49.3.
5. Native apps with five tabs (author). No evidence found.
6. Process: refuse `built` with an open follow-up recommendation or without verification. Not landed: 49.7, 49.8 and 49.9 are `done` with stub plans and no verification record. This is the same class of gap as F1.
7. Process: check UI Code Map against the design system. No evidence found.
8. One cleanup ticket for shared progress-bar class and day-format helper. No evidence found.
9. Final-review gaps with tests. No evidence found.

## Action items

All proposed, none applied.

1. (author) Record or reconstruct what 49.7, 49.8 and 49.9 built and verified, so R7, R8 and R10 are evidenced. In particular confirm the deploy step rehearsal on a copy of production data (Done when 5) and that queued rows of removed jobs were cleared (F4).
2. (dev loop) Take the `RenameDeck` lock gap (F3) as a small fix ticket.
3. (author) Measure `DeckBuilder` and the duels page on the largest production collection (F5).
4. (process, bmad-ticket) Refuse `done` for a plan with no baseline, review log or verification section (F1, previous action 6).
5. (planning, via bmad-agent-po) Reconcile the epic Done when 3 with the 2026-12-08 amendment, so the file states what holds.

## Decision records

None proposed. Candidates (decks reserve nothing, values frozen at publication) are recorded in architecture decisions AD-52 and AD-53 per the epic file, and the 49.4 and 49.3 plans give no trade-off beyond them.

## Acceptance verdict

Accepted-with-open-items, criteria declared. All 9 tickets are finished, so no machine rejection applies. Done when 1, 2 and 3 (as amended) are supported by the 49.1, 49.4, 49.5 and 49.6 plans and their recorded passing tests. Done when 4 (R7, R8) and 5 (R10) rest on tickets whose plans are stubs, so they are shown only indirectly by later shipped work. Open items: F1, F3, F4, F5 and action items 1 to 5. A human decision overrides this verdict.

## Open questions

- Did the deploy rehearsal of 49.8 run on production data, and with what result?
- Were the queued rows of removed duel jobs cleared before the new code ran?
- The aggregate views and `bmad-review` pass were not run; would a measured range per plan change any finding?

## Assumptions

- The epic resolved from the explicit folder argument to `epic-duel-values-and-decks-of-8`.
- `pending_tickets` was empty, so no retro over unfinished work was needed.
- The machine verdict accepted-with-open-items was chosen from the evidence alone; no human was consulted.
- Aggregate views, `bmad-review` and `git_evidence.py` were skipped in this headless run and the scope is narrowed accordingly; findings F1 to F6 are limited to plan text, tickets.toml and git log subjects.
- Release status claimed (v1.5.2 line) comes from `git tag` only, not from a production check.
- Action items are proposed only; no decision record was written.
