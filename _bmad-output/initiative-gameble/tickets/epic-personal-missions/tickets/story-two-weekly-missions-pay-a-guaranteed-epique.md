---
id: 4
type: story
title: "Two weekly missions pay a guaranteed Épique"
parent: epic-personal-missions
covers: [E65-REQ-04, E65-REQ-05, E65-REQ-07, E65-REQ-14, E65-REQ-15, E65-REQ-16, E65-REQ-20]
invariants: [INV-1, INV-2, INV-3, INV-4]
context: [_bmad-output/initiative-gameble/spec-gameble/personal-missions.md, _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, docs/design-system.md]
after: [3]
refined: true
hitl: false
risk: medium
---

# Two weekly missions pay a guaranteed Épique

## Description

The panel gains the week's two missions, 350 standard capsules and, week by week in turn, 3 different friends traded with or 5 duels against players, each paying a 3-card capsule with an Épique or better. The author reads each mission's completion rate in the back-office.

## Requirements

### The week's missions

- **E65-REQ-04 — Two a week:** WHEN a week starts on Monday 00:00 UTC, the game shall give every player "Ouvrir 350 capsules" and the week's social mission.
- **E65-REQ-04 — Capsules:** WHEN a player opens a standard capsule, the week's capsules mission shall gain one.
- **E65-REQ-05 — Alternation:** The game shall give "Échanger avec 3 amis" one week and "Terminer 5 duels" the next.
- **E65-REQ-05 — First week:** The game shall give "Échanger avec 3 amis" in the week of the release.
- **E65-REQ-05 — Friends:** WHEN a trade is accepted, the friends mission shall gain one for each player who had not yet traded with the other that week.
- **E65-REQ-05 — Duels:** WHEN a duel against a player ends on points, the duels mission shall gain one for both players.
- **E65-REQ-05 — Repeated opponent:** The duels mission shall count every duel played against the same player.

### The weekly capsule

- **E65-REQ-07 — Weekly capsule:** WHEN a player collects a finished weekly mission, the game shall add one 3-card mission capsule to the special reserve.
- **E65-REQ-07 — Guarantee:** The game shall put at least one Épique or better in every weekly mission capsule.
- **E65-REQ-07 — Odds:** The game shall draw the weekly mission capsule at the war capsule's odds.
- **E65-REQ-07 — One look:** The weekly capsule shall show the name, canister and colour of the daily mission capsule.
- **E65-REQ-07 — Luck detail:** The profile's luck detail shall count weekly mission capsules on their own line, against their own odds.
- **E65-REQ-07 — No season:** IF no season is published, THEN the game shall refuse the collection and keep the mission to collect.

### Panel and published odds

- **E65-REQ-14 — Week's section:** The panel shall show "Missions de la semaine" under the day's section, with the same mission lines.
- **E65-REQ-15 — Folded section:** WHEN both weekly capsules are collected, the week's section shall fold to one line with the time left.
- **E65-REQ-15 — Each on its own:** The day's section and the week's section shall fold independently.
- **E65-REQ-16 — The section's "i":** The week's "i" shall show the capsule's odds and "Une Épique ou mieux garantie".
- **E65-REQ-16 — How it works:** How it works shall publish the weekly missions, their targets, their change, the guarantee and the odds of their capsule.

### Completion figures

- **E65-REQ-20 — Figures:** The back-office shall show, per mission and period, the active players, those who finished it and their share.
- **E65-REQ-20 — First period:** The figures shall start at the release's day for the daily missions and at its week for the weekly ones.
- **E65-REQ-20 — Access:** IF a player without a staff role opens the figures, THEN the back-office shall refuse them.

## Invariants & Boundaries

- Binding invariants: `INV-1` (one capsule per mission), `INV-2` (tied accounts), `INV-3` (duels played out), `INV-4` (standard capsules only)
- Must not change: the daily missions, their capsule and its odds; the war capsule and its odds.
- Must not change: the weekly quota, which keeps its own week, count and capsule.
- One action moves the daily and the weekly mission that both count it.
- Out, story 5: the notice and the waiting line. Until then a finished weekly mission not collected leaves the panel on Monday 00:00 UTC, its record kept.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| E65-REQ-04, change | Sunday 23:59:59 UTC, then Monday 00:00 UTC | The last opening counts in the old week; new counters at 0 | Domain test |
| E65-REQ-04, INV-4 | 349 standard capsules and one of each special kind | "349 / 350" | Domain test |
| E65-REQ-04, release week | Actions done on the week's earlier days, before the release | Counted | Domain test |
| E65-REQ-05, alternation | Four Mondays in a row, one across the new year | Trades, duels, trades, duels | Domain test on the calendar |
| E65-REQ-05, friends | Two trades with one friend; one each with two others; a squadmate | "1 / 3"; finished; counted as a friend | Domain test, table |
| E65-REQ-05, duels | Five duels with one player; one lost, one drawn | Finished; all count | Domain test, table |
| INV-2, INV-3 | Trade or duel with a tied account; duel ended by absence or removal | Counter unchanged | Domain test, table |
| Daily and weekly | One duel on a day that has "Terminer un duel", in a duels week | Both move | Domain test |
| E65-REQ-07, guarantee | 1 000 capsules drawn from a fixed seed | 3 cards, no Commune, an Épique or better in each | Domain test |
| INV-1 | Collected twice; two at the same instant; unfinished; last week's mission | One capsule at most, then refusals; nothing given | Domain test, concurrency test |
| E65-REQ-07, no season | No published season | Refusal; "Récupérer" still there | Domain test |
| E65-REQ-07, luck | One weekly and two daily mission capsules opened | "1 de mission de la semaine", "2 de mission du jour", each with its average | Domain and component tests |
| E65-REQ-14, 15 | The states of the mockup board, fr and en | Lines, figures, folds and time left ("4 j 11 h") as drawn | Controller tests; hub compared with the mockups at 1440px and 390px |
| E65-REQ-16 | The week's "i"; How it works | Peu commune 70 %, Rare 24 %, Épique 5.88 %, Légendaire 0.12 % and the guarantee | Controller tests |
| E65-REQ-20 | 4 active players, 3 finished, one of them without collecting | 4, 3 and 75 % | Domain test |
| E65-REQ-20, none | No active player; a past day whose list differs from today's | "0" with no share; the missions of that day | Domain test |
| E65-REQ-20, first period | Three days after the release | Three past days and the current one, one week; nothing earlier | Domain test |
| E65-REQ-20, access | Moderator; player; visitor | Page shown; refused; refused | Policy test |

Verify: Tests cross a Monday 00:00 UTC and see the counters restart and the social mission change; two trades with one friend count once; each weekly capsule holds an Épique or better; staff read the figures and a player is refused.

## References

- parent — _bmad-output/initiative-gameble/tickets/epic-personal-missions/epic-personal-missions.md, section Requirements
- spec — _bmad-output/initiative-gameble/spec-gameble/personal-missions.md, sections Missions, Rewards, Hub
- design — https://claude.ai/artifact/QmAyvE6hDdzCpTJ9fwFhcB (desktop hub, phone hub, panel states, bubbles)
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Copy deck (Missions, Mission names, Score detail), Missions panel, State Patterns
- design — _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, Missions panel, Capsule origins; docs/design-system.md
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-87 (progress, completion, figures), AD-88 (`weekly_mission`), AD-90 (weeks), AD-76 (every list a kind joins)

## Notes

- Decision (author, 2026-12-23): "active players" of a period are the game's active members when it ends (now, for the period in progress): a daily capsule collected in the last 30 days.
- Decision (author, 2026-12-23): the figures are a back-office page of their own, "Missions", open to moderators like the Daily Pixel's: the last 30 days and the last 8 weeks, the period in progress included.
- Decision (author, 2026-12-23): the week of the release counts from its Monday, so trades, duels and capsules made before the release that week count.
- Decision (author, 2026-12-23): How it works adds to "Les missions": "Chaque semaine, le <day> à <time>, deux missions plus longues changent à leur tour. Chacune rapporte une capsule de mission de <n> cartes, dont au moins une <Épique> ou mieux." / "Every week, on <day> at <time>, two longer missions change in turn. Each one pays a mission capsule of <n> cards, at least one of them <Epic> or better.", then the missions, both social ones included, and the odds table.
- Note for the builder: the lists of capsule kinds named in story 2's notes take the weekly kind too.
- Note for the release: the fixed Monday of the alternation is the Monday of the release week; set it when the release date is known.
