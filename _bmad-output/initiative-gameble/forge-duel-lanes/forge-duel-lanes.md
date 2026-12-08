# The duel after its first players: a lanes duel, and what the shooting duel can still gain

Recorded 2026-12-07. Nothing here is built and the live duel is unchanged. The figures come from bots on synthetic decks (any ATQ 1-10 and DEF 1-5 pair available); they measure how much choices weigh and how decks balance, not whether a mode is fun.

## Why

Three players of the shooting duel (rules V2) said the same thing in different words: the shot is always "the lowest DEF", the result feels random, and the game could play itself. One of them proposed lanes: place cards on columns, reveal, sum attack and defence.

The real engine agrees (`sims/duel_skill_sim.rb`, 2,000 duels):

- a player who computes its shot beats one who shoots at random 58 %;
- "always the lowest DEF" equals that computed play (49.8 %);
- a 16-rollout planner beats the computed play 55 %;
- same decks and same play replayed: the less likely side still wins 28 %.

## Decided by the author

- The lanes duel is mocked up first; nothing is integrated before the mockups are done.
- The seum is dropped in the lanes duel.
- The lanes duel keeps the feel and the animations of the current duel.
- The queue is shuffled in the lanes duel.
- The mockup opens on the balanced rules below, for the players to try.
- On a phone a duel board scrolls as rarely as possible: the life bars and each player's dashboard are pinned to the top and the bottom, and the centre adapts to the size of the screen. This holds for the lanes duel and for the live duel, which scrolls on the author's phone today (2026-12-08; not looked into here).
- A lane sums up as one figure and one colour: what the player deals there minus what they take, each turn, green when ahead, red when behind.
- Direction, not yet a lock: "we will probably go with the lanes". A change of mode happens once and for all, so the players try the mockup before the live duel is replaced.
- 2026-12-08, on the lanes mockup: cards wear (a card loses the DEF it blocks with, the cards of a lane share a blow, a card at 0 DEF is out for the duel); no life, a score that only goes up, the higher after 4 turns wins, shown as one bar pulled to the leading side; no text on the board that does not help understanding. Balancing is to start from lane games on the market, with bots only as a check afterwards. After playing it the same day: "the model pleases me", and the bot is beatable. Measured with `mockup/versus.mjs` (2,000 duels a case, the mockup's bot and decks): the two decks are of equal strength (bot against itself 52 % and 44 % by deck); spending the whole budget on a different lane each turn beats the bot 63 %, spreading one card a lane wins 34 to 39 %, playing at random 10 %. The bot sees only the board before the player's cards of the turn.
- 2026-12-08, after the sample on production's cards: the beta's price is DEF 1 to 5 at 1, 2, 4, 5 and 6, a deck budget of 95 and turn budgets of 23, 23, 24, 24 ("ok on retient ça"), good enough to ship and to be adjusted from production data once the beta has produced enough. The mockup plays it under its default rules. The same day the author asked for the next steps to be run in a row: the rule written down, then the change proposal, the spec and the tickets.

## The lanes duel

Mockup, playable against a bot: https://claude.ai/artifact/KPkU82gHPfpxmn3P1dAoCd (source in `mockup/`, rules self-check `node mockup/check.mjs`). It has two boards drawn by the same file: the desktop one (`Main.dc.html`) and the phone one (`Phone.dc.html`, which mounts `Main` with the phone layout). The phone board fills the screen it is given: Léa's side is pinned to the top, the player's to the bottom, and the lanes and their cards take the height left; under 726 px of height it scrolls. On the phone the three lanes stay side by side, the cards of a lane overlap with their ATQ and DEF left showing, Léa's hand is a row of thumbnails, there is no journal, the review controls open from a REVUE button, and the sentence moves to the top of the screen while a card is dragged. A DECK button opens a deck editor on both boards: the player picks 8 of the 16 cards of a collection within the budget of 90, each card shows its cost, and one line tells what the turn budget lets the deck do on turn 1 (the pairs of cards that fit together, the cards that fit with no other). The duel then plays with that deck; Léa's deck is fixed.

Since 2026-12-08 the artifact holds a second mockup next to that one, for the author to compare two ways of winning (`Lanes.dc.html` and `PhoneLanes.dc.html`, which mount `Main` with `win="lanes"`). Nothing else changes: same cards, same budget, same placement. There is no life: nothing strikes during the turns, and after turn 4 a lane belongs to the side whose figure is ahead in it (the figure the lane already shows: what it would deal minus what it would take). The side holding more lanes wins, then the larger sum of the three figures, else a draw. The two bars count the lanes held, of 3. The author then chose to keep life (2026-12-08) without playing either: the mockups did not run for him (the duel did not play, no animation). The cause was one line of `Main.dc.html` broken earlier that day (`paintArt` read a single element as a list), which threw on every display; the stub DOM of `smoke.mjs` let it pass and now refuses it.

Wear, asked for by the author after a round table on a player's ideas, is the mockup's default rule set since 2026-12-08 ("Usure" in the review bar; the balanced rules without wear stay selectable). It is the balanced rules plus this: a card loses the DEF it blocks with. The blow a lane blocks is shared between its cards one point at a time, starting with the card nearest the centre, and a card at 0 DEF is out of the duel: it greys, leaves the lane at the end of the turn, frees its place, and no longer strikes or blocks. What a lane cannot block still goes to the player's life. DEF stays worth double; nothing is tuned. About half the cards placed in a duel go out (6.7 of 12.3 before the score replaced life). The author then noticed that striking first decided close duels, and it did: with lanes striking left to right and the duel ending at the first life at 0, 31 % of the duels under wear ended on a turn where both lives would have reached 0, the left-most lethal lane deciding, and in 16 % the winner would have been the other side (18 % and 10 % without wear; bot against bot on the mockup, `node mockup/order.mjs`, which now measures the two older rule sets only). Counting the three lanes together fixed it but left lives below 0, so the author replaced life by a score, which also reads with the signed figure in the middle of a lane: under wear each side starts at 0 and scores what its lanes deal, on a bar that fills, nothing ends the duel before turn 4, and the higher score wins. Measured the same way (`node mockup/lead.mjs`): a final score of 35 at the median and 55 at the ninth decile (the bar holds 60 and 6 % of scores pass it), a gap of 11 at the median, 16 % of duels within 3 points, 2.4 % of draws. Getting ahead early weighs less than before: the side ahead after turn 1 wins 58 % (70 % under the balanced rules without wear), after turn 2 70 % (78 %); the side with fewer cards out after turn 1 wins 73 %. All of this on the mockup's 24 hand-picked cards and its bot.

The two scores then became one bar, at the author's request: it sits in the band between the lanes and the player's hand, leaves its centre towards the side that leads (right and green for the player, left and red for Léa, full at a lead of 30), carries the two scores at its ends, and a blinking stretch shows where the cards placed this turn would take it before Léa's. The two separate bars are gone under these rules. In the same breath the author set a rule for the whole board: remove every text that does not help understanding when the mechanic is logical by itself, because players do not read during a game. Under the wear rules the band therefore shows no sentence any more except an error (budget exceeded, two cards a turn); the sentences are still written for screen readers. The hint under the reveal button, Léa's status and the two rows of ATQ and DEF sums in a lane went the same way later that day: a lane shows its one figure, larger.

Three more requests of the author on the same day, after playing. The bar is made of the segments of the old life bars, 30 a side, one a point of lead: each flashes white as it switches, the bar swells and the screen shakes at a blow, and the two blows of a lane land one after the other; a bar that slid smoothly had no impact. The worn figures and the greying of the cards at 0 DEF show only once the last lane has struck, then the cards leave: figures that changed at the hit of each lane confused. Léa's hand shows ATQ, DEF and cost as large figures under small labels, the title small above. The journal is one line a turn: the cards each side placed as thumbnails and the points each side scored, with no sentence; it no longer says which cards went out.

The two boards of the second mockup (`Lanes.dc.html`, `PhoneLanes.dc.html`) left the artifact and the repository once the author had dropped that way of winning; `Main` still plays it when mounted with `win="lanes"`, and `check.mjs` and `smoke.mjs` still cover it.

The table's fallback if the first lost exchange decides the duel: a card at 0 DEF stays and strikes, it only stops blocking.

Common rules of the two first sets of rules below, as measured on 2026-12-07 (the rules decided since then replace life by a score and add wear: see the paragraphs above and "Decided by the author"): 3 lanes, 4 turns. Both players place cards from a hand of 4 in secret, the cards are revealed together and stay. Each turn every lane deals max(0, its ATQ sum − the facing DEF sum) to the other player. Lanes strike left to right and the first life at 0 ends the duel. At most 3 cards a side in a lane. The opponent's hand is visible. No dice, no seum, no clock in the mockup.

| | First rules | Balanced rules (proposed) |
|---|---|---|
| Cards a turn | exactly 2 | 1 or 2 within the turn budget |
| Turn budget | none | 22, 22, 23, 23 (a card costs ATQ + DEF) |
| Queue | in the deck's order | shuffled |
| DEF | blocks its value | blocks double |
| Life | 60 | 40 |

### Measured (`sims/sim.mjs`)

Players: `greedy` takes the best placement if the other side adds nothing; `reader` plays the mixed strategy of the turn's simultaneous game and sees the other hand.

| | First rules | Balanced rules |
|---|---|---|
| greedy beats random | 96 % | 94 % |
| reader beats greedy | 79 % | 70 % |
| same decks replayed, the less likely side wins | 25 % | 32-35 % |
| KO between style champions | 100 % | about 80 % |
| KO between the best decks found | not measured | about 43 % |

Deck balance. A style is the share of the 90 points put in DEF, seven styles from ATQ 80 DEF 10 to ATQ 50 DEF 40. Each style evolves its best deck against all the others, then the champions meet (`sims/niches.mjs`). A style is competitive when it wins 45 % or more against the equilibrium mix of the seven.

| Rules | Competitive styles of 7 |
|---|---|
| First rules | 2, one style takes the whole mix |
| + turn budget only | 2 |
| + shuffled queue only | 1 |
| + turn budget and shuffle, DEF x1 | 2 |
| + turn budget and DEF x2, no shuffle | 3, with 97-3 matchups |
| all three, DEF x1.5 | 3 |
| all three, DEF x2.5 | 1 (walls) |
| all three, DEF x2, life 60 | 7, 2, 3 on three seeds |
| **all three, DEF x2, life 40** | **6, 5, 5, 6 on four seeds** |

With the first rules the free search (`sims/evolve.mjs`) converges on one deck: its 10/5 cards first, junk last (`10/4 10/5 10/5 7/5 10/5 8/5 2/2 1/1`), 100 % against walls. Two causes: a card placed on turn 1 strikes four times, and the player orders the queue.

With the balanced rules two free searches end with three shapes sharing the top: all attack (eight 10/1), cannons with walls (ATQ 62 DEF 28), attacking walls (ATQ 55 DEF 35). Still losing: eight 8/3 cards (about 25 %), four 10/5 with four weak cards (21-24 %): a 10/5 costs 15 of the turn's 22.

### Tighter deck building, tried on top of the balanced rules

The author found it absurd that a budget allows 10/5 cards in a row and asked for limits that force thought when building.

| Limit | Competitive styles | What happens |
|---|---|---|
| Deck budget 76 or 64 | 1-2 of 7 | walls win |
| No two identical cards | 2 of 5 possible | walls win |
| Rising turn budget (10, 18, 26, 36) | 1-3 of 7 | one deck, with three 10/5 |
| At most 2 cards of the same ATQ, DEF x2 | 1 of 4 possible | walls win |
| At most 2 cards of the same ATQ, DEF x1.75, life 34 | 5, 6, 6 of 7 | every matchup between 36 and 64 % |

The last one caps ATQ 10 cards at two and forbids eight 10/1. Its price: x1.75 gives half points on screen, and the free search drifts to wall decks where the KO falls to 17 %.

### On the real catalogue (2026-12-08, stopped by the author before its end)

The seven-styles measure and the free deck search, run again on the cards of the latest season (`sims/catalogue_export.rb` writes `catalogue_pairs.json`: 498 cards, all 50 ATQ/DEF pairs; `sims/catalogue_runs.mjs` runs a setting over seeds 1 to 10). A collection is drawn from packs and each side builds from its own. The card values are "derived": today's publishing code on the real Steam figures. One-line results of every run are in `sims/out/summaries/`.

| Cards to build from | Competitive styles of 7, DEF x2 | DEF x1.5 | Most one-sided meeting, DEF x2 |
|---|---|---|---|
| Synthetic, as in the table above | 5.1 | 1.6 | 84-16 |
| Every pair of the catalogue, any number of copies | 5.6 | not measured | 71-29 |
| Collection of 300 | 2.3 | 3.4 | 86-14 |
| Collection of 150 | 2.2 | 3.8 | 91-9 |
| Collection of 80 | 2.0 | not measured | 96-4 |
| Collection of 40 | 1.9 | 2.6 | 99-1 |

- With a collection, the balanced rules leave about two styles, the two with the most DEF (75 to 95 % of the mix). DEF x1.5 spreads the mix over the middle styles on collections and narrows it on the synthetic cards: the best multiplier depends on the cards, so it cannot be set on synthetic ones.
- Other rules on a collection of 150: DEF x1 gives 2.6 styles, all attack, every duel a KO in 2.5 turns (2.5 styles at life 60); life 30 with DEF x2 gives 2.9.
- Taking the 10/1, then 10/2, then 9/1 cards out of the catalogue's pairs brings 5.6 styles down to 2.1, 2.2 and 1.8: those cards are what keeps attack decks alive.
- The larger collection wins (free search, DEF x2): 300 cards against 40, 72 % (58 to 84 by seed); 300 against 80, 60 %; 300 against 150, 55 %; 80 against 40, 57 %; equal sizes, 45 to 51 %. With DEF x1.5, 300 against 40 is still 67 %.
- The result moves with the card values. With the values the local rows hold ("stored") a collection of 150 has 4.5 competitive styles instead of 2.2, and one of 40 has 2.0. The local review counts are not Steam's, so the derived values are the ones closer to production; the gap shows how much the verdict depends on the spread of ATQ and DEF.

Not settled, because the runs were stopped:

- Collections of 1,500 and 5,000 cards, the sizes the author says most players have, were not measured.
- "Any number of copies of the pairs of 300 cards" gives 2.4 styles where "every pair, any number of copies" gives 5.6, with nearly the same cards. The first has two sides and the second one pool, so the drop may come from how it is measured and not from the collection; the run that would tell (both sides holding every pair) did not start.
- The free search was run twice and its KO share on the catalogue went from 3 % to 42 % after `evolve.mjs` was changed between the two; which is right is not known. The win shares by collection size come from the second run (the first gave 65 % for 300 against 40).

The author doubts simulations with bots are the way to balance this duel and wants the structure taken from lane games already on the market, the bots at most checking it afterwards.

### The price of a point of DEF under the wear rules (2026-12-08)

The author finds the format good and wants the balance found on the figures of a card (ATQ, DEF, cost), with simulations in small doses, and a setting good enough for a beta that production data will then adjust. Two measures, both on the mockup's own code under its wear rules, both sides its bot. A price is written as what DEF 1, 2, 3, 4 and 5 cost; the budgets follow the price so that a deck of ATQ 63 and DEF 27 costs the deck budget.

**A first look, in four seconds** (`mockup/prices.mjs`, synthetic cards, three hand-made shapes of deck at full budget, 800 duels a pair): today the walls beat strikers and balanced decks two duels in three, at 2 a point the strikers beat the walls nine in ten, and a deck of four cards at the top and four at the bottom loses to everything under every price (2 to 15 %), because two large cards do not fit in one turn. Counting DEF once in play instead of twice gives the duel to the strikers (81 % against the walls). It pointed at 1, 3, 4, 5, 7 as the level price. The next measure does not confirm that: these decks were drawn at random within a shape, and a deck drawn at random loses to a built one nine times in ten.

**On production** (`mockup/sample.mjs`, 24 minutes on 8 processes). `sims/export_production.sh` ran `catalogue_export.rb` read-only in the production container: season 1 holds 12,434 cards, every one of the 50 ATQ/DEF pairs on 163 to 349 cards, and the values stored are the ones today's code derives. 38 players hold cards: the median collection is 2,337 cards, 16 pass 3,000, the largest is 9,873, and only 6 hold between 40 and 299. A collection is exported as the count of its cards by pair, no player named. So nearly every player can build any deck: the collections of 40 to 300 cards measured earlier are not the case to design for.

For each of the 30 collections of 40 cards or more and each price, the range of DEF totals the collection allows at full budget is cut in five bands, from the most ATQ (1) to the most DEF (5); ten decks a band evolve 50 generations, playing decks of every band; the five champions then play each other, 400 duels a pair. A band holds when its champion wins 40 % or more against the best band's.

| DEF 1 to 5 costs | Deck, turns | Bands that hold, of 5 (3,000 cards or more; 300 to 2,999; 40 to 299) | Each band against the best, 1 to 5 (3,000 cards or more) | The best band |
|---|---|---|---|---|
| 1 2 3 4 5 (today) | 90; 22 22 23 23 | 2.7; 2.6; 3.0 | 13, 32, 42, 47, 47 % | 4, then 3 or 5 |
| 1 2 4 5 6 | 95; 23 23 24 24 | 3.5; 2.9; 3.7 | 37, 40, 49, 46, 39 % | 3 |
| 1 3 4 5 6 | 95; 23 23 24 24 | 3.1; 3.0; 3.3 | 28, 41, 43, 44, 48 % | 3 to 5 |
| 1 3 4 5 7 | 101; 25 25 26 26 | 2.0; 2.2; 2.7 | 15, 41, 41, 39, 24 % | 3 |
| 1 3 4 6 7 | 101; 25 25 26 26 | 1.8; 2.0; 2.3 | 17, 33, 41, 32, 23 % | 2 |
| 1 3 5 6 8 | 106; 26 26 27 27 | 2.2; 2.0; 2.2 | 35, 41, 44, 35, 21 % | 2 |
| 2 3 5 6 8 | 106; 26 26 27 27 | 1.8; 2.1; 2.5 | 26, 39, 42, 34, 23 % | 3 |

- Today the pure strikers are dead (13 % against the best deck) and the best deck is on the defensive side.
- 1, 2, 4, 5, 6 is the flattest: every band's champion wins 36 to 49 % against the best, and the best is the middle band. It only raises the price of DEF 3, 4 and 5 by one point. 1, 3, 4, 5, 6 is close behind and keeps the walls stronger. From 1, 3, 4, 5, 7 upwards both ends fall.
- No price makes the five bands equal: two or three stay within 45 % of the best under any of them. The middle of the range is always playable; the price decides whether the ends are.
- Decks drawn at random within a shape say the same (the widest gap between two shapes is 67 % today, 58 % at 1, 2, 4, 5, 6, 60 % at 1, 3, 4, 5, 6, 71 % at 1, 3, 4, 5, 7). When both sides play at random instead, the strikers are the best shape under every price (56 to 76 % on average): attack wins when nobody defends well.
- Building matters more than shape: the best deck found beats a full-budget deck drawn at random 81 to 92 % of the time. Its cards cost 9 to 15 each, with no small card.
- The size of the collection changes little: the six small collections give the same order of prices.
- Under 1, 2, 4, 5, 6 the mean score is 48, a score passes the bar's 60 in a third of the duels, the lead passes 30 in 8 %, and four placed cards in five go out.

With this price in the mockup (its 24 hand-picked cards, a starting deck and a bot deck of 95 each): the bot against itself wins 46 % with the starting deck and 54 % with the bot's, the whole budget on a different lane each turn beats the bot 58 to 67 %, spreading wins 24 to 43 %, playing at random 8 to 10 % (`mockup/versus.mjs`, 2,000 duels a case).

Not settled by this: one pass only (13, 11 and 6 collections a line, so a difference of 0.3 band is noise); a bot on both sides, whose look ahead does not count wear; a short search (ten decks a band, 50 generations). An interrupted run of the same on the local season (`sims/out/beta-sample/local.jsonl`, 5 or 6 runs a line) gives the same order.

## The shooting duel

A port of rules V2 (`sims/shoot.mjs`; `one-step` computes one shot, `planner` plays every option out 24 times).

### Variants

| Variant | one-step beats random | planner beats one-step | less likely side wins |
|---|---|---|---|
| Current duel | 62 % | 57 % | 40 % |
| Walls cover the whole front row | 56 % | 58 % | 42 % |
| The defender picks the target | 60 % | 54 % | 40 % |
| Double riposte | 59 % | 59 % | 40 % |
| Forced shot (less chance, double damage) | 72 % | 54 % | 38 % |
| A card that hits shoots again later | 72 % | 55 % | 39 % |
| A miss deals half the damage | 66 % | 61 % | 40 % |
| A miss deals the damage, the target survives and ripostes | 77 % | 65 % | 37 % |
| Aim tokens (2 a duel, +20 points) | 69 % | 56 % | 39 % |
| Each shot either destroys the card or wounds the player | 59 % | 74 % | 36 % |
| Same, a missed wounding shot still wounds | 86 % | 76 % | 20 % |

Only "destroy or wound" adds choice, and it fails elsewhere: all-attack decks fall to 0.5-14.5 % against the best style, and with equal decks the first shooter wins 81-95 % in the version where a missed wounding shot still wounds. "A miss deals the damage" closes the deck meta too (all attack 6.5 %).

### Deck balance today

On the real engine (`sims/recipes_sim.rb`, 1,500 duels a pair), the game-made decks:

- "stars" (ATQ 77 DEF 12) beats "cults" (ATQ 50 DEF 40) 11 %;
- "stars" beats "balanced" (ATQ 62 DEF 27) 26 %;
- "cults" beats "balanced" 63 %.

DEF is too cheap. With a DEF point priced at 2 budget points (budget 120), every style lands between 37 and 50 % against the best on two seeds, and no matchup passes 68-32. The duel itself plays the same (planner beats one-step 60 %, luck 42 %).

### First shooter

Same deck on both sides, two planners (`sims/mirror.mjs`): the first shooter wins 78 % with an all-attack deck, 60 % with a mixed one, 51 % with walls. Over random decks it averages 51 %, which hides it. A life gap does not fix it: with all attack the first shooter still wins 78 % at 19 life against 22, then 15 % at 17 against 22. Pricing DEF at 2 makes attack decks playable and so makes this visible.

An all-attack deck that shoots first without thinking (`sims/rush.mjs`) beats the same deck 81 %, and loses to decks built on DEF 5 (13-36 %).

## Rejected

- Lanes resolved only at the end of the 4 turns: about 70 % draws.
- Lanes with cards that strike only once: one top-heavy deck.
- Lanes with a convex card cost: three decks share the top, all of the same shape.
- Lanes with DEF 1-10 at full price: one style.
- Every shooting variant above except the DEF price.

## Open

- Decided since 2026-12-08: the turn budget (23, 23, 24, 24), DEF doubled in play and the price of a card. Life is gone (a score).
- "At most 2 cards of the same ATQ" is not in the mockup and not recommended while it needs x1.75.
- The balance of the balanced rules, without wear, does not hold on collections of 40 to 300 cards drawn from the local season (see "On the real catalogue"). Production's collections are far larger and were measured under the wear rules (see "The price of a point of DEF").
- Two ways of winning were mocked up for the author to choose, life or two lanes of three after the last turn; the author chose neither, but a score. In the second, against random play, 5 % of duels are draws, 40 % are decided by the total gap and not by the lanes, and 71 % end with a lane nobody holds.
- Missing from the mockup: the clock, the full end screen (stake, capsule).
- Under the wear rules the duel has no KO any more, so no high point at its end: not looked at. On a phone the room of the two bars went to the lanes; on desktop two empty strips of 32px remain where they were.
- If the shooting duel stays: replace the "stars" game-made deck, then price DEF at 2 points, knowing it exposes the first shooter. Saved decks would need a migration to the 120 budget; not studied.
- No shooting variant gives choice, an open deck meta and a neutral first shooter together. The lanes duel has no first player.

## Running the simulations

From `sims/`, with Node:

- `node skill.mjs shuffle=true energy=22,22,23,23 defMul=2 life=40`: how much lane play weighs.
- `node niches.mjs 30 shuffle=true energy=22,22,23,23 defMul=2 life=40`: the seven styles (`SEED=n` changes the seed; `GAME=shoot` runs the shooting duel, its variants as `s.split=true`).
- `node evolve.mjs 30 ...`: the free deck search.
- `node ../mockup/prices.mjs` (optional: the path to `Main.dc.html`, then the duels a pair, 400 by default): the price of a point of DEF under the mockup's wear rules. `node ../mockup/versus.mjs`: simple ways of playing against the mockup's bot.
- `./export_production.sh` then `node ../mockup/sample.mjs 24 8` and `node ../mockup/sample.mjs report`: the read-only export of production's cards and collections (`production_pairs.json`), the 24-minute sample on them, and its tables (`out/beta-sample/production.jsonl`). `SAMPLE=local` before the two last runs them on the local season.
- `node catalogue_runs.mjs niches owned150,owned300 30 shuffle=true energy=22,22,23,23 defMul=1.5 life=40`: either of the two above on the real catalogue, seeds 1 to 10, ten processes at once (the settings are listed at the top of the file); 10 to 20 minutes for two settings on 12 cores.
- `node shoot_skill.mjs split=true wgraze=1`: a shooting variant; `r.defCost=2 r.budget=120` prices DEF at 2.
- `node legal_check.mjs`, `node shoot_check.mjs`: self-checks.

The two Ruby files run on the real engine: `bin/rails runner _bmad-output/initiative-gameble/forge-duel-lanes/sims/recipes_sim.rb 1500`.
