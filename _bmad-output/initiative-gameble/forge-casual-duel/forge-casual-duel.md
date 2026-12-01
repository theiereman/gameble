---
title: Casual duel redesign — forged idea
date: 2026-12-01
status: hardened, input for bmad-spec
source: ../brainstorm-casual-duel/brainstorm-casual-duel.md, .memlog.md and the simulation scripts in this folder
---

# Casual duel — forged idea

Replaces the Top Trump duel of `spec-gameble/duel-rules.md`. Where it differs from the brainstorm, this file holds.

## Game

- Deck of 8 cards in an ordered queue, hand of 4 refilled from the head of the queue. A player sees their own queue; the opponent's stays hidden, only its count shows. No random draw.
- ATQ 1–10 is the decile of the edition's review count in its season catalog; DEF 1–10 the decile of its % positive. Frozen per edition, printed with the raw Steam figures ("1 644 avis · 86 % positives"). An edition without a review count cannot enter a deck.
- A turn: the shooter drags a hand card onto one of the opponent's first 3 hand cards (front row; the 4th waits behind). Before the shot: chance ATQ/(ATQ+DEF), life damage, K.-O. badge. A hit destroys the target and its overflow max(0, ATQ−DEF) hits life; a miss leaves the target. The shooter's card is spent either way. The roll is honest and the only chance in a duel.
- A player with no card left is exposed: every shot hits life for its full ATQ. When both are out of cards with no KO, the higher life wins; equal life is a draw (2–3 %) and stakes go back.
- Life 11 or 12, set by the spec; the first shooter starts with 1 more (with shields-first decks the second shooter otherwise leads).
- Budget: a card costs ATQ+DEF; a deck's total is capped so a veteran's 8 best cards do not fit.
- No energy gauge, no comeback gauge.

## Targets (simulation, `study.py` and `order_sim.py`, 96,000 duels per matchup)

- The queue order is the main skill lever. With shields-first decks on both sides, a planning player beats an instinct player (always the highest shown chance) about 60 % by shot choice, 66 % by picking an order rule per deck, 71 % by tuning each deck's order. Shields first against a random order wins 75–77 %, hence the default order.
- Equal players about 50 %; first shooter 49–51 %; a 150-card newcomer about 40 % against a veteran at equal skill (budget target).
- Instinct play: KO 69–75 %, 8–9 shots. Between planners: KO 54–60 %, 10–11 shots, accepted.
- A KO shot always has over 50 % chance (overflow needs ATQ > DEF). The miracle is a long shot that takes down the opponent's best card.

## Doors

- Duels between friends only, staked or not.
- Two tempos, same rules. Live: 8 s per shot and staging of 3 s at most, so the 16-shot worst case fits 3 minutes; on timeout the game shoots as instinct play. Deferred: the beta's rules unchanged (1–3 days per move, challenge open 48 h, bell, push, reminder); the staging replays when a move is opened.
- Entry: the DUELS tab (kept), Défier on a friend's profile, DUEL on a received trade proposal (double-or-nothing).
- No ranked ladder: parked until the population allows. Each friendship shows its head-to-head ("Toi 7 – 4 Léo") beside the seum gauge.

## Stakes

- Optional; cards only, never PiCoins. Any pot both players accept, however lopsided: both stakes side by side with rarity, Prix moyen and both decks' strength before accepting. Refusal is free and silent; no cap, no cooldown. A staked card is locked for the duel. Alts tied by the back-office cannot stake against each other; protected cards are never stakeable.
- Seum: a visible handicap per friendship. One notch per staked loss to that friend, full at 3, spent whole on one shot for +20 points of chance, shown to the friend before they accept.

## Decks

- Up to 5 named decks of 8, a game at most once per deck. The game creates 3 from the collection: Les stars, Les cultes, L'équilibré, ordered shields first (highest DEF at the head of the queue) and refreshed at each challenge until edited. Any deck is editable one swap or move at a time; a new deck starts as a copy, never empty. The alpha's 12-card decks are retired.
- A deck never blocks a copy: it is frozen as a copy when a duel starts. A card that leaves the collection is replaced by the best card that fits the budget, and the player is told.

## Rewards and practice

- Duel capsule for the first win of the UTC day, any duel, unless the game played one of the winner's moves. Collusion between friends is accepted (one per day).
- Duel achievements and the Duelliste back redefined; Plus beau coup, Victoire à 1 PV and long shots under 30 % feed Le Chattomètre. No PiCoin minted.
- Practice: one strong bot (the simulations' planner) on a budget deck ordered by the best rule for it (about 66 %), never reads the hidden queue, no timer, counts for nothing.

## Spec housekeeping

- Rewrite `duel-rules.md`; fold the beta work (`df1b138d`) into the duel capabilities. Lift "duels move nothing between players", the card-stake exclusion and "No stake in PiCoins or cards, ever". Alpha history stays under its rules version. The tag becomes BETA.

## Rejected

- Parry loop (the defender picks the blocker): no more skill than the front row, the KO collapses, first attacker 41–43 %.
- Targets that survive a hit: the instinct move becomes optimal.
- A 1 % shot that one-shots from full life: impossible under overflow.
- DEF from the Steam label (54 % share one label); ATQ on a log scale (two thirds of cards at 1–2).
- Front row of 2 (fewer choices, planner 63 %) or 4 (an easy target always exists: planner 58 %, first shooter 55 %).
- A life bonus for the second shooter: with shields-first decks the second shooter already leads (first 41–47 %).
- Energy gauge; equal-rarity stakes; a couch QR open to non-friends; a ranked ladder now; two bot levels; duels as a sub-tab of ÉCHANGES; deck copy blocks.

## Still weak

- Accepted and measured after launch: a grey market selling cards for cash (as with trades), capsule collusion between friends (capsules per friend pair), newcomers against the strong bot (their win rate; tune the bot, no second level).
- The planner's weights were tuned on random orders; the figures may still move a little.
