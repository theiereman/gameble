---
tracker_id: ""
key: ""
type: epic
title: "The lanes duel's record, measures and release"
parent: initiative-gameble
covers: ["CAP-14", "CAP-17", "CAP-20", "CAP-40", "CAP-41", "CAP-42", "CAP-51", "CAP-53", "CAP-59"]
after: []
assignee: ""
risk: high
estimate: ""
estimate_basis: ""
---

# The lanes duel's record, measures and release

## Description

The lanes duel ships as release 1.5.0. The record carries over from the shooting duel and gains two feats read on lanes duels; the ten duel achievements and the Duelliste back are restated on it; the back-office measures each rules version and shows the shape of the decks that win, so that the price of a card can be tuned; the export lists a duel's placements. At the switch, one deploy task ends the shooting duels still open with their stakes released, deletes the seum gauges, rebuilds the game decks and closes the trades a shooting duel left stranded. The shooting play then leaves the code, its finished duels staying readable. A later release contracts what the shooting duel left in the schema.

## Outcome

Every player duels in lanes under the BÊTA tag, with a record that kept its history, and the author reads from the back-office which deck shapes win under the price in force. The signal is the spec's duels beta line: 30 days after the release, at least 5 players with 5 lanes duels each against players, and over the first 200 duels no deck style above 60 % against the others, else the price is tuned and the rules version raised.

## Requirements

- R1 (CAP-42) — Wins, losses, draws and the head-to-head count every duel against players since the beta, shooting duels included; the profile shows "Plus gros écart" (the widest winning margin) and "Victoires d'un point" (wins by one point), read on lanes duels that ended on points; they replace "Plus beau coup" and "Victoires à 1 PV". (change-lanes-duel.md, decision 4; duel-rules.md, Reward and record; AD-57)
- R2 (CAP-17, CAP-20, CAP-42) — The ten duel achievements of `achievements.md` and the Duelliste back read duels since the beta: the counting ones as the record does, the three restated ones ("Win a duel without any of your cards going out", "Win a duel by one point", "Win a duel with a deck of Commune and Peu commune cards only") on lanes wins that ended on points; alpha duels never count; they stay withheld until the release offers them. (change-lanes-duel.md, decision 5; achievements.md, Duel achievements; AD-37, AD-57)
- R3 (CAP-51) — The back-office duel page reads per rules version: duels finished, the draw share, the mean score and the mean gap, the share of empty turns and of duels lost by absence, the staked share, players' win rate against the bot and duel capsules per friend pair; practice duels have their own table. (spec, CAP-51; duel-rules.md, Measures; AD-57)
- R4 (CAP-59) — A back-office table lists, per rules version, the shape of each deck played in a finished duel against a player (its ATQ total, DEF total and cost) with its result, read from the deck as frozen in its duel, and gives each deck style's win rate against the others; nothing stores a shape. (change-lanes-duel.md, decision 15; spec, CAP-59; AD-57)
- R5 (CAP-14) — The export lists the player's decks, finished duels with their moves (a lanes duel's revealed placements and scores) and stakes, the opponent unnamed; an unfinished duel appears as the player's own view, without the other seat's unrevealed placement or either draw order. (AD-57)
- R6 (CAP-41, CAP-53, CAP-40) — At the switch, shooting duels still open end as the alpha's did: a challenge lapses, a duel in progress is cancelled, with no result and no capsule, their stakes and reserved trade cards released; the seum gauges are deleted; the game decks are rebuilt under the new price and the stored decks over budget counted; the trades a shooting duel left stranded are closed; no push and no bell line follows, the announcement tells the players. (change-lanes-duel.md, decisions 3, 6 and 7; duel-rules.md, The switch from the shooting duel; AD-82, step 3)
- R7 (CAP-41) — The shooting play leaves the code in one mechanical change, once the lanes duel plays end to end; what reads a finished shooting duel stays. (AD-54, Costs; AD-82, step 4)
- R8 (CAP-41, CAP-42) — The lanes duel ships in AD-82's order as release 1.5.0: the switch rehearsed on a restored copy of production data, the counts read in production and the date announced a few days ahead, the expand migrations, the switch task before the new code takes traffic and once more after; a later release contracts the shots, the seum and the shot-only columns. (change-lanes-duel.md, decisions 17 and 18; AD-82)

## Done when

1. The Duels screen and the profile show a record that still counts the shooting duels, with "Plus gros écart" and "Victoires d'un point" read on lanes duels.
2. Each of the ten duel achievements is earned from seeded duels since the beta and none from an alpha duel, and the back picker shows Duelliste at 50 wins, once the release offers them.
3. The back-office duel page shows, per rules version, the lanes figures and the table of deck styles against each other, read from frozen snapshots.
4. On a restored copy of production data, the switch task ends every open version-2 duel with no result, leaves no stake or trade reserved by an ended duel, deletes the seum gauges, rebuilds the game decks and reports its counts; a second run changes nothing.
5. No shooting move, aiming, seum or budget figure is left in the code outside the version-2 reader and the switch task with its operations, which leave in the contract release; a finished shooting duel still opens with its result.
6. Release 1.5.0 is published and production serves the lanes duel with no version-2 duel open; the contract release follows.

## Boundaries

The record's feats, the achievements, the back-office measures, the export, the switch in production, the removal of the shooting play, and the releases. Not the rules, the board or deferred play (epics 57 to 59), and no tuning of the price (a later rules version). The BÊTA tag and the feedback form stay as they are.

## References

- parent — _bmad-output/initiative-gameble/initiative-gameble.md
- change — _bmad-output/initiative-gameble/change-lanes-duel/change-lanes-duel.md, Sections 2, 4.4, 5 and 6 (decisions 3 to 7, 15, 17 and 18)
- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-14, CAP-17, CAP-20, CAP-40, CAP-41, CAP-42, CAP-51, CAP-53, CAP-59; Success signal (duels beta); Assumptions; Open questions
- spec — _bmad-output/initiative-gameble/spec-gameble/duel-rules.md, Reward and record, Measures, The switch from the shooting duel
- spec — _bmad-output/initiative-gameble/spec-gameble/achievements.md, Duel achievements
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-37, AD-54 (Costs), AD-57, AD-67, AD-68 (retired), AD-69, AD-82; Deferred (The last step of the lanes release, The release that offers the duel achievements, Duel tuning after the lanes release)
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Duels (Duel record, Head-to-head, Duel result); State Patterns (Shooting duels at the switch); DESIGN.md, Duels (Duel record)
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-reality-lanes-duel.md, findings 1, 2, 4, 5, 6 and 11
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-adversary-lanes-duel.md, findings 14 and 17
- review — _bmad-output/initiative-gameble/architecture-gameble/reviews/review-rubric-lanes-duel.md, Section 2 (Epic 60), F1 and F6

## Notes

- Decision (2026-12-08, author, decision 1): nothing here starts before the author locks the mode; every entry waits on epic 57's entry 1 through an entry of epics 57 to 59.
- Decision (2026-12-08, author, decisions 2, 17 and 18): one switch, no feature flag; release 1.5.0, ahead of squads; the alpha's leftovers are contracted before epic 57 (epic 53, entry 9), the shots and the seum after the lanes duel has shipped (entry 12).
- Decision (2026-12-08, author, decisions 3 and 6): shooting duels open at the switch end with no result, their stakes and reserved trade cards released, announced a few days ahead; the seum gauges are deleted, with one line in the announcement.
- Decision (2026-12-08): entry 1 is the tracer bullet, a finished lanes duel read by the record and the profile; entries 1 to 5 run once their prerequisites are built (entry 1 after 59.3, which adds the deferred line to the same result screen; entry 2 after entry 1, which owns the SQL of a lanes win and its margin; entry 4 after entry 3, which shares its page); entries 6 and 7 are the switch; entry 8 removes the shooting play once everything else is built; entries 10 to 12 are the author's.
- Decision (2026-12-08): entry 2 takes over entry 3 of epic 53 (duel achievements and the Duelliste back), never built, rewritten for the lanes duel; entry 11 replaces entry 8 of epic 53 (the author ships the duel beta), cancelled. Entry 9 of epic 53 stays there as AD-82's first step.
- Decision (2026-12-08): against Section 4.4: "The back-office shows how lanes duels play, and the shape of the decks that win" is split into the figures (entry 3) and the table of deck shapes (entry 4), a capability of its own (CAP-59); "Open shooting duels end at the switch, and players are told" is split into the two operations that end and close (entry 6) and the task with its counts and the seum (entry 7), and its announcement goes to the author's entry 10; `CloseStrandedTrade` and the read-only counts are added from AD-82; entry 10 (the rehearsal, the production counts and the announcement, days ahead of the release) is added before the release entry; a refactor sweep (entry 9) sits before the author's entries, as in epics 49 to 53.
- Open question (architecture, Deferred): whether release 1.5.0 offers the duel achievements is decided with the release; entry 2 builds them withheld and entry 11 carries the decision.
- Open question (architecture, Deferred): when `game_duel_shots` and the version-2 reader go, and whether a version-2 duel keeps more than its row, is decided when entry 12's release is cut.
- Unknown: where the five bands of DEF total that make the deck styles of entry 4 are cut (spec, Assumptions: set at the build); the spec's signal reads "a deck style above 60 % over 200 duels", so entry 4 shows the number of duels behind each rate and entry 3 the players with 5 lanes duels.
- Unknown (entries 7 and 10): AD-82 does not say how the switch task runs before the new code takes traffic in the Kamal flow (the boot's entrypoint, whose steps count inside the 30 s wait for `/up`, or by hand), nor how the read-only counts, which need version 3's price, are read in a production that does not run it yet.
- Assumption (achievements.md, "Assumed, the author away"): which title each restated condition keeps (Valuation Error the deck of Commune and Peu commune cards, Merger by Absorption no card out, Settled at the Margin the win by one point); the author confirms it in entry 2.
- Assumption (spec, Assumptions; EXPERIENCE.md, Duel result, `[ASSUMPTION]`): the two feats and the three restated achievements read only duels ended on points; "Plus gros écart" is marked by the result's scores when the win's margin is the player's widest; a finished shooting duel's result loses its seum lines (entry 8).
- Open question (entry 6): AD-82 names an event for three of the switch's operations and none for `CloseStrandedTrade`; `Game::TradeCancelled` would reach the player stream and any trade notice, against "no push and no bell line". Which event, and what hears it?
- Decision (2026-12-11, author, entry 2): Valuation Error is a win with a deck of Commune and Peu commune cards only, Merger by Absorption a win with none of the winner's cards out, Settled at the Margin a win by one point, all on lanes wins ended on points; Certified Versatility counts game-deck wins from lanes duels only, shooting duels having stored no recipe.
- Source conflict: spec, Assumptions — the counting achievements, "the three game decks" among them, count duels since the beta, shooting duels included vs AD-57: Certified Versatility reads `game_duel_seats.recipe`, a column the lanes expand adds and only a lanes freeze fills, so a shooting win with a game deck cannot count. Entry 2 follows AD-57; the author decides.
- Source conflict: spec CAP-59 — the table lists each deck played in a finished duel against a player, practice duels apart as in CAP-51 vs AD-57: `DuelDeckShapes` reads the non-practice duels ended `points` only, with no table of practice shapes. Entry 4 follows AD-57.
- Source conflict: spec CAP-42 — the ten duel achievements "are granted from the lanes duel's release" vs architecture, Deferred: whether release 1.5.0 offers them is decided with the release. Entry 2 builds them withheld; entry 11 carries the decision.
- Source conflict: spec CAP-42 ("alpha duels never count and no backfill grants them") vs AD-57: the release that first offers the duel achievements grants what history already holds through AD-37's backfill, without a toast, so the counting ones are granted from shooting wins. Entry 2 follows AD-57 and `achievements.md` ("no backfill for alpha duels").
- High-risk checks: entries 6 and 7 by the rehearsal on a restored copy of production data, its report read by the author before the release is published (entry 10); entry 8 by the full system suite run once in CI before the release (entry 11) and by a finished shooting duel opened on staging; entries 11 and 12 are the author's, entry 12's migrations checked by CI's schema drift job and on a copy of production data.
- Waits on epic 57 because: the switch task runs `RebuildGameDecks` (57.8) and the release waits on its sweep. Waits on epic 58 because: the achievements, the measures and the export read finished lanes duels (58.3, 58.10). Waits on epic 59 because: entry 1 marks the result screen once 59.3 has finished with it, the operation that ends an open duel shares `ReleaseStakes` and the closing of a trade with 59.2, and the shooting play leaves only once deferred lanes duels play.
