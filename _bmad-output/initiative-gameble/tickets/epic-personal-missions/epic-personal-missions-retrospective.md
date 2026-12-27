---
epic: epic-personal-missions
date: 2026-12-27
verdict: accepted-with-open-items
criteria: declared
headless: false
---

# Retrospective: Personal missions, daily and weekly

## Epic summary

- Epic file: [epic-personal-missions.md](epic-personal-missions.md), requirements E65-REQ-01 to 22, invariants INV-1 to INV-4 and five `Done when` criteria.
- Five tickets, all at `built` when reviewed, `done` since the author closed the epic on 2026-12-27: 65.1 weekly quota, 65.2 daily missions and their capsule, 65.3 seven missions in turn, 65.4 weekly missions and figures, 65.5 notice and waiting capsules. No ticket is unfinished.
- State at the time of review: on staging as v1.9.0-rc.1 (`f5b775166`). The author released it to production as v1.9.0 the same day.
- Trace: every requirement is covered, no dangling id, no invariant left out. The epic declares no OKR. The report is marked not clean only because the plans do not list all the context files of their stories.
- Ranges: the baseline of 65.1 (`05591ed8d`) is on the history of `develop`; those of 65.2 to 65.5 are gone (rebased). Each story was recovered as one commit, measured as `<sha>~1..<sha>`:

| Story | Commit | Change |
| --- | --- | --- |
| 65.1 | `c5cae4c68` | 31 files, +362 −192 |
| 65.2 | `ab61f3726` | 120 files, +2494 −411 |
| 65.3 | `f2a660049` | 50 files, +946 −217 |
| 65.4 | `81d7d4693` | 84 files, +1961 −298 |
| 65.5 | `43d3eeb7f` | 46 files, +1045 −57 |

- Evidence read: epic, spec companion, five stories, five plans, the code of the five commits. Three independent reviewers (adversarial, edge cases, verification gaps) read the whole diff, without fixtures, images, `schema.rb` and generated themes.
- Missing: session logs were not read, so there is no process analysis from them. No run folder exists.

## Findings

### Tied to the release date

1. **The completion figures start before the release.** `CompletionFigures::FIRST_DAY` is 2026-12-25 and `FIRST_WEEK` 2026-12-21 (`completion_figures.rb:4-5`). E65-REQ-20 starts them at the release's day and week. Observed: the back-office page shows 25 and 26 December at 0 %. These figures are the epic's own success signal. **Fix now.**
2. **The first trades week ends on Sunday 27 December at midnight UTC.** `Calendar::FIRST_FRIENDS_WEEK` is 2026-12-21 (`calendar.rb:7`). A release on Sunday keeps the rule (the week counts from its Monday) but leaves players a few hours of it. A release from Monday opens on duels, against E65-REQ-05. Observed: the week of 28 December gives `weekly_duels`. **Accept** for a release on Sunday 27 December (author's decision that day); the date must never move afterwards: once players hold weekly completions, moving this date turns the weeks over and a waiting capsule of the old order is no longer recognised (`mission_completion.rb`, `period`).
3. **The legal page is dated 25 December** (`fr.yml:528`, `en.yml:6004`); the author's decision in 65.1 is the release day. **Fix now.**

### Completion and waiting capsules (boundary of 65.2 and 65.5)

4. **A completion job that fails is never made up.** `CompleteJob` retries only `ActiveRecord::Deadlocked` (`complete_job.rb:6`). The hub shows "Récupérer" from the live count, but the 14-day wait reads stored rows only (`MissionCompletion.waiting`). If the job died and the player does not collect before the change, the capsule is lost. No failure was observed. **Defer**, next release: wider retries and a job after midnight UTC that records the missions finished in the periods just ended (`record_all` already skips existing rows).
5. **The deploy window can hit the same case.** Solid Queue runs inside Puma (`config/deploy.yml:53`, `config/puma.rb:38`), so a worker of the old container can take a `CompleteJob` it does not know. 65.5 already accepted the actions made between the recording and the traffic switch. **Accept**; finding 4's job closes it. Check failed jobs after the deploy.
6. **A mission finished only because staff set a tie aside gets no record by itself.** Noted in 65.3 as recorded at the collection or at the next counted action. **Accept**; finding 4's job closes it too.
7. **Every counted action takes the bank lock, even when the mission is already recorded** (`complete.rb:10`, the lock `OpenPack` takes, `open_pack.rb:21`). A player opening many capsules queues jobs that do nothing. Cost not measured. **Defer**, with finding 4: leave before the lock when the row exists.

### Release safety

8. **A rollback to v1.8.0 would break the deletion of an account that collected a mission capsule.** `game_mission_completions.pack_id` references `game_packs`, and the old `ReleasePlayer` deletes the packs without the completions (`release_player.rb:46` in v1.8.0). **Accept**: fix forward rather than roll back for long.

### Verification gaps (all confirmed by search)

9. No test compares the real draw of the mission capsules with their published odds; only the size, the absence of Commons and the weekly guarantee are tested (`collect_mission_capsule_test.rb:174`). **Defer.**
10. No test holds that `MissionCapsulesCollected` refreshes the player's other screens (`player_stream.rb:122`); `player_stream_test.rb:65` does it for the daily capsule only. **Defer.**
11. The focus tests carry a copy of the hub's `data-action` (`missions_focus_controller.test.ts:15`), so removing it from `home.html.erb` fails no behaviour test. **Defer.**
12. The capsule's origin name is not tested after a redraw in the browser (`booster_render.ts:88`). **Defer.**

### Aggregate views

- **Architecture:** packwerk finds no offence; the cross-domain SQL, operation step, file size and planning reference checks pass. The market answers through two new `Game::MarketPort` questions, as planned.
- **Duplication:** none found. Day and week share one path (`Period`, `Periods`), both collections share `CapsuleGranting`.
- **Size:** no large class. The biggest file of the epic is `missions.css`, 171 lines; the mission models hold 7 to 32 lines each.
- **Pattern divergence:** none found.
- **Lists of capsule kinds:** both kinds are in the reserve, the luck odds, the luck detail, the fortune tallies, the rules and the capsule screen. An unopened capsule of an earlier season is redrawn in the same tiers (`pack_redraw.rb`), so the weekly guarantee holds.

### Reported and accepted

- Yesterday's button pressed after midnight is refused: E65-REQ-08. A recorded capsule then waits on the first line.
- Cards entrusted before the release count for nothing, and a tie found later undoes nothing: author's decisions in 65.3.
- "Capsule du jour" on the hub and "Capsule quotidienne" on the capsule screen name the same capsule: the hub's wording is the approved copy deck's.

## Behavior verification

Run on 2026-12-27 on a temporary copy of the development database, deleted since.

- **Release rehearsal:** the seven migrations pass; the boot recording runs twice without error. The copy held no finished mission, so it recorded none.
- **Notice:** a trade accepted by a friend while the player is on the collection shows "Mission accomplie / Faire un échange" without a reload; both players get their record.
- **Hub:** "2 capsules en attente" with a third, past its 14 days, left out; one click gives one daily and one weekly capsule of three cards; the trade's capsule is then collected; the friends mission reads 1 / 3. Seen at 1440px and 390px in French.
- **INV-1:** six collections at once on two finished missions give two capsules and four refusals.
- **Other screens:** the lime capsule and its name, the published odds in How it works, the back-office figures.
- **Tests:** 283 Ruby tests of the epic and 57 vitest tests pass. The system tests passed on GitHub on 2026-12-26 on `1dd576244`, which holds the five stories.
- **Not exercised:** the opening animation of a mission capsule, a real passage of midnight (a system test covers it), the English screens, the native apps, a side-by-side comparison with the mockups (the plans record their own), and the time the boot recording takes on production data.

## Previous-retro follow-through

From [epic-personal-communications-from-the-direction-retrospective.md](../epic-personal-communications-from-the-direction/epic-personal-communications-from-the-direction-retrospective.md):

- "Decide whether the day's message should stay fixed once seen" (author): no evidence found.
- "Decide on the export and the retention wording" (author): no evidence found.
- "Note in the epic that the message is not shown on phones" (author): no evidence found.

`pending-approvals.md` approves the personal messages as shipped (2026-12-22, 64.6) without naming these three points.

## Action items

1. After the release of 27 December, set `CompletionFigures::FIRST_DAY` and the legal page to that day. `FIRST_FRIENDS_WEEK` and `FIRST_WEEK` stay at 21 December. Done on `develop` on 2026-12-27, on the author's word.
2. Record at each change the finished missions that have no row, widen the job's retries, and leave before the lock when the row exists (findings 4 to 7). Ticket: [A finished mission never loses its waiting capsule](../../../backlog/story-a-finished-mission-never-loses-its-waiting-capsule.md).
3. Add the four missing tests (findings 9 to 12). Ticket: [The mission capsules are held by tests](../../../backlog/story-the-mission-capsules-are-held-by-tests.md).
4. After the deploy, check the failed jobs for `Game::Missions::CompleteJob`. Owner: author. Proposed.
5. Process: a story that writes a release date in code or copy names it in one place the release step reads. Here three constants in two files and the legal date in both locales waited on notes in stories 65.1 and 65.4. Owner: author. Proposed.
6. Read the completion rates four weeks after the release, as the epic's outcome says. Owner: author.

## Decision records

None proposed. The lasting decisions (progress read live and completion stored once, two capsule kinds, copies on the ledger, missions computed from the date) are already recorded as AD-87 to AD-90 in the architecture.

## Acceptance verdict

**accepted-with-open-items**, on the declared criteria. The author closed the epic on 2026-12-27.

1. Same missions for all, none back before the others: **met** (calendar tests, 14 days read).
2. Notice away from the hub, each capsule collected once, opened at its published odds: **met**, with the draw itself read in code and not measured (finding 9).
3. Tied accounts and duels ended by absence move nothing: **met** (domain tests).
4. A capsule waits 14 days, then is gone: **met** for every recorded mission (finding 4 is the exception).
5. The hub matches the mockups and nothing says "mission hebdo": **met** as far as the plans' measurements and the screens seen here show.

No finding loses or doubles a capsule in normal use, and none damages existing data. The author chose on 2026-12-27 to release v1.9.0-rc.1 as it is; findings 1 and 3 are corrected after it.

## Open questions

- How long does the boot recording take on production data? It reads every player once, and no run at that size was measured.
