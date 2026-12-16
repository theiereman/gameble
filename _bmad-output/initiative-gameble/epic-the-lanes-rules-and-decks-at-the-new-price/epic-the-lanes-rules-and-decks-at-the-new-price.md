---
tracker_id: ""
key: ""
type: epic
title: "The lanes rules, and decks at the new price"
parent: initiative-gameble
status: done
covers: ["CAP-39", "CAP-40", "CAP-41"]
after: []
assignee: ""
risk: high
estimate: ""
estimate_basis: ""
---

# The lanes rules, and decks at the new price

## Description

The lanes duel becomes rules version 3. Once the author has locked the mode, a pure engine plays a duel from its placements (3 lanes, 4 turns, both players placing in secret, DEF counted double, cards that wear, a score in place of life), every rules version is reached through one entry, and a duel stores its placements and starts from two frozen decks and two draw orders drawn by the server. Decks are priced under the new rules: a card costs its ATQ plus 1, 2, 4, 5 or 6 for a DEF of 1 to 5, a deck of 8 to 12 cards at most 85, with no order. The editor, the deck list, the freeze into a duel and the three game decks follow. No board is built here: that is epic 58.

## Outcome

A player's decks read their cost out of 85 with each card's price, a deck over the budget is kept and refused with its reason, and the code can start a lanes duel and replay it from its placements. The signal is the spec's duels beta line, read on the lanes duel once it ships (epic 60).

## Requirements

- R1 (CAP-41) — Nothing of rules version 3 is built before the author locks the mode, after players have tried the mockup; the lock also settles the two rule values the architecture holds as assumptions: both seats absent at once, and the clock a returning live seat gets. (change-lanes-duel.md, decision 1; AD-82; architecture, Deferred)
- R2 (CAP-41) — The lanes rules live in one pure object, `DuelRules::V3`, that holds its values as data (3 lanes, 4 turns, a hand of 4, at most 3 cards a turn and 3 a side in a lane, decks of 8 to 12 cards, the turn budgets 20, 20, 21, 21, DEF counted double, the empty turns that lose) and rolls nothing: `reveal` plays one turn from the two placements, `refusal` is the only test of legality, and a replay of the stored placements gives the same board and scores. (duel-rules.md, A duel; AD-54)
- R3 (CAP-41) — `Game::DuelRules.for(version)` is the single entry to a version's rules and `DuelRules.current` the version new duels start under; nothing outside `DuelRules` names a version's class, code asks a duel's version its kind (`rounds`, `shooting`, `lanes`), a duel takes the current version when its challenge or practice is created and keeps it, and every duel operation refuses a duel of another version (`:superseded`). (AD-54)
- R4 (CAP-40) — A card's cost and the deck budget are data of the rules version, read through one function by the deck builder, the bot's deck, the challenge view and the editor; no sum of ATQ and DEF and no budget figure is written anywhere else, locale strings included; decks are priced under version 3 from this epic on. (duel-rules.md, The price of a card; AD-52)
- R5 (CAP-41) — A duel stores each seat's placements in `game_duel_placements`, one row per card placed, unique per duel, turn, seat and position and per duel, seat and card; the lanes columns and checks bind to `rules_version >= 3`, and a score is no longer capped at 10 outside version 1. (AD-54; AD-82, step 2)
- R6 (CAP-41) — A lanes duel starts from two frozen snapshots of 8 to 12 cards and two draw orders drawn by the server, which no view shows ahead; one set of steps is the only writer of a reveal and of an end; a banned or deleted player loses a lanes duel at once. (duel-rules.md, A duel, Time and absence; AD-54, AD-56)
- R7 (CAP-40, CAP-39) — The deck editor builds 8 to 12 cards within the budget with no order, the 9th to the 12th optional: each card shows its cost, the deck its cost against the budget, and one line says what the first turn's budget lets the deck play. (duel-rules.md, Decks; EXPERIENCE.md, Deck editor)
- R8 (CAP-40) — A saved deck that the new price puts over the budget is kept, marked over budget in the deck list, and refused when a duel starts until its owner brings it back within the budget. (change-lanes-duel.md, decision 7; AD-52; EXPERIENCE.md, Deck over budget)
- R9 (CAP-40) — The three game decks keep their names and are rebuilt under the new price: Les stars offensive, L'équilibré balanced, Les cultes defensive, each of 8 to 12 cards as close to the budget as the collection allows. (change-lanes-duel.md, decision 8; AD-52)

## Done when

1. The author's lock of the lanes duel is recorded in Notes with the two values it settles, and no other entry of epics 57 to 60 started before it.
2. The engine plays the rule cases of the mockup's `check.mjs` and replays a duel from its placements to the same board and scores.
3. Every deck screen reads a card's cost and the budget of 85 from the rules in force; a grep finds no cost computed as ATQ plus DEF and no deck or turn budget figure outside `DuelRules` in the deck and duel files and their locale keys, the version-2 reader excepted, and no class of a rules version named outside it.
4. A challenge accepted and a practice start a lanes duel with both snapshots and both draw orders stored and shown to nobody; a ban or a deletion finishes it; the schema regenerated from the migrations matches.
5. A deck over 85 is kept, reads "Hors budget" in the deck list, and cannot be sent or accepted in a challenge, the refusal saying why.
6. A player's three unedited game decks are rebuilt under the new price, the same collection always giving the same decks, each of 8 to 12 cards within 85.

## Boundaries

The rules engine, the entry to rules versions, the storage of a lanes duel, its start and its end by removal, and decks under the new price (`Game` duels and decks, the deck screens). Not the board, placing, the clock or the bot (epic 58), not deferred play (epic 59), not the record, the measures, the switch in production or the removal of the shooting play (epic 60).

## References

- parent — _bmad-output/initiative-gameble/initiative-gameble.md
- change — _bmad-output/initiative-gameble/change-lanes-duel/change-lanes-duel.md, Sections 1, 4.4 and 6 (approved by the author on 2026-12-08)
- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-39, CAP-40, CAP-41
- spec — _bmad-output/initiative-gameble/spec-gameble/duel-rules.md, The price of a card, Decks, A duel, The switch from the shooting duel
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-52, AD-53, AD-54, AD-56, AD-82; Deferred (Both seats absent at once, Live turn clock, Game deck shapes)
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Duels (Deck list, Deck editor, Duel values, Défier un ami, Challenge received), State Patterns (Deck over budget); DESIGN.md, Duels (Deck list, Deck editor, Duel values)
- study — _bmad-output/initiative-gameble/forge-duel-lanes/forge-duel-lanes.md; mockup/Main.dc.html; mockup/check.mjs (the rule cases the engine's tests take over)
- mockup — https://claude.ai/artifact/KPkU82gHPfpxmn3P1dAoCd
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-adversary-lanes-duel.md, findings 5, 11, 13 and 16
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-reality-lanes-duel.md, findings 3, 7, 8, 11 and 13
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-rubric-lanes-duel.md, Section 2 (Epic 57)

## Notes

- Decision (2026-12-08, author): the lanes duel replaces the shooting duel as rules version 3, in one switch with no feature flag; the proposal `change-lanes-duel.md` is approved with the 21 recommended answers of its Section 6. Epics 57 to 60 apply its Section 4.4.
- Decision (2026-12-08, author, decision 1): the build starts only once players have tried the mockup and the author locks the mode. Entry 1 is that gate: every other entry of epics 57 to 60 waits on it, directly or through its chain, and none is given a plan or a status before it is done.
- Decision (2026-12-08, author, decision 17): the lanes duel ships as release 1.5.0, ahead of squads (epics 54 to 56); its production delivery is epic 60's release entry.
- Decision (author, 2026-12-08): the lanes duel is built on the branch `feature/lanes-duel`, cut from `develop`, and deployed all at once ("commit tout ça sur une branche et on déploiera tout d'un coup"). `develop` stays releasable; the branch takes `develop`'s fixes by merge. This answers the open question below; the lock of the mode (entry 1) still waits.
- Open question (for the author, not decided here): entry 4 turns `DuelRules.current` to 3, after which `develop` has no playable duel between friends until epic 58 is built, while the author cuts patch releases from `develop`. Either the lanes work lives on a long-lived branch cut from `develop` until the four epics are done (recommended: `develop` stays releasable and the lanes branch takes its fixes by merge), or no release leaves `develop` meanwhile and a fix ships from a branch cut from the last tag, as for the duel beta (AD-82 as written). The author chooses at entry 1, whose `verify` records the choice, so that no build session reaches entry 4 without it.
- Open question (for the author, at entry 1): beside the two values of R1, the mockup trial is the moment for the points the proposal left to it: the 45 seconds of a live turn (decision 9, the mockup has no clock), how the end of a duel without a KO is marked (decision 16), and whether the player's own draw pile lists its titles (decision 11, corrected after approval). The late acceptance of a deferred challenge (AD-56, `[ASSUMPTION]`) is open too. None blocks this epic except the end when both seats are absent, which is a value of rules version 3 and cannot change after its release without a version 4; the returning seat's clock is a setting of `DuelClock`, built in 58.8, and the draw pile's answer is asked at entry 1 because 58.1 and 58.6 build on it.
- Decision (2026-12-09, author): the mode is locked on the rule of `change-lanes-duel.md` Section 4.5, after the author tried the mockup that plays it ("ok alors on part sur cet optimum", then "je valide la maquette, on enchaine"): up to 3 cards a turn, decks of 8 to 12 cards within 85, turns of 20, 20, 21, 21. The author chose not to wait for other players. The two values of R1: both seats absent at once is a draw with ending `absence`; a live seat that returns gets the later of the deadline and its return plus 45 s, once per seat and turn (first answered "no extra time", then "finalement ajoutons du temps quand il revient d'un afk"). The lanes work lives on `feature/lanes-duel` (decision above); the player's own draw pile lists its titles, the opponent's shows only its count (the proposal's recommended answer 11, approved 2026-12-08). Entry 1 is done; AD-54 and AD-56 carry both values.
- Decision (2026-12-08): entry 9 of epic 53 (the contract release of the alpha's leftovers) stays in epic 53 and is AD-82's first step, a release of its own cut before the build starts; entries 2 and 5 wait on it, so no lanes story is built and no lanes migration runs before it. It does not wait on entry 1: it holds nothing of version 3.
- Decision (2026-12-08): entry 2 is the contract slice every other entry calls (the engine and its exported cases); the tracer bullet is entries 2, 5 and 9 together, a lanes duel started with its snapshots and draw orders stored and played by the engine in tests, since no screen exists before epic 58; the first reveal from stored rows is 58.3, which builds `DuelTurnSteps.reveal`.
- Decision (2026-12-08): sequencing. Entries 2, 3 and 4 are one lane on the rules and their callers, opened once entry 1 and 53.9 are done; entry 5 (migrations only) runs beside them; entries 6, 7 and 8 are one lane on the deck code after entry 4; entry 9 waits on the schema and on entry 7, which owns `FrozenDeck`; entry 10 follows entry 9; entry 11 is the sweep.
- Decision (2026-12-08): against Section 4.4, this epic adds entry 1 (the gate), entry 3 (the single entry to rules versions and the version a duel keeps: `DuelRules::V2` is named directly about 60 times), entry 9 (the start of a lanes duel and `DuelTurnSteps`, split from "A duel stores each seat's placements and draw order") and entry 10 (the call sites of `Duel#shooting?`, eleven with the three that leave in 60.8, and the removed player). Section 4.4's story 3 also turns `DuelRules.current` to 3 (entry 4), which the architecture's reviews found without an owner. The ids here are not Section 4.4's numbers, which the three reviews use.
- Source conflict: spec CAP-40 and duel-rules.md, Decks — the game "rebuilds them at each challenge until the player edits them" vs AD-52: a game deck stores its 8 card rows, written when it is created and rewritten only by the deploy step of a rules version, never on a collection change. Entries 8 and 9 follow AD-52, which was brought in line with the code.
- Source conflict: EXPERIENCE.md, Deck editor — "each change saves at once" with ANNULER undoing the last change vs AD-52: the editor keeps its changes in its screen module until Save, through `SaveDeck`. The code as built has a save action; entry 6 keeps it unless the author says otherwise.
- Source conflict: EXPERIENCE.md, Deck list — "A game deck is never over budget: the game rebuilds it" vs AD-82: a recipe the collection can no longer field keeps its rows, so an unedited game deck can be over budget after the switch. Entry 7 marks it like any other deck.
- Source conflict: EXPERIENCE.md, Duel values and the card detail, and DESIGN.md — every card face shows ATQ and DEF everywhere, and the card detail carries "Coût en deck" and "Compte double en duel" vs spec CAP-39 and AD-53: ATQ and DEF show on the duel and deck screens only, and a cost in the duel hand and the deck editor only. No entry of epics 57 to 60 builds those lines; the epics follow CAP-39 and AD-53.
- Open question (spec, Open questions, Deck start): as built a new deck starts empty in the editor and is saved whole; CAP-40 and EXPERIENCE.md say it starts from one of the three recipes or a copy, never empty. Entries 6 and 7 keep what is built (`CreateDeck` stays uncalled); the author decides which stands.
- Assumption (AD-54): "every duel operation refuses a duel of another version" is read in entry 3 as the operations that play a duel; the steps a ban, a deletion, an unfriending or a move to private call still end a duel of any version, since their callers raise on a failure.
- Assumption: the three game decks keep their names in the order Les stars (offensive), L'équilibré (balanced), Les cultes (defensive), as the spec's Assumptions say; the aim of each recipe is set by entry 8 from the production sample of `forge-duel-lanes.md`.
- Assumption (EXPERIENCE.md, Duel values, `[ASSUMPTION]`): on the board, in both hands and in the deck editor a card shows the DEF it plays with, twice its value (2 to 10), so that a lane's figure can be worked out from the cards; a card's price is still read from its DEF of 1 to 5. Entry 6 and epic 58 draw it so until the author says otherwise.
- High-risk checks: entry 2 (a published version's rules never change) by the rule cases of `check.mjs` and a thorough review; entry 4 (the version in force turns to 3) by the author's answer to the open question above, recorded by entry 1; entry 5's migrations by CI's schema drift job and by the rehearsal on a restored copy of production data (epic 60, entry 10); entries 7 and 9 (the freeze and the finishing step moved out of `DuelShooting`) by the shooting duel's own suite passing unchanged and a thorough review; entry 10 by the author banning and deleting a test opponent mid-duel on staging (epic 60, entry 11).
- Waits on epic 53 because: its entry 9 contracts what the alpha left in a release cut before the lanes build starts (AD-82, step 1). The epic builds on epics 49 to 52, in production since v1.4.5; it declares no `after` on them, since their work shipped and `tickets.py` still reads their entries as planned for want of plan files.
