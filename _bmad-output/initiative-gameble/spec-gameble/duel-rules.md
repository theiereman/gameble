# Duel rules

Rules of the duel (CAP-39 to CAP-43, CAP-50 to CAP-53, CAP-59): the lanes duel, rules version 3. Sources: `../forge-duel-lanes/forge-duel-lanes.md` (rules decided by the author on 2026-12-07 and 2026-12-08) and `../change-lanes-duel/change-lanes-duel.md` (approved by the author on 2026-12-08). Measures: the forge's `mockup/` and `sims/` (scripts and their outputs).

The lanes duel replaces the shooting duel (rules version 2), which replaced the Top Trump rules of release 1.4's alpha (rules version 1). It is not built yet: the build starts once players have tried the forge's mockup and the author locks the mode, and until the switch the shooting duel stays the live duel. Finished duels keep their history under their rules version.

## Cards

- Every card has **ATQ** 1 to 10 and **DEF** 1 to 5. ATQ is the decile of the edition's Steam review count in its season catalog; DEF is the decile of its Steam % positive, halved and rounded up. Equal values share the decile of their middle rank.
- They are computed when a season is published and frozen for the edition. ATQ 10 is the top tenth (about 15,800 reviews and up in season 1, every Rare and above).
- A card's face shows ATQ and DEF on duel and deck screens only; the card's detail shows the raw figures ("86 % positifs · 1 644 avis") (author, 2026-12-04).
- An edition without a review count has no ATQ and cannot enter a deck.
- Why deciles: on 2026-12-01 the season catalog (12,434 cards, all over 500 reviews) put half the cards under one Steam label ("Very positive") and two thirds at ATQ 1-2 on a log scale; deciles spread both numbers over every collection.
- Why DEF stops at 5: set on the shooting duel's prototype (2026-12-02), where DEF 1-10 opened every deck on three DEF-10 walls. Season 1 holds every one of the 50 ATQ/DEF pairs on 163 to 349 cards.

## The price of a card

- A card costs its ATQ plus the price of its DEF:

| DEF | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Costs | 1 | 2 | 4 | 5 | 6 |

- A deck costs at most **95**. A turn's budget is **23, 23, 24, 24** for turns 1 to 4. A card costs 2 to 16, so two large cards do not fit in one turn.
- The cost shows on a card's face in the duel hand and in the deck editor only (author, 2026-12-08).
- The price and the budgets belong to the rules version: every duel plays under those of its version, and changing any of them is a new version.
- This price is good enough for a beta (author, 2026-12-08) and is tuned from production data: the table of deck shapes against results (CAP-59).

Measured on production (forge, "The price of a point of DEF", 2026-12-08): the 30 collections of 40 cards or more, the mockup's bot on both sides, five bands of DEF total from the most ATQ (1) to the most DEF (5), each band's best deck against the best band's.

| DEF 1 to 5 costs | Deck, turns | Each band against the best, 1 to 5 (3,000 cards or more) |
|---|---|---|
| 1 2 3 4 5 (the shooting duel's price) | 90; 22 22 23 23 | 13, 32, 42, 47, 47 % |
| **1 2 4 5 6** | **95; 23 23 24 24** | **37, 40, 49, 46, 39 %** |
| 1 3 4 5 6 | 95; 23 23 24 24 | 28, 41, 43, 44, 48 % |
| 1 3 4 5 7 | 101; 25 25 26 26 | 15, 41, 41, 39, 24 % |

- Under the shooting duel's price the pure strikers are dead; under the chosen one every band wins 36 to 49 % against the best, and the best is the middle band. No price makes the five bands equal.
- Building matters more than shape: the best deck found beats a full-budget deck drawn at random 81 to 92 %. Its cards cost 9 to 15 each, with no small card.
- Production holds 12,434 cards and 38 players with cards; the median collection is 2,337 cards. Nearly every player can build any deck, and the six collections of 40 to 299 cards give the same order of prices.
- Under this price the mean score is 48, a score passes 60 in a third of the duels, the lead passes 30 in 8 %, and four placed cards in five go out.
- Not settled: one pass only; a bot on both sides whose look ahead does not count wear; a short deck search.

## Decks

- A deck is 8 cards the player owns; a game appears at most once in it. It has no order: the server shuffles it at each duel. Its total cost stays within the deck budget.
- The game creates three decks from the collection, in the three free slots: **Les stars** (offensive), **L'équilibré** (balanced) and **Les cultes** (defensive), each as close to 95 as the collection allows, of cards costing 9 to 15: the three shapes the production sample found closest to each other (author, 2026-12-08). It rebuilds them when a challenge starts, until the player edits them. Like any deck they can be renamed, edited and deleted.
- Up to 5 named decks; decks 4 and 5 are bought (CAP-49). A new deck starts from one of the three game recipes or a copy of an existing deck, never empty.
- The deck editor shows each card's cost, the deck's cost against the budget, and one line on what the first turn's budget lets the deck do: the pairs of cards that fit together, the cards that fit with no other. A save over the budget is refused.
- A deck is checked against the budget again when it is frozen into a duel. A saved deck that a new price puts over the budget is kept, marked over budget in the deck list, and refused when a duel starts until its owner fixes it (author, 2026-12-08): a deck whose eight cards have a DEF of 3 or more gained 8 points of cost for 5 of budget.
- A deck never blocks a copy: the trade, sale and entrust screens and the market tag a card in a deck and name its decks, so the player sees it will change a deck before trading it, without taking it out first. A card that leaves the collection leaves its edited decks: when the player still owns another edition of that game, it takes the card's place if the deck stays within budget; otherwise the deck has an empty place and cannot duel until the player fills it (author, 2026-12-02). A game deck the player has not edited is rebuilt at the next challenge.

## Starting a duel

- Duels are between friends only, except war duels between two opposing squads during their war (`squad-wars.md`, CAP-56); a private player cannot duel (CAP-8).
- **Live:** a player challenges an online friend with one of their decks; the friend has 60 seconds to accept with a deck of theirs, or refuses. Accepting starts the duel at once. One live duel in progress at a time, beside any number of deferred duels. Two friends in the same room duel live.
- **Deferred:** a player challenges a friend, online or not, choosing 1, 2 or 3 days per turn. Unless the friend accepts with a deck and one of the two players places within 48 hours, the challenge is cancelled with no result or reward.
- A challenge carries no stake (Stakes, below). The challenged friend sees the challenger's 8 cards with their ATQ and DEF and picks their deck. A refusal is silent: the challenger cannot tell it from no answer.
- Each player's deck is frozen as a copy when they send or accept the challenge (author, 2026-12-02): the deck the other player was shown is the deck they meet.

## A duel

- **3 lanes, 4 turns.** There is no first player, no dice, no life and no KO.
- When the duel starts the server shuffles each deck and keeps each order. Each player holds a hand of 4, refilled to 4 from their deck before each turn. A player sees their own hand and the opponent's; neither draw pile is shown (author, 2026-12-08).
- **A turn is one placement by each player, at the same time and in secret.** A player places 1 or 2 hand cards, each in the lane they choose, within the turn's budget. A side holds at most 3 cards in a lane. Until both are ready, a player sees of the other's placement only that they are ready. The two placements are then revealed together.
- Cards stay in their lane and strike every turn until they are out.
- **DEF counts double in play:** a card blocks with twice its DEF, and wears from that figure.
- **A strike:** each turn every lane deals, for each side, max(0, the side's ATQ total in the lane − the facing DEF total). The three lanes count together; nothing ends the duel before the fourth turn.
- **Score:** each side starts at 0 and scores what its lanes deal. A score only goes up.
- **Wear:** a card loses the DEF it blocks with. The blow a lane blocks is shared between its cards one point at a time, starting with the card nearest the centre, the first placed. A card at 0 DEF is out of the duel: it leaves the lane at the end of the turn, frees its place, and no longer strikes or blocks.
- After 4 turns the higher score wins; equal scores are a draw.
- **The shuffle is the only chance in a duel**, drawn by the server; nothing else is rolled, bounded or smoothed.
- Card values and decks are frozen when each player commits to the duel; a trade, sale or deck edit never changes a duel in progress.

Measured on the mockup's 24 cards and its bot, before the price was set (forge, 2026-12-08): 2.4 % of draws, 16 % of duels within 3 points, a gap of 11 at the median; the side ahead after turn 1 wins 58 %, after turn 2 70 %; the side with fewer cards out after turn 1 wins 73 %.

## The board

- A lane sums up as one figure and one colour: what the player deals there minus what they take, each turn, green when ahead, red when behind.
- The two scores are one bar between the lanes and the player's hand, pulled from its centre to the side that leads, with the two scores at its ends; while placing, it shows where the cards placed this turn would take it.
- No text on the board that does not help understanding: players do not read during a game. Only an error shows as a sentence (budget exceeded, two cards a turn); the turn's sentence is kept for screen readers only, one per turn.
- A turn resolves lane by lane; the worn figures and the cards going out show once the last lane has struck. Animations snap. The journal is one line a turn: the cards each side placed and the points each side scored.
- On a phone each player's side is pinned to the top and the bottom and the lanes take the height left: the board fits the screen without scrolling from 360 × 640 CSS px upward, and scrolls below. It has no landscape layout of its own: a phone held sideways shows the desktop arrangement at its width (author, 2026-12-08).
- The board keeps the feel of the shooting duel's board. Its screens are designed in `EXPERIENCE.md` and `DESIGN.md`, whose accessibility floor binds it where the mockup falls short: every action by keyboard and a way without dragging for every drag, colour never the only signal (a worn DEF included), nothing that shakes, flashes or loops under reduced motion, touch targets of 44 CSS px.

## Time and absence

- **Live:** 45 seconds a turn, for both players at once. The turn is revealed when both are ready, else at 0 with what each has placed, an empty turn included (author, 2026-12-08). The clock has no extension: the accessibility gap on timing is accepted again.
- A live player loses the duel at a second empty turn in a row. A disconnected player's turn is never counted empty: the duel waits 60 seconds for them, and they lose if they are not back. The game never plays for a player.
- **Deferred:** each player places when they want, and the turn is revealed when both have. At the turn's deadline a missing placement is an empty turn, and a second one loses the duel. Each player is told it is their turn by the bell and a push notification until they have placed, and reminded once when 2 hours remain. Opening the duel first plays out the last revealed turn.
- A banned or deleted player loses their duels in progress at once: a stake goes to the opponent, who takes back their own, with no capsule (author, 2026-12-02). A duel lost by absence settles its stake as any other.

## Stakes (CAP-53)

- A challenge carries no stake. Cards are staked only through a trade (author, 2026-12-03).
- **Double-or-nothing:** the receiver of a trade proposal with cards on both sides can press DUEL instead of accepting or declining. This proposes a deferred duel to the proposer, with a deck and 1, 2 or 3 days per turn, and the trade's two sides as the pot: the receiver who wins takes the proposer's side and keeps their own; the receiver who loses gives their own side.
- The pot is whatever the trade holds: up to 4 different cards a side, each with a quantity, cards only, never PiCoins, however lopsided. Both players read it on the trade, each card with its rarity and Prix moyen.
- The proposer accepts with a deck, which starts the duel and locks the trade, or refuses, which hands the trade back open. The receiver can withdraw the proposal, and unanswered within 48 hours it lapses; either way the trade stays as it was. A trade changed since the duel was proposed cannot be accepted as a duel.
- The receiver's copies are reserved when they propose the duel; the proposer's stay reserved by the trade. A staked copy is a free copy and stays locked until the duel ends.
- The winner takes both sides, with the capsule-opening burst, and the trade closes. A draw returns the receiver's side and reopens the trade for the receiver, with a new expiry. A trade is played as a duel once. A staked duel pays no stamp or commission. There is no daily cap and no cooldown.
- Accounts the back-office ties together cannot stake against each other.

## Reward and record

- A player's first win of the UTC day gives a duel capsule (3 cards at the daily bonus odds, CAP-16), whatever the duel, staked or not, live or deferred, a win by the opponent's absence included (author, 2026-12-02); a win over a banned or deleted player and practice never give one. The day is the UTC day the duel ends. Two friends trading wins earn one capsule each a day; accepted, and watched (CAP-51).
- Duel achievements and the Duelliste back (`achievements.md`) are granted from the lanes duel's release; alpha duels never count.
- The player's Duels screen and public profile show wins, losses and draws against players since the beta: the shooting duel's carry over (author, 2026-12-08). Each friendship shows its head-to-head ("Vous 7 – 4 Léo"), counting duels since the beta, on the friend's profile and when challenging. Practice never counts.
- The profile shows the player's **Plus gros écart** (their widest winning margin) and their **Victoires d'un point** (wins by one point), read on lanes duels. They replace Plus beau coup and Victoire à 1 PV.
- Every change to these rules, the price and the budgets included, raises the rules version stored on each duel (CAP-51).
- Decks, duel history and stakes are in the player's export (CAP-14) and deleted with the account; an opponent's history then reads "anonyme".

## Measures (CAP-51, CAP-59)

- Per rules version, the back-office reads: duels finished, the draw share, the mean score and the mean gap between the two scores, the share of empty turns, duels lost by absence, the staked share, players' win rate against the bot and duel capsules per friend pair. Practice duels have their own table.
- The table of deck shapes: for each deck played in a finished duel against a player, its ATQ total, DEF total and cost, read from the deck as frozen in the duel, against its result, per rules version. It gives each deck style's win rate against the others.
- The reading that tunes the price: a deck style winning more than 60 % against the others over 200 duels.

## Practice duel (CAP-50)

- Against one bot, under the rules above, with no timer; it counts for nothing.
- The bot plans on the board as it stands before the turn and never reads the player's placement of the turn nor either draw order. It is the mockup's plan, with a look ahead that counts wear (author, 2026-12-08). Its deck is drawn from the current catalog within the deck budget.
- Measured on the mockup at this price (2,000 duels a case): the bot beats random play nine times in ten; spreading one card a lane wins 24 to 43 % against it; the whole budget on a different lane each turn beats it 58 to 67 %.

## The switch from the shooting duel

- One switch: no flag, the two modes never run side by side, and no release until the lanes duel is whole. It ships as release 1.5.0, before squads (author, 2026-12-08).
- Shooting duels still open at the switch end as the alpha's did: a challenge lapses, a duel in progress is cancelled, with no result and no capsule, and stakes and reserved trade cards are released. The date is announced a few days ahead, since a deferred duel can last days.
- The seum gauges players hold are deleted at the switch, with one line in the announcement.
- Saved decks over 95 under the new price are kept and marked (Decks, above); they are counted in production before the switch. The game decks are rebuilt under the new price.
- A finished shooting duel stays readable as it was played: its shots, lives and ending. Its rules (shots, hit chance, riposte, life, 30 seconds per live shot as built) are in `../forge-casual-duel/forge-casual-duel.md` and `../forge-duel-depth/forge-duel-depth.md`.

## Rejected

- On the forge's measures (2026-12-07 and 2026-12-08). Lanes resolved only at the end of the 4 turns (about 70 % of draws); cards that strike only once (one top-heavy deck); a convex card cost (three decks of one shape); DEF 1-10 at full price (one style); DEF counted once in play (strikers win 81 % against walls); a DEF point at 2 (strikers beat walls nine in ten); prices from 1, 3, 4, 5, 7 upward (both ends fall); a deck budget of 76 or 64, no two identical cards, a rising turn budget (walls or one deck win); at most 2 cards of the same ATQ (it needs DEF × 1.75, so half points on screen).
- Life with lanes striking left to right: striking first decided close duels (31 % ended on a turn where both lives reached 0, and in 16 % the other side would have won). The score replaced life.
- Winning by lanes held after the last turn: mocked up, dropped by the author.
- Every variant of the shooting duel: none gives choice, an open deck meta and a neutral first shooter together.
- The seum, and any handicap: dropped with the shooting duel (author, 2026-12-07).
- Kept in reserve if the first lost exchange decides the duel: a card at 0 DEF stays and strikes, and only stops blocking.

## Later

- **Ranked duels (CAP-43):** parked until the player count can fill a queue. They would run on these rules, among non-friends.
