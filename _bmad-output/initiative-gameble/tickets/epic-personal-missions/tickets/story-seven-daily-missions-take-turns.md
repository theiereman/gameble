---
id: 3
type: story
title: "Seven daily missions take turns"
parent: epic-personal-missions
covers: [E65-REQ-02, E65-REQ-03]
invariants: [INV-2, INV-3]
context: [_bmad-output/initiative-gameble/spec-gameble/personal-missions.md, _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md]
after: [2]
refined: true
hitl: false
risk: medium
---

# Seven daily missions take turns

## Description

Trading, finishing a duel, entrusting 5 cards and putting a card up for sale join the list, and the day's three missions come from a shuffled order of all seven, the same for every player. A tied account and a duel not played to its end count for nothing.

## Requirements

### Rotation

- **E65-REQ-02 — Shuffled order:** The game shall take the day's three missions, in a shuffled order, from the seven of `personal-missions.md`.
- **E65-REQ-02 — No early return:** The game shall bring no mission back before the seven have been out.
- **E65-REQ-02 — Not twice a day:** The game shall never give the same mission twice on one day.
- **E65-REQ-02 — Same for all:** The game shall give every player the same three missions on a given UTC day.

### The four new missions

- **E65-REQ-03 — Trade:** WHEN a trade is accepted, "Faire un échange" shall be finished that UTC day for both players.
- **E65-REQ-03 — Duel:** WHEN a duel against a player, live or deferred, ends on points, "Terminer un duel" shall be finished that UTC day for both players.
- **E65-REQ-03 — Entrust:** WHEN a player entrusts copies, "Confier 5 cartes" shall gain the number of copies entrusted.
- **E65-REQ-03 — Sale:** WHEN a player opens a sale, "Mettre une carte en vente" shall be finished that UTC day.
- **E65-REQ-03 — Wanted table:** The wanted table's entrustments and sales shall count like those of the market's own forms.

### What counts for nothing

- **E65-REQ-03 — Tied accounts:** IF the other player's account is tied to the player's, THEN the trade or the duel shall move no mission.
- **E65-REQ-03 — Unfinished duel:** IF a duel ends by absence or by a removed account, THEN it shall move no mission.
- **E65-REQ-03 — Tie found later:** IF a tie is found after a mission was finished, THEN the mission shall stay finished.

## Invariants & Boundaries

- Binding invariants: `INV-2` (tied accounts), `INV-3` (duels played out)
- Must not change: the panel, its lines and its capsule, which story 2 delivers; the missions of story 2 and their counting.
- Must not change: the market's amounts, caps, ledger balances and reconciliation; trades, duels and their rewards.
- Must not change: how tied accounts are found and reviewed.
- Out, story 4: the weekly trades and duels missions.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| E65-REQ-02 | 200 blocks of 7 days, counted from the list's first day | In each block, each mission three times, never twice on a day, none back before the seven are out | Domain test on the calendar |
| E65-REQ-02, same for all | Two players, one day; the same day asked twice | The same three missions | Domain test |
| E65-REQ-02, past days | A later list added with a future first day | Past and current days unchanged | Domain test |
| E65-REQ-03, trade | Accepted; declined; counter-offer accepted; proposed the day before | Finished for both; nothing; finished for both; finished on the day of acceptance | Domain test, table |
| E65-REQ-03, duel | Live and deferred, won, lost and drawn on points; a squad war's duel | Finished for both players, on the day the duel ends | Domain test, table |
| E65-REQ-03, INV-3 | Ended by absence; by a removed account; a practice duel | Counter still at 0 | Domain test, table |
| E65-REQ-03, INV-2 | Trade and duel between tied accounts; the tie set aside by staff | Counter still at 0; counted once set aside | Domain test |
| E65-REQ-03, tie found later | Mission finished, then the tie appears | Still "Récupérer"; the capsule is collected | Domain test |
| E65-REQ-03, entrust | 3 copies then 2; 5 copies of one card; 5 on the wanted table | "3 / 5" then finished; finished; finished | Domain tests, both forms |
| E65-REQ-03, daily cap | 5 chosen, the day's PiCoin cap lets 3 in | "3 / 5" | Domain test |
| E65-REQ-03, sale | From the form; from the wanted table; sold at once to a waiting order; cancelled just after | Finished each time | Domain tests |
| E65-REQ-03, before the release | An entrustment made before the release, the same day | Not counted | Domain test |
| Market ledger | Any entrustment | The amounts and the reconciliation are those of today | The market's existing tests |

Verify: Over 7 simulated days each mission comes out three times and never twice on a day; tests move each new counter once, the wanted table's sales and entrustments included, and none for a tied account or a duel ended by absence.

## References

- parent — _bmad-output/initiative-gameble/tickets/epic-personal-missions/epic-personal-missions.md, section Requirements
- spec — _bmad-output/initiative-gameble/spec-gameble/personal-missions.md, section Missions
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Copy deck (Mission names)
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-87 (progress, completion), AD-89 (copies on the mint entry, two `Game::MarketPort` questions), AD-90 (dated list, laps), AD-41 (ledger)

## Notes

- Decision (author, 2026-12-23): a squad war's duel counts, as a duel against a player.
- Decision (author, 2026-12-23): a sale sold at once to a waiting order counts, since it opens a sale; a copy that the day's PiCoin cap keeps out of an entrustment does not count.
- Decision (author, 2026-12-23): How it works lists the seven missions and adds "Un duel compte s'il est joué jusqu'au bout." / "A duel counts when it is played to its end." It does not mention tied accounts, and neither does the hub: the counter just does not move.
- Decision (author, 2026-12-23): the capture of copies starts at the release, so an entrustment made earlier that day is not counted, and nothing tells the player.
- Decision (author, 2026-12-23): while staff keep the market closed, entrusting and selling missions cannot be done and nothing says so.
- Note: a mission finished only because staff set a tie aside gets its record at the collection or at the next counted action.
- Note for the builder: the stories ship together, so the list of three never starts in production: the list of seven takes its place, its first day being the release day or earlier. From then on, a list that has started is never edited.
