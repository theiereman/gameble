---
epic: epic-duel-beta-rewards-record-and-release
date: 2026-12-16
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: The duel beta's rewards, record and release

## Epic summary

- Folder resolved from the `-H` argument. `tickets.py status`: 7 tickets, 7 done, `pending_tickets` empty, none left at `built`.
- Tickets: 53.1 capsule returns, 53.2 record and head-to-head, 53.4 back-office page, 53.5 export, 53.6 BETA tag, 53.7 refactor sweep, 53.9 contract release. All done. Entry 3 (achievements) and entry 8 (ship the beta) are absent: dropped and recorded in the epic file Notes.
- Ranges: only 53.1 (`333694b0d`) and 53.9 (`84653ae30`) have a full plan with `baseline_revision`. The plans of 53.2, 53.4, 53.5, 53.6, 53.7 are frontmatter-only stubs (title, ticket, status). No range, no Review Triage Log, no Verification for them; `git_evidence.py` was not run.
- Trace: R3 uncovered (moved to the lanes-duel epic, see Notes); plan coverage lists missing ids R1 for 53.1 and R7 for 53.9; no OKRs or invariants declared. `problems` also reports four orphan plans in `epic-exotic-cards`, outside this epic.
- Evidence missing: session logs, run folders, companions, previous retrospective (none exists).

## Findings

1. Spec drift handled in the epic file. The 2026-12-08 lanes-duel decision supersedes parts of R2 (Plus beau coup, Victoire a 1 PV), R4 and R5 (shots). Done when 2 and 4 hold only "as amended" in epic 60. Source: epic file Notes. Disposition: accept; the epic's own Done when 2 and 4 text is stale.
2. Five of seven plans are stubs. Their delivery cannot be audited from this folder. Source: `tickets/story-*-plan.md` (64 to 84 bytes). Disposition: defer; process lesson: a ticket built without a plan leaves no review or verification record.
3. 53.1 shipped a capsule with one residual: the winner's tab badge is not live-refreshed. Source: `story-the-duel-capsule-returns-plan.md`, Auto Run Result and Review Triage Log. Disposition: defer.
4. 53.9 dropped two tables, the `duel_stats` feed kind and swapped checks, but deliberately left `game_duels.practice`, `bot_archetype` and `game_feed_entries.moves` for a later contract release. Current `db/schema.rb` lines 759, 761, 821 still hold them. Source: plan 53.9 Design Notes; `deferred-work.md`. Disposition: defer, tracked.
5. Review depth was "quick, single read" by the author's choice on both audited plans. Source: both plans' `review: quick`. Disposition: accept; the deep pass over the branch is still owed.
6. Code state, light check: `Game::DuelCapsule` exists (`app/domains/game/app/models/game/duel_capsule.rb`); the locale carries `beta: BETA` (`config/locales/en.yml:2218`); `Game::ExportOf` has `decks`, `duels` and `stakes` rows. Consistent with R1, R5, R6.

## Behavior verification

Runtime behavior was not exercised in this headless run. The audited plans record green test runs and a migration up/down/up check for 53.9 (plan Verification).

## Previous-retro follow-through

No previous retrospective file exists; nothing to follow through on.

## Action items

1. Owner Sofia (`bmad-agent-po`): reconcile Done when 2 and 4 and R2/R4/R5 in the epic file with the lanes-duel amendment (proposed, not applied).
2. Owner author: schedule the contract release that drops `practice`, `bot_archetype`, `moves` once a release with `ignored_columns` is deployed.
3. Owner dev: decide whether the capsule badge live-refresh gap (finding 3) becomes a ticket.
4. Owner author: run the planned deep review over the whole duel branch; for the five stub plans, confirm the work through the epic 60 review.

## Decision records

None proposed. The 53.9 choice to keep three columns is recorded in the plan and `deferred-work.md`; no ADR file written (headless).

## Acceptance verdict

Accepted-with-open-items, criteria declared. Every ticket is finished. Done when 1 (capsule), 5 (release, met by 1.4.5 and the contract release 53.9) hold on the evidence. Done when 2, 3, 4 hold only through the lanes-duel amendment and epic 60. Open items: the stale epic text, the deferred column drop, the unauditable stub plans.

## Open questions

- Did 53.2, 53.4, 53.5, 53.6, 53.7 get a review at all? No record in this folder.

## Assumptions

- Epic selected from the explicit folder argument.
- `pending_tickets` was empty, so the machine verdict is not forced to rejected.
- Missing plan baselines were recorded as gaps rather than recovered from the mainline.
- The verdict is rendered on the evidence alone, with no human decision.
- `bmad-review` was not run on a diff; the diff scope was narrowed to the two full plans.
