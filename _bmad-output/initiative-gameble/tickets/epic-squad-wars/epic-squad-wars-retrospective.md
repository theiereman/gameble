---
epic: epic-squad-wars
date: 2026-12-22
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: Squads fight a weekly war

## Epic summary

- Epic file: [epic-squad-wars.md](epic-squad-wars.md), Requirements R1 to R8 and six `Done when` criteria.
- Twelve tickets, all `done`, in production since v1.7.1 (2026-12-21). Seven plans (entries 1, 2, 3, 4, 9, 10, 12) are front matter only: nothing was recorded for them.
- Evidence: epic file, `tickets.toml`, the plans, `pending-approvals.md`, targeted reads of the current code. No tests, servers or staging checks were run.

## Done when

| # | State | Evidence (read, not run) |
|---|-------|--------------------------|
| 1 Pairing, frozen roster, bell, idempotent | met | `squads/weekly_wars_job.rb:15-23`; `weekly_wars_test.rb`. The "first Monday after deploy" gate was removed (`f37543950`); the author records that the first wars were paired (56.8). |
| 2 Non-friend war duel counts; unanswered counts nothing | met | `challenge_friend.rb:13-17`, `war_figures.rb:28-38`; `war_challenge_test.rb`, `war_challenge_lapse_test.rb:39` |
| 3 War screen and Pont, same figures, per member | met | `war_figures.rb`; `war_screen_test.rb:24` |
| 4 One capsule per winner, none twice, record | met | `grant_war_capsule.rb`, `settle_war.rb`; `grant_war_capsule_test.rb` |
| 5 Capsule opens, violet, three cards | met | `test/system/booster_test.rb:123` |
| 6 Export and anonymised roster row | met | `grant_war_capsule_test.rb:115`, `release_player.rb:45` |

The rules moved after the tickets: the mean of the three fronts now decides (`1a47d8088`, `war_verdict.rb:8-19`), the market front is sales revenue, and duel wins are capped at three per pair with tied accounts excluded (`war_figures.rb:36-42`). R2 and R5 in the epic file still describe the first rules.

## Open items

### Bug or risk in code

1. **The capsule catch-up has no end.** `CAPSULE_CATCH_UP = 14.days` is declared and never used (`weekly_wars_job.rb:7`), so `regrant_missing_capsules` (`weekly_wars_job.rb:29-35`) rescans every settled war each hour. A banned or deleted winner keeps `left_at` and `capsule_pack_id` nil (`release_player.rb:45` clears it on deletion), so a job is enqueued for them every hour for good and returns at once (`grant_war_capsule.rb:11`). A player unbanned months later receives the old capsules. The test (`grant_war_capsule_test.rb:139-153`) does not cover the 14-day bound.

### Author decision

2. **A duel launched from a trade never counts in a war.** `ChallengeFromTrade` calls `open_challenge` without `squad_war_id` (`challenge_from_trade.rb:25`), and the Duels front reads only that column (`war_figures.rb:29`). Two friends on opposing squads who play their trade as a duel add nothing.
3. **Too-late warning.** The epic left the rule (move deadlines against the war's end) to the author's review; it is built (`war_duel_timing.rb`) and no settlement is recorded.
4. **Unreviewed copy and art, built as `[ASSUMPTION]`:** the older-squad tiebreak wording (`en.yml:7415`, `fr.yml:7226`), the "your squad wars" deletion item (`en.yml:84`, `fr.yml:4800`), and the violet band ramp of the war canister.

### Nice to have

- `CurrentWar.for` runs twice on a member's squad page (`squads_controller.rb:35` through `WarBoard.for`, and `:60`).
- `war-roster__figure` has no style rule (`wars/_roster.html.erb:21`).

## Closed or settled since the plans

- Direction copy for pairing and victory: settled 2026-12-22 (55.7), shortened in `733ee58d0`.
- A refused capsule grant (no published season) was not retried: the job now retries and the hourly job re-enqueues (`grant_war_capsule_job.rb:9`, `f37543950`).
- "No war-pack case in the heal test": covered by `grant_war_capsule_test.rb:76`.
- PALMARÈS row layout not opened by a system test: `squad_page_test.rb:87` now visits the record page.
- The two "removed duel" filters differing on a NULL ending: a finished duel always has an ending (`game_duels_lanes_check`, `db/schema.rb`).
- Farming between two accounts: bounded by the per-pair cap and the tied-account exclusion (`war_figures.rb:36-42`).
- `FIRST_WAR_MONDAY` and `Game::ActiveMembers.as_of`: the first was removed, the second built (`active_members.rb:4`).
- The bell promising a capsule to a banned or deleted winner: not reachable by that player; no action.

## Previous-retro follow-through

Not checked.

## Action items (proposals)

1. Apply `CAPSULE_CATCH_UP` to the settled wars rescanned, with a test past the bound, or delete the constant and skip banned and deleted winners.
2. Author: decide whether a trade duel between opposing members counts in the war; settle the too-late rule and the copy of item 4.
3. Bring R2 and R5 of the epic file level with the shipped rules, through `bmad-agent-po`.

## Acceptance verdict

**accepted-with-open-items.** All six criteria are met as far as the code and the tests present show. One low-severity defect in the catch-up job and three author decisions remain.

## Could not verify

No test run here; no production data (whether a war has settled and granted capsules); the seven empty plans leave their review history unknown.

## Follow-up of 2026-12-22

Fixed: the hourly job stops owing a war capsule 14 days after the war was settled.
