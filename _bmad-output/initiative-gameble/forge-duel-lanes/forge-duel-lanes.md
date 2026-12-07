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
- Direction, not yet a lock: "we will probably go with the lanes". A change of mode happens once and for all, so the players try the mockup before the live duel is replaced.

## The lanes duel

Mockup, playable against a bot: https://claude.ai/artifact/KPkU82gHPfpxmn3P1dAoCd (source in `mockup/`, rules self-check `node mockup/check.mjs`).

Common rules: 3 lanes, 4 turns. Both players place cards from a hand of 4 in secret, the cards are revealed together and stay. Each turn every lane deals max(0, its ATQ sum − the facing DEF sum) to the other player. Lanes strike left to right and the first life at 0 ends the duel. At most 3 cards a side in a lane. The opponent's hand is visible. No dice, no seum, no clock in the mockup.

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

- The turn budget, DEF x2 and life 40 of the lanes duel are proposed, not decided.
- "At most 2 cards of the same ATQ" is not in the mockup and not recommended while it needs x1.75.
- The balance holds on one setting and a few seeds. Measure it again on the production catalogue before building: a real collection does not hold every pair.
- Missing from the mockup: the phone layout, the clock, the full end screen (stake, capsule), the deck editor with the turn cost.
- If the shooting duel stays: replace the "stars" game-made deck, then price DEF at 2 points, knowing it exposes the first shooter. Saved decks would need a migration to the 120 budget; not studied.
- No shooting variant gives choice, an open deck meta and a neutral first shooter together. The lanes duel has no first player.

## Running the simulations

From `sims/`, with Node:

- `node skill.mjs shuffle=true energy=22,22,23,23 defMul=2 life=40`: how much lane play weighs.
- `node niches.mjs 30 shuffle=true energy=22,22,23,23 defMul=2 life=40`: the seven styles (`SEED=n` changes the seed; `GAME=shoot` runs the shooting duel, its variants as `s.split=true`).
- `node evolve.mjs 30 ...`: the free deck search.
- `node shoot_skill.mjs split=true wgraze=1`: a shooting variant; `r.defCost=2 r.budget=120` prices DEF at 2.
- `node legal_check.mjs`, `node shoot_check.mjs`: self-checks.

The two Ruby files run on the real engine: `bin/rails runner _bmad-output/initiative-gameble/forge-duel-lanes/sims/recipes_sim.rb 1500`.
