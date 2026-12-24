---
idea: "Personal daily and weekly missions: per-player counters over what the player already does, each completed one paying a capsule"
goal: "Make it better: settle every open branch into a decision Sofia can slice, starting with the reward"
status: hardened
---

## Locked

Author's rulings are marked (author); the rest was proposed in the session and accepted.

**Missions**
- Personal counters, the same missions for every player. Any action the game offers can be a mission; a player who does not want one skips it, so none has to suit everyone (author).
- **Three daily missions**, new at midnight UTC like the daily bonus, kept easy, social ones included (author).
- Daily list to start with: open 20 capsules, make a trade, finish a duel, entrust 5 cards, put a card up for sale, play the Daily Pixel (finding the game is not required), finish a practice duel.
- **Two weekly missions**, from Monday 00:00 UTC, a little hard, to reward the most active players (author):
  - Solo: open 350 capsules, about 50 a day.
  - Social, alternating week by week: trade with 3 different friends, or finish 5 duels against real players, played to the end. An account tied to the player's counts for nothing.
- Capsule missions count standard capsules only.

**Reward**
- Every completed mission pays on its own; there is no set to finish (author).
- Daily mission: one **mission capsule**, always one whatever the mission (author). A new kind: 3 cards, each Peu commune 80 %, Rare 18 %, Épique 1.9 %, Légendaire 0.1 %, no Commune. Its odds are published like the others.
- Weekly mission: one capsule of 3 cards with at least one Épique or better, drawn like the war capsule.
- A finished mission shows a short notice wherever the player is and is claimed by one click on the hub, mission by mission; the capsule joins the special reserve. Unclaimed, it waits 14 days in a single line at the top of the panel, "2 capsules en attente", and one click claims them all. An unfinished mission goes at the change with no failure message.

**Names** (interface text only; code and stored data of the community goal keep their names)
- The community goal becomes "Quota de la semaine" and its reward "capsule de quota" (author).
- "Missions du jour", "Missions de la semaine" and "capsule de mission" are the player's own.

**Hub**
- One "Missions" panel replaces the daily capsule's panel. The daily capsule is its first line, with its button; its rules and odds do not change. The quota and the Daily Pixel keep panels of their own.
- Once its game is found, the Daily Pixel panel drops "dans vos capsules spéciales" so the squares and "Capsule Pixel gagnée" sit on one line and the panel gets shorter (author).
- The Missions panel is a list, one line per mission with its figure and no gauge. It comes first in the right column, and first on a phone (author, 2026-12-23 mockup review).
- The mission capsule is lime, the colour the special reserve already uses (author, 2026-12-23 mockup review).
- A section whose capsules are all collected folds to one line, like the hub's finished panels.
- Mockups validated by the author on 2026-12-23, the source for the screens: https://claude.ai/artifact/QmAyvE6hDdzCpTJ9fwFhcB

**Spec lines this changes**
- `achievements.md`, "no quest system": stays, for achievements only. Achievements still never pay; missions do.
- The duel capsule as the only minted reward of duels: an exception for missions.
- "Mission hebdo" as the community goal's player-facing word.

## Rejected

- One capsule for finishing the day's set: each mission pays (author).
- Daily missions at the daily bonus odds: 3 a day are worth 36 standard capsules in Légendaires and make the bonus ordinary.
- Daily missions at the community reward odds: 3 a day are worth 16 standard capsules in Épiques.
- A hard daily mission paying two capsules (author).
- Three weekly missions: up to five guaranteed Épiques a week with the quota and the war. One alone: all or nothing.
- A gauge under each mission, and a pink mission capsule (author, 2026-12-23 mockup review).
- Missions drawn per player: a draw and a store each, then a reroll button.
- "Buy a card from the Brotherhood" as a mission (author); it also turned PiCoins into a capsule.
- "Trade with 10 people": production had about 5 friends a player on 2026-11-19.
- PiCoins as a reward: only entrusting creates them.

## Weak points

- Supply was estimated, not simulated: finishing everything adds about 22 % more Épiques for a median player.
- The capsule targets rest on one ranking, the week of 2026-12-21 (19 players, median 159 opened, assumed read on the Wednesday): 11 of 19 on pace for 350. Read the completion rates after a few weeks.
- "Put a card up for sale" needs a Rare or better and costs a stamp.
- 350 capsules a week leaves casual players out of the solo Épique; accepted.
