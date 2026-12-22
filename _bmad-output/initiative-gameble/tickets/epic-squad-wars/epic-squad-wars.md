---
tracker_id: ""
key: ""
type: epic
title: "Squads fight a weekly war"
parent: initiative-gameble
status: done
covers: ["CAP-56", "CAP-41", "CAP-52", "CAP-53", "CAP-4", "CAP-16", "CAP-13", "CAP-14"]
after: []
assignee: ""
risk: high
estimate: ""
estimate_basis: ""
---

# Squads fight a weekly war

## Description

Every Monday at 00:00 UTC the Brotherhood pairs squads with at least two active members, two by two, for a week. The roster is frozen at pairing. A war is won on most of three raw fronts (duels won against the opposing squad, standard capsules opened, PiCoins paid in market fees), members of the two squads may duel without being friends, and every member of the winning roster receives a war capsule in the special reserve.

## Outcome

For the players: a reason to open capsules, trade on the market and duel a stranger this week, on figures anyone can read. For the author: a weekly rhythm that gives the squads something to do, at no cost to the economy but one capsule per winner.

## Requirements

- R1 — An hourly, idempotent job pairs squads each Monday: squads with at least 2 active members, a seeded shuffle that avoids last week's opponent, an odd squad sits out, an ineligible squad is told why, and the roster is frozen at pairing; the deploy week is not paired. (CAP-56; squad-wars.md, Wars; AD-73)
- R2 — The three fronts are read from their sources over the war's window with no stored counter: duels won against a member of the opposing roster that ended in the window, standard capsules opened, PiCoins paid in stamps and commissions; each member's own counters are shown to the squad. (CAP-56; squad-wars.md, Wars; AD-74)
- R3 — The war screen and the Pont's GUERRE panel show the two squads side by side, each front's two figures, the countdown and each member's table, and say plainly when a squad has no opponent or too few active members. (CAP-56; EXPERIENCE.md, Escouade et guerre; mockup key-social-variants)
- R4 — During the war a member challenges a member of the opposing roster without being friends, live or deferred, with no stake between non-friends, an unanswered challenge starting no duel and counting nothing, a challenge lapsing at the war's end, and a warning when a challenge is sent too late to finish. (CAP-56, CAP-41, CAP-52, CAP-53; AD-75)
- R5 — A war settles after its end plus five minutes: most fronts wins, ties broken by capsules then fees, and as a last resort by the older squad; the record (Palmarès) of wars won shows on the squad page and each member hears the result in the bell. (CAP-56; squad-wars.md, Wars; AD-74)
- R6 — Each member of the winning roster who is still on it gets one war capsule in the special reserve, once; the capsule is a pack kind with its own violet tower origin, three cards at the weekly reward pack's odds with at least one Épique or better, and can be opened. (CAP-56, CAP-4, CAP-16; AD-76)
- R7 — The Direction's words for the pairing and the victory are approved by the author. (CAP-56, CAP-13; brotherhood-tone.md)
- R8 — A player's war roster rows with `left_at` and their war capsules are in the data export; roster rows stay on account deletion naming the anonymised player. (CAP-14; AD-72)

## Done when

1. On the first Monday after the deploy that has two eligible squads, the job pairs them, freezes their rosters and tells each member in the bell; a rerun changes nothing.
2. During the war, a member challenges an opposing member who is not a friend; the duel, finished before the end, adds to the Duels front, and the same challenge unanswered counts nothing.
3. The war screen and the Pont's panel show the three fronts for both squads from the same figures, with the per-member counters.
4. When the war settles, the winning roster receives one war capsule each, the loser nothing, a rerun grants nothing twice, and the squad page's record counts the war.
5. A war capsule opens through the booster screen with its violet tower and three cards, one of them Épique or better.
6. An export of a roster member lists the war and the capsule, and a deleted account leaves its roster row anonymised.

## Boundaries

The pairing job, the war's figures, the war screens, war duels, settlement, the war capsule and the Direction's words. Not squads themselves (epic-squads), not the trade thread or staff queue, no wars between more than two squads and no league.

## References

- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-56
- spec — _bmad-output/initiative-gameble/spec-gameble/squad-wars.md, Wars
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Escouade et guerre; Flow 16
- design — _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, Capsule origins and Escouade et guerre
- design — _bmad-output/initiative-gameble/ux-gameble/mockups/key-social-variants.html
- constraint — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-73, AD-74, AD-75, AD-76, AD-80
- spec — _bmad-output/initiative-gameble/spec-gameble/duel-rules.md

## Notes

- Decision: the epic waits on squads (epic-squads), on stakes (epic 52, entry 52.4) and only on entry 47.1 of epic 47 for the active-member query, not on the whole of that paused epic (2026-12-02).
- Decision: no `after` on epic 53: the version-1 duels are ended by the duel beta's deploy step (AD-70 step 2, in epic 50), which epic-squads already waits on, so `game_duels.squad_war_id` (entry 2) is added after it has run.
- Decision: the three epics of release 1.5 social ship as one cut after epic-trade-threads-and-the-staff-queue, whose release entry sets `FIRST_WAR_MONDAY`, schedules both jobs and validates the `subject_kind` check (2026-12-02).
- Decision: the war screen, the squad page's war variants and the challenge sheet are built to `docs/design-system.md` for 320 px and 200 %-text states and checked by a system test; every action an entry adds has a Pundit policy and every new failure code has `errors.<domain>.<code>` in `en.yml` and `fr.yml` by hand.
- Decision: entries 1 and 4 to 6 reuse the squad fixtures (epic-squads entry 2); the `BellItems` change is epic-squads entry 4's and the `ExportOf` change is its entry 9's, each extended here by a step of its own.
- Decision: FIRST_WAR_MONDAY is a constant whose value the release entry sets to the first Monday after the release deploy so the deploy week is never paired; the war pack kind (entry 11) and its checks are validated before the first war can settle, so settlement (entry 5) waits on it (AD-80).
- Decision: the tracer bullet is entry 1, a pair of squads paired and a frozen roster; entries 2, 9 and 11 then run in separate lanes; the gates (4), the lapse and stake rule (10) and the challenge screen (12, after the war screen 3) follow the figures; settlement (5) needs the figures, the lapse rule and the kind, and the capsule handler is entry 6.
- Decision: the too-late warning of the challenge sheet is computed from the duel's move deadlines (AD-56) against the war's end; the author confirms the rule in review (assumption, entry 12).
- Open question: Direction copy for the pairing and the victory is not approved (entry 7, hitl).
- Decision: confirmed by the author on 2026-12-02: a war level on all three fronts goes to the older squad, a case not expected; the war capsule holds 3 cards at the weekly reward pack's odds (author, 2026-12-02); pairing avoids last week's opponent (architecture Deferred).
- Unknown: `Game::ActiveMembers.as_of` is defined once for the job titles and this epic (AD-73): if entry 47.1 did not build it, entry 1 builds it for both.
- Risk: a farming pattern between two accounts on opposing squads has no signal today; revisit with the back-office if it shows (architecture Deferred).
- Decision (2026-12-08): the lanes duel replaces the shooting duel and ships first, as release 1.5.0 (change-lanes-duel, decision 17; AD-75 and AD-80 as amended). A war duel is a lanes duel: the entries that name `LaunchDuel`, a launch step, the seum gauge or shot deadlines (entries 4, 10 and 12) are reread when the epic is incepted again, and `game_duels.squad_war_id` (entry 2) is added after AD-82's switch. Its own `after` lines name nothing of the version-2 duel and are unchanged; whether epic-squads, which it waits on, takes an `after` on epic 60 is an open question in that epic's Notes.
