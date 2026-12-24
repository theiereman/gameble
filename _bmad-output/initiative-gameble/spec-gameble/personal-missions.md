# Personal missions (CAP-61)

These are the rules of the daily and weekly missions, taken from `../forge-personal-missions/forge-personal-missions.md` (hardened on 2026-12-23) and from the mockups the author validated the same day (https://claude.ai/artifact/QmAyvE6hDdzCpTJ9fwFhcB), which are the source for the screens.

## Missions

- The missions are the same for every player; the counters are each player's own. Any action the game offers can be a mission: a player who does not want one skips it.
- **Three daily missions**, kept easy, new at midnight UTC like the daily capsule (CAP-16).
- The three are taken from the list below in a shuffled order: none comes back before the whole list has been used (author, 2026-12-23), and none comes twice on the same day. Some days therefore have no capsule mission.

| Daily mission | Target | Counts |
|---|---:|---|
| Open capsules | 20 | standard capsules only |
| Make a trade | 1 | a trade accepted that day, for both players |
| Finish a duel | 1 | a duel against a player, live or deferred |
| Entrust cards | 5 | copies entrusted, in one or several goes, the wanted table included |
| Put a card up for sale | 1 | a sale opened, the wanted table included |
| Play the Daily Pixel | 1 | the player's game of the day ended, found or not |
| Finish a practice duel | 1 | a duel against the bot |

- **Two weekly missions**, from Monday 00:00 UTC, a little hard, to reward the most active players:

| Weekly mission | Target | Counts |
|---|---:|---|
| Solo, every week | 350 | standard capsules opened |
| Social, one week in two | 3 | different friends traded with |
| Social, the other week | 5 | duels against players |

- **For every mission, daily or weekly** (author, 2026-12-23):
  - a trade or a duel with an account tied to the player's counts for nothing;
  - a duel counts only when played to its end: one ended by absence, by leaving a practice duel or by a removed account does not.
- **Also settled** (author, 2026-12-23): the first social week is the trades; a squadmate counts as a friend (CAP-55); several duels against the same player all count.
- An action counts on the day and in the week it happens: a deferred duel when it ends, a trade when it is accepted.

## Rewards

- Each mission pays on its own; there is no set to finish.
- A daily mission pays one **mission capsule**, always one: 3 cards, each Peu commune 80 %, Rare 18 %, Épique 1.9 %, Légendaire 0.1 %, no Commune.
- A weekly mission pays one capsule of 3 cards with at least one Épique or better, drawn like the war capsule (`squad-wars.md`).
- Both odds are published like the others, on How it works and in the "i" of each section.
- **Collecting:** a finished mission shows a short notice wherever the player is, "Mission accomplie" and the mission. One click on the hub collects its capsule, mission by mission, into the special reserve (CAP-4).
- **Not collected:** at the change, the capsule waits 14 days, counted from that change (author, 2026-12-23), in a single line at the top of the panel, "2 capsules en attente", and one click collects them all.
- An unfinished mission goes at the change with no failure message.

## Hub

- One Missions panel replaces the daily capsule's panel. It comes first in the right column, and first on a phone. The weekly quota and the Daily Pixel keep panels of their own.
- Two sections, "Missions du jour" and "Missions de la semaine", each with an "i" for its odds and the time left.
- The daily section's first line is the daily capsule, with its button; its rules and odds do not change.
- One line per mission: its name and its figure ("12 / 20"), replaced by "Récupérer" when it is finished. No gauge.
- A section whose capsules are all collected folds to one line, like the hub's finished panels.
- The mission capsule is lime, the colour the special reserve already uses. The weekly missions' capsule has the same name and look; only its odds differ (author, 2026-12-23).

## Names

- "Missions du jour", "Missions de la semaine" and "capsule de mission" are the player's own.
- The community goal (CAP-12) becomes "Quota de la semaine" and its reward "capsule de quota", in interface text only; code and stored data keep their names.

## Known limits

- Supply was estimated, not simulated (`market-economy.md`).
- The capsule targets rest on one ranking, the week of 2026-12-21: 19 players, median 159 opened, 11 on pace for 350. The completion rates are read after a few weeks.
- Putting a card up for sale needs a Rare or better and costs a stamp.
- 350 capsules a week leaves casual players out of the solo Épique; accepted.

## Rejected

- **One capsule for finishing the day's set**, and a hard daily mission paying two capsules.
- **Daily missions at the daily bonus odds or at the weekly goal's reward odds:** three a day are worth 36 standard capsules in Légendaires, or 16 in Épiques.
- **Three weekly missions, or one alone:** up to five guaranteed Épiques a week, or all or nothing.
- **A gauge under each mission, and a pink mission capsule.**
- **Missions drawn per player:** a draw and a store each, then a reroll button.
- **Buying a card from the Brotherhood as a mission:** it turns PiCoins into a capsule.
- **Trading with 10 people:** production had about 5 friends a player on 2026-11-19.
- **PiCoins as a reward:** only entrusting creates them.
