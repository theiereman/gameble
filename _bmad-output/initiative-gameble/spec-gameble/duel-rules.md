# Duel rules

Rules of the duel (CAP-39 to CAP-43, CAP-50 to CAP-54). Source: `../forge-casual-duel/forge-casual-duel.md` (author, 2026-12-01), which replaced the Top Trump rules of release 1.4's alpha. Alpha duels keep their history under their rules version. Simulations: `../forge-casual-duel/` (`study.py`, `order_sim.py` and their outputs).

## Cards

- Every card has **ATQ** and **DEF**, each 1 to 10. ATQ is the decile of the edition's Steam review count in its season catalog; DEF is the decile of its Steam % positive. Equal values share the decile of their middle rank.
- They are computed when a season is published and frozen for the edition, and are shown with the raw figures ("1 644 avis · 86 % positives"). ATQ 10 is the top tenth (about 15,800 reviews and up in season 1, every Rare and above).
- An edition without a review count has no ATQ and cannot enter a deck.
- Why deciles: on 2026-12-01 the season catalog (12,434 cards, all over 500 reviews) put half the cards under one Steam label ("Very positive") and two thirds at ATQ 1-2 on a log scale; deciles spread both numbers over every collection.

## Decks

- A deck is 8 cards the player owns, in an ordered queue; a game appears at most once in it. Its total cost, a card costing ATQ + DEF, stays within the budget, set so a veteran's 8 best cards do not fit. The budget value comes from simulation, targeting a 150-card newcomer winning about 40 % against a veteran at equal skill.
- The game creates three decks from the collection, in the three free slots: **Les stars** (attack), **Les cultes** (defence) and **L'équilibré**, each ordered shields first (highest DEF at the head of the queue). It rebuilds them when a challenge starts, until the player edits them. Like any deck they can be renamed, edited and deleted.
- Up to 5 named decks; decks 4 and 5 are bought (CAP-49). A new deck starts from one of the three game recipes or a copy of an existing deck, never empty.
- A deck is edited one change at a time: swap a card for one that keeps the deck within budget, or move a card in the queue.
- A deck never blocks a copy: the trade, sale and entrust screens and the market tag a card in a deck and name its decks, so the player sees it will change a deck before trading it, without taking it out first. A card that leaves the collection is replaced in its deck by the player's best card that fits the budget, and the player is told at their next challenge.
- Shields first is the default order because order is the strongest skill lever: against a random order a shields-first deck wins 75-77 % (`order_sim.py`); given to everyone, the order becomes a step of skill rather than a hidden trick.

## Starting a duel

- Duels are between friends only; a private player cannot duel (CAP-8).
- **Live:** a player challenges an online friend with one of their decks; the friend has 60 seconds to accept with a deck of theirs, or refuses. One live duel in progress at a time, beside any number of deferred duels. Two friends in the same room duel live.
- **Deferred:** a player challenges a friend, online or not, choosing 1, 2 or 3 days per move. Unless the friend accepts with a deck and the first shot is made within 48 hours, the challenge is cancelled with no result or reward.
- A challenge may carry a stake (Stakes, below). Both decks are frozen as copies when the duel starts.

## A duel

- The first shooter is drawn at random. The second shooter starts with 11 life, the first with 12.
- Each player draws a hand of 4 from the head of their queue. The hand keeps queue order: its first 3 cards are the **front row**, the 4th waits behind. A player sees their own queue; of the opponent's they see only the count. No draw is random.
- **A turn is one shot.** The shooter drags one of their hand cards onto one of the opponent's front cards. Before the shot the target shows the hit chance, ATQ / (ATQ + DEF), the life damage, max(0, ATQ − DEF), and a K.-O. badge when the damage would end the duel.
- A hit destroys the target and its damage hits the opponent's life. A miss leaves the target. Either way the shooter's card is spent.
- A card leaving a hand lets the cards behind move up; the next queue card enters behind. The shooter's hand refills at the end of the turn, the target's at once.
- **Exposed:** a player with no card left in hand or queue is exposed: each shot at them hits life for the shooter's full ATQ, at 100 %. A player with no card in hand skips their turn.
- The duel ends at 0 life (KO). When both players have no card left, the higher life wins; equal life is a draw.
- **The hit roll is the only chance in a duel, and it is honest:** the chance shown is the true chance, with no bounds, smoothing or help. On a 1-10 scale it runs from 9 % to 91 %.
- A KO shot always has more than 50 % chance (overflow needs ATQ above DEF) or hits an exposed player; the long-shot miracle is taking down the opponent's best card.
- Card values, decks and seum are frozen at the duel's start; a trade, sale or deck edit never changes a duel in progress.

Checked by simulation on 2026-12-01 (96,000 duels per matchup, budget decks shields first): a planning player beats an instinct player (who always takes the highest shown chance) about 60 % by shot choice, 66 % by picking an order rule per deck and 71 % by tuning each deck's order; equal players about 50 %; the first shooter 49 %; KO 69 % in instinct play and 54 % between planners, for 8.6 and 10.7 shots; draws 2-3 %. These figures come from decks of average random cards. On real collections, decks built at their best polarise into walls (ATQ 1, DEF 10) and cannons (ATQ 10, DEF 1), and the same planner, retuned, beats instinct only 50–58 % (`budget_sim.py`, 2026-12-01): open in the spec. Rejected on the evidence above: the defender picking the blocker (KO collapses, first attacker 41-43 %), targets that survive a hit (the instinct shot is always best), a front row of 2 or 4, an energy gauge, a life bonus for the second shooter.

## Time and absence

- Live: 8 seconds per shot; impact staging lasts 3 seconds at most, so the longest duel (16 shots) fits 3 minutes.
- On timeout the game plays the instinct shot: the highest chance, then the most damage, then the shooter card and the target nearest the front.
- A disconnected live player has 60 seconds to return while the duel waits; then the game plays each of their shots as on timeout until they return. No duel is won by forfeit.
- Deferred: past a move's deadline the game plays it as on a live timeout. The player is told it is their turn by the bell and a push notification, and reminded once when 2 hours remain. Opening the duel first plays out the friend's last shot.
- A banned or deleted player's duel in progress finishes by automatic play; a stake goes to the winner as in any duel.

## Stakes (CAP-53)

- A stake is optional. A challenge may carry one, composed like a trade proposal (CAP-11): the challenger picks both sides, up to 4 different cards per side, at least one card on each side, cards only, never PiCoins. Any pot both players accept is allowed, however lopsided.
- Before accepting, both players see the two stakes side by side with each card's rarity and Prix moyen, and both decks' ATQ and DEF.
- Both players accept explicitly; refusal is free and silent. There is no daily cap and no cooldown.
- The challenger's staked copies are reserved when the challenge is sent, the friend's when they accept, as trade offers are reserved; a staked copy is a free copy and stays locked until the duel ends.
- The winner takes the pot, with the capsule-opening burst. A draw returns each stake. A staked duel pays no stamp or commission.
- **Double-or-nothing:** a player who receives a trade proposal can press DUEL instead of accepting or declining. This challenges the proposer with the trade's two sides as the pot: the receiver who wins takes the proposer's side and keeps their own; the receiver who loses gives their own side. The proposer accepts or refuses; refused, the trade proposal stays open; the trade closes when the duel starts.
- Accounts the back-office ties together cannot stake against each other.

## Seum (CAP-54)

- Per friendship, each player has a seum gauge against the other: one notch per staked duel lost to that friend, full at 3.
- A full gauge is spent whole on one shot in any duel against that friend, adding 20 points to its hit chance, never above 100 %. Notches stay until spent, or until the player wins a staked duel against that friend, which empties the gauge.
- The friend sees the gauge when challenged, before accepting.
- A full reversal was rejected as too strong; a visible handicap is accepted because everybody sees it.

## Reward and record

- A player's first win of the UTC day gives a duel capsule (3 cards at the daily bonus odds, CAP-16), whatever the duel, staked or not, live or deferred, only if the game played none of the winner's moves; practice never gives one. The day is the UTC day the duel ends. Two friends trading wins earn one capsule each a day; accepted, and watched (CAP-51).
- Duel achievements and the Duelliste back (`achievements.md`) read finished duels under these rules; alpha duels never count.
- The player's Duels screen and public profile show wins, losses and draws against players under the rules in force. Each friendship shows its head-to-head ("Toi 7 – 4 Léo") on the friend's profile and when challenging, beside the seum gauge. Practice never counts.
- Hits under 30 % that land feed Le Chattomètre; the profile shows the player's Plus beau coup (the lowest-odds hit they landed) and their wins at 1 life (Victoire à 1 PV).
- Every change to these rules raises the rules version stored on each duel (CAP-51).
- Decks, duel history and stakes are in the player's export (CAP-14) and deleted with the account; an opponent's history then reads "anonyme".

## Practice duel (CAP-50)

- Against one bot, under the rules above, with no timer; it counts for nothing.
- The bot plays as the planning player of the simulations: it reads the board and both front rows, never the player's queue. Its deck is drawn from the current catalog within the budget and ordered by the best order rule for that deck (about 66 % against an instinct player).

## Later

- **Ranked duels (CAP-43):** parked until the player count can fill a queue. They would run on these rules, among non-friends; seum may then feed matchmaking.
