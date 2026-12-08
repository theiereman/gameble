# Duel rules

Rules of the duel (CAP-39 to CAP-43, CAP-50 to CAP-54). Sources: `../forge-casual-duel/forge-casual-duel.md` (author, 2026-12-01), which replaced the Top Trump rules of release 1.4's alpha, and `../forge-duel-depth/forge-duel-depth.md` (author, 2026-12-01), which added the riposte and set the budget and life on real collections. Alpha duels keep their history under their rules version. Simulations: `../forge-casual-duel/` and `../forge-duel-depth/` (scripts and their outputs).

## Cards

- Every card has **ATQ** 1 to 10 and **DEF** 1 to 5. ATQ is the decile of the edition's Steam review count in its season catalog; DEF is the decile of its Steam % positive, halved and rounded up. Equal values share the decile of their middle rank.
- Why DEF stops at 5: with DEF 1-10 every deck opened on three DEF-10 walls; the first 6 shots hit 41 % and 61 % of hits cost no life, and the author found the duel nearly impossible to hit in the prototype (2026-12-02). With DEF 1-5 the first 6 shots hit 61 % and 88 % of hits cost life.
- They are computed when a season is published and frozen for the edition, and are shown with the raw figures ("1 644 avis · 86 % positives"). ATQ 10 is the top tenth (about 15,800 reviews and up in season 1, every Rare and above).
- An edition without a review count has no ATQ and cannot enter a deck.
- Why deciles: on 2026-12-01 the season catalog (12,434 cards, all over 500 reviews) put half the cards under one Steam label ("Very positive") and two thirds at ATQ 1-2 on a log scale; deciles spread both numbers over every collection.

## Decks

- A deck is 8 cards the player owns, in an ordered queue; a game appears at most once in it. Its total cost, a card costing ATQ + DEF, stays within the budget of **90**, so a veteran's 8 best cards do not fit. A collection brings choice (which cards, which order, what to stake), not strength: a 150-card newcomer wins about 50 % against a veteran at equal skill, and a veteran's edge is skill.
- The game creates three decks from the collection, in the three free slots: **Les stars** (attack), **Les cultes** (defence) and **L'équilibré**, each ordered shields first (highest DEF at the head of the queue). It rebuilds them when a challenge starts, until the player edits them. Like any deck they can be renamed, edited and deleted.
- Up to 5 named decks; decks 4 and 5 are bought (CAP-49). A new deck starts from one of the three game recipes or a copy of an existing deck, never empty.
- A deck is edited one change at a time: swap a card for one that keeps the deck within budget, or move a card in the queue.
- A deck never blocks a copy: the trade, sale and entrust screens and the market tag a card in a deck and name its decks, so the player sees it will change a deck before trading it, without taking it out first. A card that leaves the collection leaves its edited decks: when the player still owns another edition of that game, it takes the card's place if the deck stays within budget; otherwise the deck has an empty place and cannot duel until the player fills it (author, 2026-12-02). A game deck the player has not edited is rebuilt at the next challenge.
- Shields first is the default order: a high-DEF card that shoots and misses takes little riposte, and shields first beats strongest first (highest ATQ + DEF at the head) 51-53 %. Order weighs only 2-3 points; the skill lives in the shot (measured with DEF 1-10).

## Starting a duel

- Duels are between friends only, except war duels between two opposing squads during their war, which carry no stake between non-friends (`squad-wars.md`, CAP-56); a private player cannot duel (CAP-8).
- **Live:** a player challenges an online friend with one of their decks; the friend has 60 seconds to accept with a deck of theirs, or refuses. One live duel in progress at a time, beside any number of deferred duels. Two friends in the same room duel live.
- **Deferred:** a player challenges a friend, online or not, choosing 1, 2 or 3 days per move. Unless the friend accepts with a deck and the first shot is made within 48 hours, the challenge is cancelled with no result or reward.
- A challenge may carry a stake (Stakes, below). Each player's deck is frozen as a copy when they send or accept the challenge (author, 2026-12-02): the deck the other player was shown is the deck they meet.

## A duel

- The first shooter is drawn at random. The first shooter starts with 22 life, the second with 21.
- Each player draws a hand of 4 from the head of their queue. The hand keeps queue order: its first 3 cards are the **front row**, the 4th waits behind. A player sees their own queue; of the opponent's they see only the count. No draw is random.
- **A turn is one shot.** The shooter drags one of their hand cards onto one of the opponent's front cards. Before the shot the target shows the hit chance, ATQ / (ATQ + DEF), the life damage, max(0, ATQ − DEF), and a K.-O. badge when the damage would end the duel; and below them the riposte, max(0, target ATQ − shooting card DEF) ("Raté : −3"), in the colour of the shooter's own life bar, with a "Raté : K.-O." badge when it would end the duel.
- A hit destroys the target and its damage hits the opponent's life. A miss leaves the target, which strikes back: the riposte hits the shooter's life, the mirror of a hit's damage. Either way the shooter's card is spent.
- A card leaving a hand lets the cards behind move up; the next queue card enters behind. The shooter's hand refills at the end of the turn, the target's at once.
- **Exposed:** a player with no card left in hand or queue is exposed: each shot at them hits life for the shooter's full ATQ, at 100 %, so it carries no riposte. A player with no card in hand skips their turn.
- The duel ends at 0 life (KO), the shooter's own riposte included. When both players have no card left, the higher life wins; equal life is a draw.
- **The hit roll is the only chance in a duel, and it is honest:** the chance shown is the true chance, with no bounds, smoothing or help. With ATQ 1-10 against DEF 1-5 it runs from 17 % to 91 %.
- A KO by a hit always has more than 50 % chance (overflow needs ATQ above DEF) or hits an exposed player; the long-shot miracle is taking down the opponent's best card.
- Card values, decks and seum are frozen when each player commits to the duel; a trade, sale or deck edit never changes a duel in progress.

Checked by simulation on 2026-12-02 on the production catalog and real collections (the 18 largest, 120 newcomers of 150 cards), decks built at their best within the budget, between two thinking players (each plays 32 endings of every option and keeps the shot that wins most, never seeing the hidden queue), three runs of 1,200 to 2,400 duels: a thinking player beats a safe instinct (who never takes a shot showing "Raté : K.-O." when another exists, then the highest chance) 59.6 %, about the skill edge of the best players in card games with chance (55-65 %); the first 6 shots hit 61 % and 88 % of hits cost life; KO 75 %, 9.4 shots, draws 2 %; the first shooter 49.9 %; about 1 duel in 7 is lost on the shooter's own riposte; a newcomer against a veteran 48 %. With DEF 1-5 the first shot is an edge: equal life gives the first shooter 47-48 %, one life less for the second 50 %, three less 57 %. Without the riposte, real decks polarise into walls and cannons, the obvious shot is almost always right and skill falls to 50-58 %.

Rejected on that evidence: DEF 1-10 (walls at the front, see Cards); DEF costing double in the budget (walls stay in front); at least 1 life per hit (the hit rate stays at 39 %); card costs alone (convex cost, cost by the larger value; skill 50-58 %); a riposte of the target's whole ATQ (74 % of duels lost on one's own riposte); a riposte that leaves 1 life (skill 57 %); a half riposte (skill 54-58 %); a riposte that destroys the shooter's next front card (KO 32-51 %, first shooter 53-55 %); losing a turn on a miss (first shooter 53.5-57 %, KO 25-33 %); the shooting card staying in play (13.5-15 shots); strongest first as default order. Rejected before, on random decks: the defender picking the blocker, targets that survive a hit, a front row of 2 or 4, an energy gauge, a life bonus for the second shooter.

## Time and absence

- Live: 8 seconds per shot; impact staging lasts 3 seconds at most, so the longest duel (16 shots) fits 3 minutes.
- A live shot not played within 8 seconds is passed: the shooter's cards stay where they are and the turn goes to the opponent (author, 2026-12-02).
- A live player loses the duel at their third passed turn in the duel, in a row or not; a turn skipped with no card in hand is not a passed turn. A disconnected player's turns are never passed: the duel waits 60 seconds for them, and they lose if they are not back (author, 2026-12-02). The game never plays for a player.
- Deferred: a player who lets a shot's deadline pass loses the duel (author, 2026-12-02). The player is told it is their turn by the bell and a push notification, and reminded once when 2 hours remain. Opening the duel first plays out the friend's last shot.
- A banned or deleted player loses their duels in progress at once: a stake goes to the opponent, who takes back their own, with no capsule (author, 2026-12-02). A duel lost by absence settles its stake as any other.

## Stakes (CAP-53)

- A stake is optional. A challenge may carry one, composed like a trade proposal (CAP-11): the challenger picks both sides, up to 4 different cards per side, each with a quantity as in a trade (author, 2026-12-02), at least one card on each side, cards only, never PiCoins. Any pot both players accept is allowed, however lopsided.
- Before accepting, both players see the two stakes side by side with each card's rarity and Prix moyen, and both decks' ATQ and DEF.
- Both players accept explicitly; refusal is free and silent: the challenger cannot tell it from no answer. Once the friend accepts with a deck, the challenger sees that deck's 8 cards with their ATQ and DEF, never their order, and starts the duel or withdraws: within 30 seconds live, within the challenge's 48 hours deferred. There is no daily cap and no cooldown.
- The challenger's staked copies are reserved when the challenge is sent, the friend's when they accept, as trade offers are reserved; a staked copy is a free copy and stays locked until the duel ends.
- The winner takes the pot, with the capsule-opening burst. A draw returns each stake. A staked duel pays no stamp or commission.
- **Double-or-nothing:** a player who receives a trade proposal can press DUEL instead of accepting or declining. This challenges the proposer with the trade's two sides as the pot: the receiver who wins takes the proposer's side and keeps their own; the receiver who loses gives their own side. The proposer accepts or refuses; refused, the trade proposal stays open; the trade closes when the duel starts.
- Accounts the back-office ties together cannot stake against each other.

## Seum (CAP-54)

- Per friendship, each player has a seum gauge against the other: one notch per staked duel lost to that friend, full at 3.
- A full gauge is spent whole on one shot in any duel against that friend, adding 20 points to its hit chance, never above 100 %. Only the player spends it, on a shot they play. Notches stay until spent, or until the player wins a staked duel against that friend, which empties the gauge.
- The friend sees the gauge when challenged, before accepting.
- A full reversal was rejected as too strong; a visible handicap is accepted because everybody sees it.

## Reward and record

- A player's first win of the UTC day gives a duel capsule (3 cards at the daily bonus odds, CAP-16), whatever the duel, staked or not, live or deferred, a win by the opponent's absence included (author, 2026-12-02); a win over a banned or deleted player and practice never give one. The day is the UTC day the duel ends. Two friends trading wins earn one capsule each a day; accepted, and watched (CAP-51).
- Duel achievements and the Duelliste back (`achievements.md`) read finished duels under these rules; alpha duels never count.
- The player's Duels screen and public profile show wins, losses and draws against players since the beta, whatever later tuning changes (author, 2026-12-02). Each friendship shows its head-to-head ("Vous 7 – 4 Léo"), counting duels since the beta, on the friend's profile and when challenging, beside the seum gauge. Practice never counts.
- The profile shows the player's Plus beau coup (the lowest-odds hit they landed) and their wins at 1 life (Victoire à 1 PV).
- Every change to these rules raises the rules version stored on each duel (CAP-51).
- Decks, duel history and stakes are in the player's export (CAP-14) and deleted with the account; an opponent's history then reads "anonyme".

## Practice duel (CAP-50)

- Against one bot, under the rules above, with no timer; it counts for nothing.
- The bot plays as the thinking player of the simulations: it reads the board and both front rows, never the player's queue, and beats a safe instinct about 60 %. Its deck is drawn from the current catalog within the budget and ordered by the best order rule for that deck.

## Later

- **Ranked duels (CAP-43):** parked until the player count can fill a queue. They would run on these rules, among non-friends; seum may then feed matchmaking.
