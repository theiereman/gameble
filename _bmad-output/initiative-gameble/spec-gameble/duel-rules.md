# Duel rules

Rules of the duel (CAP-39 to CAP-43, CAP-50 to CAP-53, CAP-59): the lanes duel, rules version 3. Sources: `../forge-duel-lanes/forge-duel-lanes.md` (rules decided by the author on 2026-12-07, 2026-12-08 and 2026-12-09) and `../change-lanes-duel/change-lanes-duel.md` (approved by the author on 2026-12-08, its locked rule on 2026-12-09). Measures: the forge's `mockup/` and `sims/` (scripts and their outputs).

The lanes duel replaces the shooting duel (rules version 2), which replaced the Top Trump rules of release 1.4's alpha (rules version 1). The author locked its rule and validated the forge's mockup that plays it on 2026-12-09, so it may be built; until the switch the shooting duel stays the live duel. Finished duels keep their history under their rules version.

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

- A deck costs at most **85**. A turn's budget is **20, 20, 21, 21** for turns 1 to 4 (author, 2026-12-09). A card costs 2 to 16, so a turn holds one dear card or up to three cheap ones.
- The cost shows on a card's face in the duel hand and in the deck editor only (author, 2026-12-08).
- The price and the budgets belong to the rules version: every duel plays under those of its version, and changing any of them is a new version.
- This rule is good enough for a beta (author, 2026-12-08 and 2026-12-09) and is tuned from production data: the table of deck shapes against results (CAP-59).

Measured on production (forge, "Every variable at once" and "The variables left, one at a time", 2026-12-09): a short search of 108 rules (4 prices of DEF, deck 85, 95 or 105, turns of 20, 23 or 26, three formats), the best confirmed on 3 production collections and settled on 6 others; the mockup's bot on both sides. Decks are sorted into five bands by mean DEF a card (strikers to walls) and, when the size varies, five more by size (8 to 12); each band's best deck plays the four others, and a rule is judged by its weakest band.

| Rule (DEF 1 to 5 costs 1 2 4 5 6, DEF doubled) | Weakest band | Bands at 40 % or more | Mean score |
|---|---|---|---|
| **1 to 3 a turn, decks of 8 to 12, deck 85, turns 20** | **41 %, then 40 %** | **10 of 10, then 10 of 10** | **35-36** |
| 1 to 3 a turn, decks of 8 to 12, deck 95, turns 23 | 36 %, then 39 % | 9 of 10, then 8 of 10 | 38-41 |
| 1 to 3 a turn, decks of 8, deck 95, turns 20 | 35 % | 3 of 5 | 36 |
| 1 or 2 a turn, decks of 8, deck 85, turns 20 | 30 % | 3 of 5 | 39 |
| 1 or 2 a turn, decks of 8, deck 95, turns 23 (approved 2026-12-08) | 26 % | 3 of 5 | 45 |

"Then" gives the settling run.

- The format weighs most: three cards a turn and decks of 8 to 12 lift the weakest kind of deck from 26 % to 36 to 41 %. A deck of 85 and turns of 20 then keep every band between 40 and 56 % on both sets of collections; at 95 and 23, decks of 8 dear cards reach 62 % and decks of 12 hold 36 to 39 %.
- Cheap cards become a choice: the best decks of 12 hold several cards of DEF 1 or 2 and ATQ 1 to 6, costing 2 to 8, to cover the lanes; a deck of 8 dear cards strikes harder. With decks of 8 only, eight cheap cards left a quarter of a deck of 95 unspent and lost under every rule tried.
- The price of DEF holds the top of the confirmation. It was chosen on 2026-12-08 as the flattest of seven prices on 30 production collections, where the shooting duel's price (1, 2, 3, 4, 5) left pure strikers at 13 % against the best deck.
- From the locked rule, moving one variable at a time gains no more than the noise (weakest band 42 % for the rule itself; separate runs of one rule move by 3 points).
- Production holds 12,434 cards, every ATQ/DEF pair on 163 to 349 of them, and 38 players with cards; the median collection is 2,337 cards. Nearly every player can build any deck.
- Not settled: the mockup's bot plays both sides; 9 of the 38 production collections were used; ATQ stays 1 to 10, DEF 1 to 5 and a point of ATQ costs 1.

## Decks

- A deck is 8 to 12 cards the player owns; a game appears at most once in it (author, 2026-12-09). It has no order: the server shuffles it at each duel. Its total cost stays within the deck budget.
- The game creates three decks from the collection, in the three free slots: **Les stars** (offensive), **L'équilibré** (balanced) and **Les cultes** (defensive), each of 8 to 12 cards and as close to 85 as the collection allows: the three shapes the production sample found closest to each other (author, 2026-12-08). Each one's size and its cards' costs are set at the build from the forge's best deck of its shape under the locked rule (assumed). It rebuilds them when a challenge starts, until the player edits them. Like any deck they can be renamed, edited and deleted.
- Up to 5 named decks; decks 4 and 5 are bought (CAP-49). A new deck starts from one of the three game recipes or a copy of an existing deck, never empty.
- The deck editor shows each card's cost, the deck's cost against the budget, and one line on what the first turn's budget lets the deck do: the trios and pairs of cards that fit together, the cards that fit with no other. Places 9 to 12 are optional. A save over the budget is refused.
- A deck is checked against the budget again when it is frozen into a duel. A saved deck that a new price puts over the budget is kept, marked over budget in the deck list, and refused when a duel starts until its owner fixes it (author, 2026-12-08); the deck list shows how many points it must lose. Under 85 nearly every deck saved before the switch, 8 cards built for 90, is over budget (author, 2026-12-09).
- A deck never blocks a copy: the trade, sale and entrust screens and the market tag a card in a deck and name its decks, so the player sees it will change a deck before trading it, without taking it out first. A card that leaves the collection leaves its edited decks: when the player still owns another edition of that game, it takes the card's place if the deck stays within budget; otherwise the deck loses that place, and a deck left under 8 cards cannot duel until the player fills it (author, 2026-12-02; the 8-card floor assumed, 2026-12-09). A game deck the player has not edited is rebuilt at the next challenge.

## Starting a duel

- Duels are between friends only, except war duels between two opposing squads during their war (`squad-wars.md`, CAP-56); a private player cannot duel (CAP-8).
- **Live:** a player challenges an online friend with one of their decks; the friend has 60 seconds to accept with a deck of theirs, or refuses. Accepting starts the duel at once. One live duel in progress at a time, beside any number of deferred duels. Two friends in the same room duel live.
- **Deferred:** a player challenges a friend, online or not, choosing 1, 2 or 3 days per turn. Unless the friend accepts with a deck and one of the two players places within 48 hours, the challenge is cancelled with no result or reward.
- A challenge carries no stake (Stakes, below). The challenged friend sees the challenger's cards with their ATQ and DEF and picks their deck. A refusal is silent: the challenger cannot tell it from no answer.
- Each player's deck is frozen as a copy when they send or accept the challenge (author, 2026-12-02): the deck the other player was shown is the deck they meet.

## A duel

- **3 lanes, 4 turns.** There is no first player, no dice, no life and no KO.
- When the duel starts the server shuffles each deck and keeps each order. Each player holds a hand of 4, refilled to 4 from their deck before each turn. A player sees their own hand and the opponent's; neither draw pile is shown (author, 2026-12-08).
- **A turn is one placement by each player, at the same time and in secret.** A player places 1 to 3 hand cards, each in the lane they choose, within the turn's budget (author, 2026-12-09). A side holds at most 3 cards in a lane. Until both are ready, a player sees of the other's placement only that they are ready. The two placements are then revealed together.
- **A turn with no room.** When a player's three lanes hold 3 cards each, or no card of their hand fits the turn's budget (an empty hand included), their turn may be revealed empty (author, 2026-12-09). They confirm it as a placement; it is never an empty turn of the clock (Time and absence).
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
- No text on the board that does not help understanding: players do not read during a game. Only an error shows as a sentence (budget exceeded, three cards a turn); the turn's sentence is kept for screen readers only, one per turn.
- A turn resolves lane by lane; the worn figures and the cards going out show once the last lane has struck. Animations snap. The journal is one line a turn: the cards each side placed and the points each side scored.
- On a phone each player's side is pinned to the top and the bottom and the lanes take the height left: the board fits the screen without scrolling from 360 × 640 CSS px upward, and scrolls below. It has no landscape layout of its own: a phone held sideways shows the desktop arrangement at its width (author, 2026-12-08).
- The board keeps the feel of the shooting duel's board. Its screens are designed in `EXPERIENCE.md` and `DESIGN.md`, whose accessibility floor binds it where the mockup falls short: every action by keyboard and a way without dragging for every drag, colour never the only signal (a worn DEF included), nothing that shakes, flashes or loops under reduced motion, touch targets of 44 CSS px.

## Time and absence

- **Live:** 45 seconds a turn, for both players at once. The turn is revealed when both are ready, else at 0 with what each has placed, an empty turn included (author, 2026-12-08). The clock has no extension: the accessibility gap on timing is accepted again.
- An empty turn is one the clock or the deadline closed on a player who had placed nothing; a turn revealed empty for want of room (A duel) is not one. A live player loses the duel at a second empty turn in a row. A disconnected player's turn is never counted empty: the duel waits 60 seconds for them, and they lose if they are not back. The game never plays for a player.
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
- The table of deck shapes: for each deck played in a finished duel against a player, its size, ATQ total, DEF total and cost, read from the deck as frozen in the duel, against its result, per rules version. It gives each deck style's win rate against the others.
- The reading that tunes the price: a deck style winning more than 60 % against the others over 200 duels.

## Practice duel (CAP-50)

- Against one bot, under the rules above, with no timer; it counts for nothing.
- The bot plans on the board as it stands before the turn and never reads the player's placement of the turn nor either draw order. It is the mockup's plan, with a look ahead that counts wear (author, 2026-12-08). Its deck of 8 to 12 cards is drawn from the current catalog within the deck budget.
- Measured on the mockup under the rule of 2026-12-08 (2,000 duels a case), not yet rerun under the locked rule: the bot beats random play nine times in ten; spreading one card a lane wins 24 to 43 % against it; the whole budget on a different lane each turn beats it 58 to 67 %.

## The switch from the shooting duel

- One switch: no flag, the two modes never run side by side, and no release until the lanes duel is whole. It ships as release 1.5.0, before squads (author, 2026-12-08).
- Shooting duels still open at the switch end as the alpha's did: a challenge lapses, a duel in progress is cancelled, with no result and no capsule, and stakes and reserved trade cards are released. The date is announced a few days ahead, since a deferred duel can last days.
- The seum gauges players hold are deleted at the switch, with one line in the announcement.
- Saved decks over 85 are kept and marked with the points they must lose (Decks, above); they are counted in production before the switch, and the announcement tells players that nearly every saved deck must be trimmed. The game decks are rebuilt under 85 with 8 to 12 cards.
- A finished shooting duel stays readable as it was played: its shots, lives and ending. Its rules (shots, hit chance, riposte, life, 30 seconds per live shot as built) are in `../forge-casual-duel/forge-casual-duel.md` and `../forge-duel-depth/forge-duel-depth.md`.

## Rejected

- On the forge's measures (2026-12-07 and 2026-12-08). Lanes resolved only at the end of the 4 turns (about 70 % of draws); cards that strike only once (one top-heavy deck); a convex card cost (three decks of one shape); DEF 1-10 at full price (one style); DEF counted once in play (strikers win 81 % against walls); a DEF point at 2 (strikers beat walls nine in ten); prices from 1, 3, 4, 5, 7 upward (both ends fall); a deck budget of 76 or 64, no two identical cards, a rising turn budget (walls or one deck win); at most 2 cards of the same ATQ (it needs DEF × 1.75, so half points on screen).
- On the forge's measures of 2026-12-09, beside the locked rule: a budget that carries over from turn to turn (saving never pays, since a card placed early strikes more turns: passers win 0 to 12 %); cheaper cards or larger turn budgets (three ordinary cards fit a turn and cheap cards lose their use); DEF weighing 1.5 times ATQ (walls 34 %) or 3 times (walls take over); a point of ATQ at 0.8 (strikers crush walls, 23 %) or 1.2 (no gain, costs no longer whole); a hand of 5 or 5 turns (walls weaken, decks of 8 dear cards reach 60 %).
- Life with lanes striking left to right: striking first decided close duels (31 % ended on a turn where both lives reached 0, and in 16 % the other side would have won). The score replaced life.
- Winning by lanes held after the last turn: mocked up, dropped by the author.
- Every variant of the shooting duel: none gives choice, an open deck meta and a neutral first shooter together.
- The seum, and any handicap: dropped with the shooting duel (author, 2026-12-07).
- Kept in reserve if the first lost exchange decides the duel: a card at 0 DEF stays and strikes, and only stops blocking.

## Later

- **Ranked duels (CAP-43):** parked until the player count can fill a queue. They would run on these rules, among non-friends.
