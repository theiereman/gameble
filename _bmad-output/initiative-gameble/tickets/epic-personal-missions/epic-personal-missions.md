---
tracker_id: ""
key: ""
type: epic
title: "Personal missions, daily and weekly"
parent: initiative-gameble
status: done
covers: [CAP-61, CAP-4, CAP-12, CAP-14, CAP-16, CAP-60]
sources: [_bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, _bmad-output/initiative-gameble/forge-personal-missions/forge-personal-missions.md]
companions: [_bmad-output/initiative-gameble/spec-gameble/personal-missions.md]
after: []
assignee: ""
refined: false
risk: medium
estimate: ""
estimate_basis: ""
---

# Personal missions, daily and weekly

## Description

Every player gets the same three easy missions a day and two harder ones a week, made of what they already do in the game. Each one finished pays a capsule, collected in one click on the hub. The rules are in the spec's `personal-missions.md`, the screens in the mockups the author validated on 2026-12-23.

## Outcome

Players find a reason to come back each day and to try every part of the game. The signal is the spec's: the share of active players who complete each mission, read four weeks after the release, with no threshold.

## Invariants

- **INV-1 — One capsule per mission:** A mission shall pay a player at most one capsule, whatever the client sends.
- **INV-2 — Tied accounts:** IF a trade or a duel involves an account tied to the player's, THEN the missions shall ignore it.
- **INV-3 — Duels played out:** IF a duel ends by absence, by leaving a practice duel or by a removed account, THEN the missions shall ignore it.
- **INV-4 — Standard capsules only:** Capsule missions shall count standard capsules only.

## Requirements

- **E65-REQ-01 — Three a day:** WHEN a UTC day starts, the game shall give every player the same three daily missions, each counter at zero.
- **E65-REQ-02 — Rotation:** The game shall draw daily missions from a shuffled order of the list, repeating none within a day or before the list is used.
- **E65-REQ-03 — The daily list:** The game shall count the seven daily missions of `personal-missions.md` at their targets, on the day each action happens.
- **E65-REQ-04 — Two a week:** WHEN a week starts on Monday 00:00 UTC, the game shall give every player the 350-capsule mission and one social mission.
- **E65-REQ-05 — Social alternation:** The game shall alternate the social mission weekly between trading with 3 different friends and finishing 5 duels against players.
- **E65-REQ-06 — Mission capsule:** WHEN a player collects a daily mission, the game shall add one 3-card mission capsule at its published odds to the special reserve.
- **E65-REQ-07 — Weekly capsule:** WHEN a player collects a weekly mission, the game shall add one 3-card capsule, one Épique or better guaranteed, at the war capsule's odds.
- **E65-REQ-08 — Refused collection:** IF a mission is unfinished, already collected or past its 14 days, THEN the game shall refuse the collection and give nothing.
- **E65-REQ-09 — Notice:** WHEN a player finishes a mission, the game shall show "Mission accomplie" and the mission's name on the screen the player is on.
- **E65-REQ-10 — Waiting capsules:** WHILE capsules of past missions wait, the panel shall offer them all in one click on its first line, with their count.
- **E65-REQ-11 — Expiry:** IF a finished mission stays uncollected 14 days after its change, THEN the game shall drop it without a message.
- **E65-REQ-12 — Missions panel:** The hub shall show one Missions panel, first in the right column and first on a phone, in place of the daily capsule's panel.
- **E65-REQ-13 — Daily capsule line:** The daily section shall open with the daily capsule and its button, its rules and odds unchanged.
- **E65-REQ-14 — Mission line:** Each mission line shall show its name and its figure, replaced by "Récupérer" once finished, with no gauge.
- **E65-REQ-15 — Folded section:** WHEN every capsule of a section is collected, the section shall fold to one line with the time left.
- **E65-REQ-16 — Published odds:** How it works and each section's "i" shall publish the odds of its capsule.
- **E65-REQ-17 — Quota:** The interface shall name the community goal "Quota de la semaine" and its reward "capsule de quota", in French and English, everywhere it appears.
- **E65-REQ-18 — Daily Pixel panel:** WHEN the player has found the game, the Daily Pixel panel shall show the squares and "Capsule Pixel gagnée" on one line.
- **E65-REQ-19 — Personal data:** The game shall include mission records and capsules in the player's export, and erase the records with the account.
- **E65-REQ-20 — Completion figures:** The back-office shall show, per mission and period, the active players and those who finished it.
- **E65-REQ-21 — Silent end:** IF a mission is unfinished at its change, THEN the game shall replace it without a message.
- **E65-REQ-22 — No season:** IF no season is published, THEN the game shall refuse the collection and keep the mission to collect.

## Story Coverage Matrix

| Story | Slice | Requirements | Invariants |
| --- | --- | --- | --- |
| **1** | The community goal becomes the weekly quota | E65-REQ-17, 18 | |
| **2** | A player finishes a daily mission and collects its capsule | E65-REQ-01, 03 (three of the seven), 06, 08, 12 to 16, 19, 21, 22 | INV-1, INV-3, INV-4 |
| **3** | Seven daily missions take turns | E65-REQ-02, 03 | INV-2, INV-3 |
| **4** | Two weekly missions pay a guaranteed Épique | E65-REQ-04, 05, 07, 14 to 16, 20 | INV-1 to INV-4 |
| **5** | A finished mission is announced, and its capsule waits 14 days | E65-REQ-08 to 11 | INV-1 |

## Done when

1. On two consecutive days two players see the same three missions; over seven list places no mission comes back before the others have been out.
2. A player finishes a daily and a weekly mission, sees the notice away from the hub, collects each capsule once and opens it at its published odds.
3. A trade or a duel with a tied account, and a duel ended by absence, move no counter.
4. A capsule left uncollected is offered on the panel's waiting line for 14 days, then is gone.
5. The hub matches the validated mockups on a desktop and a phone, in French and English, and no screen says "mission hebdo" any more.

## Boundaries

- Non-goal: a reward for the whole set, missions drawn per player, a reroll, a gauge per mission, PiCoins as a reward.
- Non-goal: any change to the rules or odds of the daily capsule, the community goal, the Daily Pixel or the war.
- Non-goal: renaming the community goal in code, stored data or URLs.
- Touch point: market entrustments and sales — read as mission progress; owner: the Market domain, which already depends on Game.
- Touch point: tied accounts — asked through `Game::MarketPort.tied_accounts`; owner: the Market domain.

## References

- parent — _bmad-output/initiative-gameble/initiative-gameble.md, section Requirements
- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-61, CAP-4, CAP-12, CAP-14, CAP-16, CAP-60, Constraints (published odds, player-facing words)
- spec — _bmad-output/initiative-gameble/spec-gameble/personal-missions.md
- economy — _bmad-output/initiative-gameble/spec-gameble/market-economy.md, Known limits
- mockups — https://claude.ai/artifact/QmAyvE6hDdzCpTJ9fwFhcB (desktop hub, phone hub, panel states, Daily Pixel panel, "i" bubbles, capsule, notice), validated by the author on 2026-12-23
- design — docs/design-system.md; _bmad-output/initiative-gameble/ux-gameble/DESIGN.md (Missions panel, Weekly quota panel, Capsule origins) and EXPERIENCE.md (Copy deck, Hub, State Patterns, Flow 21)
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-87 to AD-90 (missions), AD-7, AD-41, AD-76 (every list a capsule kind joins)
- source — _bmad-output/initiative-gameble/forge-personal-missions/forge-personal-missions.md

## Notes

- Decision (2026-12-23, author): the daily missions rotate through a shuffled order of the whole list; some days have no capsule mission.
- Decision (2026-12-23, author): daily missions follow the weekly rules on tied accounts and on duels played to their end.
- Decision (2026-12-23, author): no mission twice on one day, trades first among the social missions, the Daily Pixel mission done when the player's game ends, squadmates as friends and repeated opponents counted, 14 days from the change, one name and look for both capsules.
- Decision (2026-12-23, author): the five stories ship in one release, so no finished mission is lost before story 5 keeps it.
- Decision (2026-12-23, author): "active players" in E65-REQ-20 are the members the game already counts as active, a daily capsule collected in the last 30 days, read at the end of the period.
- Assumption: E65-REQ-22 follows the daily capsule, which is refused while no season is published.
- Decision (2026-12-23, author): the split into five stories and their order are approved. The quota comes first, so "mission" never names two things; stories 2 to 5 then form one lane on the hub panel.
- Decision (2026-12-23, author): DESIGN.md and EXPERIENCE.md are up to date for the missions; the quota's reward notice is titled "Quota atteint", and the profile's luck detail counts the daily and weekly mission capsules on two lines.
- Decision (2026-12-23, author): a mission's progress is read live and its completion stored once, in one row per player, mission and period (AD-87); the daily and weekly capsules are two pack kinds with one look (AD-88).
- Decision (2026-12-23, author): the market writes the number of copies on the mint ledger entry and answers two new `Game::MarketPort` questions, copies entrusted and sales opened (AD-89); earlier entrustments count for nothing. The missions of a day and a week are computed from the UTC date (AD-90).
- Note for the builders: a duel played to its end has `ending` "points"; story 1 retitles the community goal's reward notice from "Mission accomplie" to "Quota atteint".
