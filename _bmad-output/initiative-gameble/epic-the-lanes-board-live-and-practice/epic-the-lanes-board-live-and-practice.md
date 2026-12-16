---
tracker_id: ""
key: ""
type: epic
title: "The lanes board, live and against the bot"
parent: initiative-gameble
status: done
covers: ["CAP-41", "CAP-42", "CAP-50"]
after: []
assignee: ""
risk: high
estimate: ""
estimate_basis: ""
---

# The lanes board, live and against the bot

## Description

Two friends play a lanes duel live, and a player plays one alone against the bot. Each turn both place 1 to 3 hand cards in three lanes, in secret and within the turn's budget; each sees only that the other is ready, and the two placements are revealed together. The board sums a lane up as one signed figure and one colour and the two scores as one bar pulled to the side that leads, with no text that does not help understanding. A turn resolves lane by lane, the worn cards showing after the last lane. The duel ends on points after four turns. A live turn lasts 45 seconds for both players at once; a disconnected player has 60 seconds; the game never plays for a player. On a phone the board fits the screen without scrolling from 360 × 640. The board meets the accessibility floor of duels, which the mockup does not.

## Outcome

A player challenges an online friend or the bot and plays a lanes duel to its end on a phone or a desktop, reading each lane from its figure and the duel from its bar. The signal is the spec's duels beta line: lanes duels finished against players, once epic 60 ships them.

## Requirements

- R1 (CAP-41) — `DuelView.for(duel, seat)` is the only way a lanes duel reaches a player, page, stream, bot and export alike, built from the replay of the revealed turns only: a placement is secret until its turn is revealed, the other seat's view saying "ready" and nothing more, its hand included, and no view gives a draw order or a pile beyond its count. (AD-54, AD-55)
- R2 (CAP-41) — Each turn both players place 1 to 3 hand cards, each in a lane, or confirm none when they have no room, within the turn's budget and at most 3 cards a side in a lane; `PlaceCards` refuses what the engine refuses, answers a repeat with the stored placement, and the placement that completes the turn reveals it in the same transaction; each seat's stream carries its own view only. (duel-rules.md, A duel; AD-54, AD-55)
- R3 (CAP-41) — The board: the opponent across the top and the player at the foot, three Lanes each summed up as one Lane figure, the Score bar with its projected stretch, the Duel hand with each card's cost, the Turn budget, Placing by drag, by two taps or by the keyboard, taking a card back, "RÉVÉLER" then "PRÊT"; no text that does not help understanding, an error the only sentence of a turn. (duel-rules.md, The board; EXPERIENCE.md, Duel board, Lane, Lane figure, Score bar, Duel hand, Placing, Turn budget; DESIGN.md, Duels)
- R4 (CAP-41) — A turn resolves as Reveal, Strike lane by lane, then Wear: the worn figures and the cards going out show once the last lane has struck; animations snap, and each effect has a reduced-motion form with nothing that shakes, flashes or loops. (duel-rules.md, The board; EXPERIENCE.md, Reveal, Strike, Wear; DESIGN.md, Duel impact)
- R5 (CAP-41) — The player sees the opponent's hand all through the duel, unchanged between the opening of a turn and its reveal; their own draw pile as a count with what is left, never its order; the journal as one line a turn; and a card's details in a sheet. (change-lanes-duel.md, decision 11; EXPERIENCE.md, Opponent's hand, Draw pile, Duel journal, Duel card details)
- R6 (CAP-41, CAP-42) — After 4 turns the higher score wins and equal scores are a draw; the result shows the outcome "aux points", the pot of a trade duel, the capsule, the head-to-head, the turns, the feedback link and the rematch; a finished shooting duel keeps the result it had. (duel-rules.md, A duel, Reward and record; EXPERIENCE.md, Duel result)
- R7 (CAP-41) — The server keeps the clock: 45 seconds a live turn for both players at once, the turn revealed when both are ready or at 0 with what each has placed, an empty turn included; a second empty turn in a row loses; a disconnected player's turn is never counted empty, the duel waits 60 seconds, then they lose; the game never plays for a player. (duel-rules.md, Time and absence; AD-55, AD-56; EXPERIENCE.md, Turn clock)
- R8 (CAP-50) — The practice duel: a bot that plans on the board as it stands before the turn with a look ahead that counts wear, never reading the player's placement of the turn nor a draw order, with a deck drawn from the catalog within the budget; no clock for the player; it counts for nothing. (duel-rules.md, Practice duel; AD-54)
- R9 (CAP-41) — On a phone each side is pinned and the lanes take the height left: the board does not scroll from 360 × 640 CSS px upward and scrolls below; it has no landscape layout of its own. (change-lanes-duel.md, decisions 12 and 13; EXPERIENCE.md, Responsive & Platform, Duel board on the phone)
- R10 (CAP-41) — The board meets the accessibility floor of duels: every action by the keyboard and a way without dragging for every drag, colour never the only signal, no text dimmed by opacity, one sentence a turn for screen readers in a polite status line, focus never left on `body`, targets of 44 × 44 CSS px 8 px apart, text sized in rem and no meaningful text under 10 px, figures read as words, never more than three flashes a second at full motion, nothing told by a tooltip alone; server HTML with no `style` attribute, no markup built in script, tokens only. It is a requirement of every board entry, and entry 13 completes it. (change-lanes-duel.md, Section 4.3; EXPERIENCE.md, Accessibility Floor, Duels)
- R11 (CAP-41, CAP-50) — The Duels screen resumes a live lanes duel, starts practice and lists finished duels of every rules version; "Comment ça marche" carries the lanes rules. (EXPERIENCE.md, Duels screen, Practice duel)

## Done when

1. Two friends play a live lanes duel to its result on a phone and a desktop: each places in secret, sees "PRÊT" and nothing else of the other's turn (checked in every page, stream, JSON and log line), and the result matches a replay of the stored placements.
2. A practice duel against the bot plays to its end with no clock; over seeded runs the bot beats random legal play in at least 85 % of duels.
3. A player who lets 45 seconds pass has what they placed revealed, is warned after an empty turn and loses at the second in a row; a player who closes the page has 60 seconds, with no empty turn counted, before losing; the game never plays for a player.
4. At 360 × 640 CSS px a turn is played with the page not scrolling, every target at least 44 × 44 px.
5. A whole duel is played with the keyboard alone and read by a screen reader as one sentence a turn; under reduced motion nothing shakes, flashes or loops.

## Boundaries

The live and practice lanes duel: the lanes view, `PlaceCards`, the seat streams, the board and its motion, the live clock, the bot, the result, the Duels screen and the rules page. Not the engine, the storage or decks (epic 57), not deferred duels, their notices, or the start, the lapse and the trade's screen of a trade duel (epic 59; a stake's settlement at the end and the pot on the result are here), not the record's feats, the achievements, the measures, the switch or the removal of the shooting play (epic 60). The shooting board stays in the code until epic 60 removes it.

## References

- parent — _bmad-output/initiative-gameble/initiative-gameble.md
- change — _bmad-output/initiative-gameble/change-lanes-duel/change-lanes-duel.md, Sections 1, 4.3, 4.4 and 6
- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-41, CAP-42, CAP-50; Constraints (Honest odds, Platforms)
- spec — _bmad-output/initiative-gameble/spec-gameble/duel-rules.md, Starting a duel (Live), A duel, The board, Time and absence, Practice duel
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-16, AD-30, AD-54, AD-55, AD-56, AD-57; Deferred (Live turn clock, Both seats absent at once)
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Duels (Duels screen, Défier un ami, Challenge received, Duel board, Lane, Lane figure, Score bar, Duel hand, Placing, Turn budget, Reveal, Strike, Wear, Opponent's hand, Draw pile, Duel journal, Duel card details, Turn clock, Duel result, Practice duel); Accessibility Floor (Duels); Responsive & Platform (Duel board on the phone)
- design — _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, Duels (Duel board, Lane, Lane figure, Score bar, Duel hand, Turn budget, Draw pile, Placing, Opponent's hand, Duel journal, Turn clock, Duel card details, Duel impact, Reveal, Strike, Wear, Duel time and absence, Duel result, Practice duel)
- design — docs/design-system.md
- study — _bmad-output/initiative-gameble/forge-duel-lanes/mockup/Main.dc.html (the arrangement, placing, reveal, strikes, wear and phone board; not the contract); mockup/versus.mjs (how the bot fares)
- mockup — https://claude.ai/artifact/KPkU82gHPfpxmn3P1dAoCd
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-adversary-lanes-duel.md, findings 1, 4, 6, 8, 9, 10, 11, 12 and 13
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-rubric-lanes-duel.md, Section 2 (Epic 58)

## Notes

- Decision (2026-12-08, author, decision 1): nothing here starts before the author locks the mode; every entry waits on epic 57's entry 1 through entries 57.9 and 57.10.
- Decision (2026-12-08, author, decision 9): a live turn lasts 45 seconds for both players at once, with no extension (a first setting: the mockup has no clock, and the spec and the architecture keep it to be tried); the accessibility gap on timing is accepted again, and deferred duels and practice are the ways to play without the live clock.
- Decision (2026-12-08, author, decisions 12 and 13): the phone board does not scroll from 360 × 640 upward and has no landscape layout of its own.
- Decision (2026-12-08, author, decision 14): the sentences hidden from sight are kept for screen readers only, one per turn.
- Decision (2026-12-08): entry 1 is the contract slice (the lanes view and its secrecy, settled before any screen); the tracer bullet is entries 1 to 4, first seen running in entry 4's two-browser test: two sessions place, read "PRÊT" and see the same revealed turn.
- Decision (2026-12-08): sequencing. The board is one lane: entries 2, 3, 4, 5, 6, 7 in order, then 9, 10, 11 and 13. Entry 8 (the server's clock) is domain work after entries 3 and 5, beside entries 6 and 7; entry 10 (the bot) follows entry 9, since the practice board is the live one without its clock; entries 11 and 12 follow the bot side by side. Entry 14 is the sweep.
- Decision (2026-12-08): fourteen entries, past the usual eight to twelve, kept as one epic because the board is one lane with one owner. Against Section 4.4: "A player places cards and both placements are revealed together" is split into the view (entry 1) and the operation (entry 3), since the review found the secrecy of the other seat's hand to be the critical point; "The board shows three lanes" is split into the board at rest (entry 2) and placing (entry 4); "The turn clock and absence" into the server's clock (entry 8) and what the board shows (entry 9); "The opponent's hand and the journal" also takes the draw pile and the card's details (entry 6); entry 12 (the Duels screen and "Comment ça marche") is added.
- Decision (2026-12-08): the accessibility floor of duels is a requirement of every board entry (2, 4, 5, 6, 7, 9, 11), not a late pass: each builds its part with the keyboard, the names and the reduced-motion form. Entry 13 completes what crosses them (the DOM order, the status line, focus) and checks the whole.
- Handoff: entry 57.9 begins the lanes times in `DuelClock` and entry 57.10 leaves four sites skipping a lanes duel, which entries 1, 3 and 8 end; entry 3 builds `DuelTurnSteps.reveal`; a deck's cost on the challenge sheets is 57.4's and the challenger's cards by cost entry 1's; entry 57.6 builds the card component's cost option, which the Duel hand reuses; entry 57.2 exports the engine's cases as the fixture entry 4's Vitest reads; entry 5 sets the reveal's staging time in `DuelClock`, which entry 8 adds to each later live turn, and builds `SeeDuelTurns`, which epic 59 reuses to play out a deferred turn; entry 7 leaves the place where epic 60's entry 1 marks "Plus gros écart" by the scores.
- Source conflict: change-lanes-duel.md, decision 11 as corrected, and EXPERIENCE.md, Draw pile — the player's own pile lists what is left by title, never in draw order vs spec CAP-41 and duel-rules.md ("neither draw pile is shown") and AD-54 (the view never gives "a pile beyond its count"). Entry 6 follows the mockup and the UX documents, as the correction says; the author confirms or changes it.
- Source conflict: DESIGN.md, Lane — a lane is "one button" vs EXPERIENCE.md, Accessibility Floor: a lane is a group that holds its card buttons, placing by the keyboard going through a separate "Colonnes" toolbar. Entries 4 and 13 follow the accessibility floor.
- Assumption (EXPERIENCE.md and DESIGN.md, each marked `[ASSUMPTION]`): the entries build the DEF shown doubled on the board and in both hands; the copies of "RÉVÉLER", "PRÊT", "PLEINE", the two error sentences, "Tour vide", "VICTOIRE PAR ABANDON" and "Défaite : temps écoulé"; the ready chip; the phone journal as a sheet and one sheet per overlapped side; the tablet arrangement; the clock starting once the draw has landed; and focus moving from "RÉVÉLER" to the hand. Refusing a card before any request, from the caps in the view, is assumed too (entry 4), where AD-54 has the screen module decide nothing.
- Source conflict: EXPERIENCE.md, Turn clock — a seat back in time gets "the seconds the clock showed when their connection dropped" vs AD-56: its return plus 45 s, once per seat and turn. Settled by the author on 2026-12-09: the later of the deadline and the return plus 45 s, once per seat and turn, as AD-56 has it (epic 57, entry 1).
- Open question (decision 16): with no KO a duel has no high point at its end; the author decides after players have tried the mockup. Until then entry 7 draws the last swing of the bar and the result screen.
- Unknown: whether the phone board fits 640 px of height with 44 px targets and the 10 px floor; the mockup needs 726 px. Entry 11 proves it or brings the question back to the author.
- Unknown: the cost of the planner per turn on the `duel_bots` worker with a look ahead that counts wear; measured in entry 10.
- High-risk checks: the secrecy of the view and of the streams (entries 1 and 3) by a thorough review of every broadcast, page and JSON of a lanes duel, recorded by entry 3 before entry 4 starts (its `verify`); entries 4 and 9 by the author's two-device play on staging (epic 60, entry 11); entry 8 by the job tests of a placement racing its deadline and by the author disconnecting a device mid-turn on staging; entry 11 by the author on a real phone of 360 × 640.
- Waits on epic 57 because: the board renders the lanes view of a duel that the engine replays, that 57.9 starts and that 57.5 stores; the hand shows the cost built in 57.6. Production delivery is epic 60's release entry.
