---
epic: epic-stakes-double-or-nothing-and-seum
date: 2026-12-16
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: Stakes, double-or-nothing and seum

## Epic summary

- Epic: [epic-stakes-double-or-nothing-and-seum.md](epic-stakes-double-or-nothing-and-seum.md), 8 tickets, all `done`; `pending_tickets` is empty; none left at `built`.
- Tickets: 52.1 stakes on a challenge (R1, R2), 52.2 staked launch step (R3), 52.3 settling the pot (R4), 52.4 stakes when a player leaves (R5), 52.5 double-or-nothing (R6), 52.6 tied accounts (R7, hitl), 52.7 seum gauge (R8), 52.8 refactor sweep.
- Trace (`tickets.py trace`): all of R1 to R8 covered, no dangling covers, no OKR or invariant declarations (legacy epic). One plan link gap: plan 52.1 lists R1, R2 as missing ids.
- Ranges: only plan 52.1 carries a `baseline_revision` (7954b3f2b). The other seven plans are 55 to 70 byte stubs with no baseline, so no per-ticket range exists. Inferred range 7954b3f2b..4310c252b (sweep commit, 2026-12-02) holds 32 commits and 242 files, mixed with other beta epics (deferred duels, deck editor); it is not an attributable epic diff.
- Epic commits named by subject: 7044bf532 (stakes), 48397b83c (launch step), 83df3b0f1 (settlement), fca4b32d1 (leaving), 98d7d29c5 (double-or-nothing), edb39013d (alt signals), bfe8c1c91 (seum), 4310c252b (sweep).
- Evidence available: epic file, tickets.toml, plan 52.1, commit log, current code. Missing: session logs (process-lesson analysis skipped), plans 52.2 to 52.8 content, run folders (none), previous retro (none read).

## Findings

1. **Epic's own stake model was reversed a day after build.** Commit bc923fd08 (2026-12-03) states "a challenge carries no stake ... card bets move to trades between friends" and "the launch and withdraw step and its event are gone". R1, R2 (stake on a challenge), R3 (launch step) and Done when 1 no longer describe the product. The epic Notes record only the 2026-12-08 seum retirement, not this pivot. Disposition: accept; reconcile the epic file via Sofia.
2. **Seum (R8, Done when 5) is retired.** Notes (2026-12-08) and code: `seum_retired.rb`, `duel_seum.rb`, commit 63d1e595d "the shooting play leaves the code". Table and columns leave in 60.12. Disposition: accept as superseded.
3. **Surviving scope is in the code.** `ReleaseStakes` and `ChallengeFromTrade` operations exist (`app/domains/game/app/operations/game/`), `game_duel_stakes` is in `db/schema.rb` line 725, `release_player.rb` handles staked duels, commit edb39013d feeds settled stakes to alt signals (R7), commit fca4b32d1 covers R5. Not exercised at runtime in this run.
4. **Evidence gap.** Seven plans are stubs with no baseline or review log, so no per-ticket diff, review triage or verification record can be checked. Disposition: defer; planning hygiene.
5. **Churn.** Same-day build (2026-12-02), sweep 52.8 (4310c252b) followed by later removals; high rework relative to value shipped. Source: git log dates.

## Behavior verification

Runtime behavior not exercised in this headless run; the stake paths changed again after this epic (bc923fd08, 63d1e595d), so the epic-time flows no longer exist as specified.

## Previous-retro follow-through

No previous retrospective file was read for this epic; nothing to follow through on.

## Action items

1. Sofia (`bmad-agent-po`): add a Decision note to the epic file recording the 2026-12-03 pivot (no stake on a challenge, no launch step) and mark R1 to R3 and Done when 1 to 3 and 5 as superseded or restated for trades. Proposed, not applied.
2. Author: before the 60.12 contract release, confirm `game_duel_stakes` is still wanted by the trade duel flow (it is read by `ReleaseStakes`, settlement and alt signals).
3. Process: when a design change supersedes shipped requirements, record it in the epic Notes the same day.

## Decision records

None proposed: the plans' frozen blocks are stubs except 52.1, whose decisions (stake rows with `reserved_at`, idempotent `ReleaseStakes`) are reversible reservations bookkeeping and not surprising.

## Acceptance verdict

**accepted-with-open-items**, criteria declared. All 8 tickets are finished, so the unfinished-ticket rule does not apply. Done when 3 and 4 (double-or-nothing lock and release, tied accounts, deleted player's stake to the opponent) are backed by shipped commits (98d7d29c5, edb39013d, fca4b32d1) but not re-run here. Done when 1, 2 (as a challenge stake) and 5 were met at build time then superseded by author decisions (2026-12-03 pivot, 2026-12-08 seum retirement), hence open items 1 to 3 above rather than rejection.

## Open questions

- Does the trade duel still reserve stakes through `game_duel_stakes` exactly as R2 and Done when 1 describe, now that challenges carry none? Not verified.

## Assumptions

- Epic resolved from the folder given in the invocation.
- `pending_tickets` was empty; no confirmation was needed.
- Verdict rendered by the machine on declared criteria, treating author-recorded supersessions as met-then-superseded rather than failed.
- `bmad-review` and behavior checks were not run; scope narrowed to commit log, plans and current code presence checks.
- No decision record proposed or written.
