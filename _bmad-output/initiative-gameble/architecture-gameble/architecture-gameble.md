---
name: 'gameble'
type: architecture-spine
purpose: build-substrate
altitude: initiative
paradigm: 'modular monolith with an operations layer'
scope: 'gameble as a whole: one Rails application, its five domains, its web layer, the Steam import, the deployment, the market release, the duels release, market volume, the duel beta, the social release and the lanes duel.'
status: final
created: '2026-10-02'
updated: '2026-12-23'
binds: [CAP-1, CAP-2, CAP-3, CAP-4, CAP-5, CAP-6, CAP-7, CAP-8, CAP-9, CAP-10, CAP-11, CAP-12, CAP-13, CAP-14, CAP-15, CAP-16, CAP-17, CAP-18, CAP-19, CAP-20, CAP-21, CAP-22, CAP-23, CAP-25, CAP-27, CAP-28, CAP-29, CAP-30, CAP-31, CAP-32, CAP-33, CAP-34, CAP-35, CAP-36, CAP-37, CAP-38, CAP-39, CAP-40, CAP-41, CAP-42, CAP-44, CAP-45, CAP-46, CAP-47, CAP-48, CAP-49, CAP-50, CAP-51, CAP-52, CAP-53, CAP-55, CAP-56, CAP-57, CAP-58, CAP-59, CAP-60, CAP-61]
sources:
  - ../spec-gameble/spec-gameble.md
  - ../spec-gameble/market-economy.md
  - ../spec-gameble/catalog-and-rarity.md
  - ../spec-gameble/later-roadmap.md
  - ../spec-gameble/brotherhood-tone.md
  - ../spec-gameble/achievements.md
  - ../ux-gameble/DESIGN.md
  - ../ux-gameble/EXPERIENCE.md
  - ../ux-gameble/ux-gameble.md
  - ../ux-gameble/review-feasibility.md
  - ../spec-gameble/squad-wars.md
  - ../spec-gameble/daily-pixel.md
  - ../forge-daily-pixel/forge-daily-pixel.md
  - ../spec-gameble/personal-missions.md
  - ../forge-personal-missions/forge-personal-missions.md
  - ../spec-gameble/duel-rules.md
  - ../change-lanes-duel/change-lanes-duel.md
  - ../forge-duel-lanes/forge-duel-lanes.md
companions: []
---

# Architecture Spine — gameble

## Design Paradigm

A **modular monolith with an operations layer**: one Rails application, five domains with a fixed dependency direction, and a thin web layer. Every state change is a named operation.

| Layer | Directory | Holds |
| --- | --- | --- |
| `Catalog` | `app/domains/catalog` | Cards, card texts per locale, the theme list, seasons, a card's rarity and number for a season, sets and their tiers, the share preview images, the roadmap's milestones and their stories |
| `Steam` | `app/domains/steam` | Steam API client, import jobs, raw Steam data, import runs, sign-in verification |
| `Accounts` | `app/domains/accounts` | Players and their identities (AD-34), staff roles, last seen, reachability, profile visibility, preferences, bans, reports, feedback, announcements, release notes with their writer clients (Claude, GitHub), donors, push devices, data controls |
| `Game` | `app/domains/game` | Pack bank, owned cards, trades, invitations, friendships, set tiers reached, custom sets and the Steam library set, active goals, card backs, profile titles, menu themes, weekly goal, daily bonus, achievements, feed, presence activity, decks, duels with their stakes and notices, and their records, squads and their weekly wars (`Game::Squads`), conversations (`Game::Conversations`), `Game::Connections`, events and their handlers |
| `Market` | `app/domains/market` | The market and its PiCoins: auctions, buy orders, the Archives, wanted cards, the ledger and its settings. Its constants keep the `Game::Market` namespace, so event types and job names stored before the split still load. It reaches the game's copies, locks, feed, goals and achievements through `Game`'s queries and operations, and the game asks it questions only through `Game::MarketPort`, which the market answers |
| Web layer | `app/` | Controllers, policies, view components, Stimulus controllers and the screen modules behind them, jobs that chain several domains (`app/jobs`), back-office, legal page |
| Image filter | `app/frontend/lib/card_art` | The card-art worker and renderer, on the `pixelcrush` npm package |

## Invariants & Rules

```mermaid
graph TD
  Web[Web layer] --> Game
  Web --> Accounts
  Web --> Catalog
  Web --> Steam
  Web --> Market
  Market --> Game
  Market --> Catalog
  Market --> Accounts
  Game --> Catalog
  Game --> Accounts
  Steam --> Catalog
```

### AD-1 — Five domains and a thin web layer `[ADOPTED]`

- **Binds:** all
- **Prevents:** game rules scattered across controllers, callbacks, jobs and components.
- **Amended 2026-12-09:** the market leaves `Game` for its own `Market` domain, which depends on `Game`, `Catalog` and `Accounts`; `Game` never names it and asks it through `Game::MarketPort`, and a slot's PiCoins are destroyed by a `Market` handler of `Game::SlotBought` inside the purchase.
- **Amended 2026-10-27:** the four packs are now domains (AD-32); the rule below says domain where it said pack, and its reasons stand.
- **Amended 2026-12-09 (author):** the one exception to "nothing takes real money" is the voluntary donation link: a player who donated holds a supporter status that unlocks cosmetic perks only (the avatar animation, the supporter badge), checked by `Game::SupporterStatus.perks?`. A perk never touches cards, packs, PiCoins, duels or any ranking, and nothing is sold.
- **Rule:** Domain code lives in one of the five domains. The web layer holds no game rule: it calls operations and queries, renders, and authorizes. Nothing anywhere takes real money: no purchase, no ad, no cash-out.

### AD-2 — Dependency direction, enforced `[ADOPTED]`

- **Binds:** all
- **Amended 2026-10-27:** the packs are domains (AD-32); the arrows are unchanged.
- **Prevents:** Steam leaking into the engine; domains growing circular references.
- **Amended 2026-12-09:** `Market` depends on `Game`, `Catalog` and `Accounts`; no domain depends on `Market` but the web layer.
- **Rule:** Only the arrows of the diagram above are allowed. `Catalog` and `Accounts` depend on no pack. No domain depends on the web layer. Packwerk checks this in CI, naming each domain by its path under `app/domains`; a violation fails the build.

### AD-3 — Every state change is an operation `[ADOPTED]`

- **Binds:** all
- **Prevents:** two sessions mutating the same state by different paths.
- **Amended 2026-12-09 (author ratified):** an import may write a page of cards in one transaction with a savepoint per card, and housekeeping operations may act for a player without a transaction of their own.
- **Rule:** A state change is a `dry-operation` class in the pack that owns the data, wrapped in one database transaction, returning `Success` or `Failure(code)`. Controllers, jobs, handlers and components never write a model directly. Reads go through queries owned by the pack. An operation may call another operation of its own pack; across packs it follows the allowed direction or reacts to an event (AD-10). An import may write a page of cards in one transaction with a savepoint per card, so that one refused card leaves the others; each accepted card publishes its own event. Housekeeping operations that publish nothing (`NoteDuelPresence`, `SeeDuelShots`, `OpenPresence`, `RenewPresence`, `ClosePresence`, `PurgePresences`) may inherit `ApplicationOperation` while acting for a player, and then take no transaction of their own beyond a single write.

### AD-4 — Steam is an adapter `[ADOPTED]`

- **Binds:** CAP-1, CAP-2, CAP-3, CAP-6, CAP-27
- **Amended 2026-10-30:** a player's own library is read for their Steam library set (AD-36).
- **Prevents:** an engine that cannot be forked onto another catalog; Steam data about players kept beyond need.
- **Rule:**
  - `Steam` is the only code that knows Steam. It keeps raw Steam catalog responses in its own tables and writes cards into `Catalog`. `Catalog` and `Game` never reference a Steam-specific field; a card's image is an opaque `image_url`.
  - `Steam` computes the prestige score from the review score and review count only, and hands `Catalog` a source-neutral rating and the review count, which the hall of fame sets read.
  - `Steam` hands `Catalog` each game's tags, most-voted first, as opaque keys, and its developers and franchises as Steam names them. It computes no genre and no theme: the theme list, its names and a card's main theme belong to `Catalog`.
  - The only Steam data kept about a player is the Steam id and the persona name, refreshed at each sign-in. A player's library is read only to sync their Steam library set (AD-36): `Steam` keeps no raw library response, and the list lives only as that set's games in `Game`. Playtime and Steam achievements are never read.

### AD-5 — The catalog is published by season `[ADOPTED]`

- **Binds:** CAP-2, CAP-3, CAP-4, CAP-6, CAP-7, CAP-20, CAP-22, CAP-23
- **Prevents:** a half-imported catalog being drawn from; rarities, numbers, genres, sets or tier thresholds drifting under owned cards; two readers computing a theme or a tier two ways; editions counted differently by the counter, the album and the tier pass.
- **Rule:**
  - An import builds a staged batch beside the draft: each card-season's scores (score, score version, rating, review count) are written to `catalog_staged_card_seasons`, keyed by a batch token the run passes in, and the draft is not touched. The administrator reviews the finished batch (gap with the draft, rarity spread, preview) and `Catalog::PromoteStagedBatch` replaces the draft's card-seasons with it in one transaction, or `Catalog::DiscardStagedBatch` deletes it. Promotion is refused when the season the run began on was published since (the batch is then stale and discarded). A card's identity keeps refreshing in place. While a batch waits, `PublishSeason` refuses. `Catalog::PublishSeason` turns scores into the 5 tiers, gives every card of the season its number by a random shuffle (`SecureRandom`), builds the sets and makes the season visible at once. Only `PublishSeason` assigns numbers; a season published before numbers existed gets them once, by the same shuffle.
  - Draws read only the published season.
  - Rarity, number, review count, main theme and set memberships belong to the card-season and never change after publication. `PublishSeason` records each card-season's main theme once, as the key of one of its theme sets; every reader reads that, never the card's current tags. A card in the UFOs has no main theme and shows no genre.
  - Set kinds are `theme`, `franchise`, `studio`, `hall_of_fame` and `ufo`. A set is identified across seasons by its kind and key: a theme's key is the theme list's key, never a tag name; a franchise's or studio's key is its parameterized Steam name; hall of fame keys are fixed; the UFOs' key is `ufos`. Display names are stored in the set's params at publication; theme and hall of fame names come from the locale files. Code catalogues and a player's chosen title name sets by kind and key.
  - The theme list (keys, French and English names) and the set constants (franchise and studio minimum, hall of fame thresholds, the tier table by set size, the UFOs' share limit) live in `Catalog`, in code until Season preparation moves the theme list to back-office data.
  - Tiers: every set is tiered by its distinct card count at publication, from the table in `Catalog` (`catalog-and-rarity.md`): zero to five tiers named by rank (`novice`, `apprentice`, `adept`, `expert`, `master`) counted from the top: the last tier before `complete` at 100 % is always `master`, and a set with fewer tiers drops ranks from `novice` up. Seasons published before the table keep `bronze`, `silver`, `gold` and `complete`; the tier checks accept both families and no row is renamed. A tier name gives a rank within its set, never a share: readers order a set's tiers by required count, and rank tiers of different sets by required count over the set's cards. `PublishSeason` writes each set's tiers as rows (set, tier, distinct cards required, rounded up from the shares); `Game` and every query read those rows, so tuning the shares changes only later publications. A player holds a card when its quantity is above zero.
  - The three tier checks (`catalog_set_tiers`, `game_set_tiers`, `game_feed_entries`) are widened expand/contract (AD-21): the wider check added unvalidated, validated in a second migration, then the narrow one dropped.
  - A player holds a set's member when they hold, with quantity above zero, a card-season of that member's card in any season. Holdings stay one row per card-season (AD-6): the minted season is the copy's edition. Readers use one of two measures, neither filtered by season: games, through `Game::HeldGames` (distinct games at their best minted rarity: the collection tile, the total counter, set progress, the album, and the tier pass, which shares its SQL), and copies (quantities per minted rarity across editions: the rarity counter and AD-23's counts before opening). The rarity legend (CAP-6) counts editions, one card-season each (author, 2026-10-30): its season row reads the published season's card-seasons of each rarity and those the player holds; its overall row reads the card-seasons of every published season at their minted rarity and those held; a draft season and a tribute season (AD-33) count in neither. Its totals count editions, so they differ from the top bar's game counter by design.
  - The retired kinds (`publisher`, `tome`, `best_of_year`) are removed once, before the public launch, by a migration that deletes their sets, memberships, tiers and completion rows in every season, then narrows the set kind check to the five kinds; production never held them. A season published with them (staging's first) keeps its card-seasons with no set and no main theme; nothing rebuilds a published season's sets.
  - A card's identity (texts, publisher, developers, franchises, release date, store and image URL) is shared by its seasons and follows Steam: it is refreshed by the import (`Catalog::UpsertDraftCard`), by AD-19's image refresh, and once by the backfill of developers and franchises from the stored Steam items, nothing else.

### AD-6 — Owned cards are counted, not listed `[ADOPTED]`

- **Binds:** CAP-4, CAP-6, CAP-8, CAP-11, CAP-29, CAP-30
- **Prevents:** a table growing by billions of rows; two models of ownership.
- **Rule:** A player's cards are one row per player and card-season, with a `quantity` and a `reserved` count. There is no row per copy. Database check constraints keep `quantity >= reserved >= 0`. An operation that touches several of these rows locks them in ascending order of player then card-season.

### AD-7 — Packs are pre-drawn `[ADOPTED]`

- **Binds:** CAP-4, CAP-5, CAP-12, CAP-16, CAP-23, CAP-61
- **Prevents:** draws at click time, per-player scheduled tasks, several ways of granting a pack, and an earlier edition drawn after a publication.
- **Rule:**
  - A player's bank holds ten pre-drawn regular packs, each with its cards and an availability time. Pack credit is read from those times; no task runs per player. A new player's ten packs are all available at once.
  - Each pack kind (regular, daily bonus, weekly reward, duel, the war and Pixel capsules of AD-76 and AD-85, and the two mission capsules of AD-88) fixes its card count and its odds table: 5 cards at the published odds for a regular pack, 3 at the bonus odds for the daily bonus and the duel capsule (AD-57).
  - A new player's bank is filled by a `Game` handler reacting to `Accounts::PlayerRegistered`, with the first-session guarantee of the spec.
  - A replacement pack becomes available ten minutes after the latest availability time in the bank, or ten minutes after the opening when the bank was full.
  - `Game::OpenPack` takes the player's bank lock, consumes the oldest available pack of the requested reserve, credits its cards, publishes its event, and, for a regular pack, draws its one replacement in the same transaction (`Game::TopUpBank`) at once from the in-memory pool. A bank already short of ten, left so by openings while no season was published, stays short: an opening never fills it. The only other drawer is `Game::HealBanksJob`, which, when a season is published, gives every short bank all its missing packs at once, available at once, and redraws every unopened pack of an earlier season in the published one, with the same kind, odds, guarantees and availability time, one player per transaction under the bank lock.
  - A draw picks the tier by the pack kind's odds, then a card uniformly within the tier, with secure randomness, from an in-memory list of the published season.
  - Every pack whose kind is not regular belongs to the special reserve, which has no cap: claiming the daily bonus or a goal reward never fails for a full reserve (author, 2026-10-28). The regular reserve keeps its cap of 10 and its replacement of an opened pack. The bank lock still serialises claims and openings.
  - The reserves shown to the player are the available unopened regular packs and, apart, the available unopened special packs as one total; the hub, the top bar and the pack screen read both from one query.
  - `Game::OpenPack` takes the reserve it is asked for, regular or special, and consumes its oldest available pack, whatever the origin of a special pack; the origin is data the pack screen reads to name and colour the capsule, and there is no intro.
  - The reveal is a browser animation. The server keeps no flip state; it records only, once the reveal ends, how the pack was revealed (AD-37).
  - Opening reads a pre-drawn pack and writes at most 5 counted rows; its handlers stay within the spec's 200 ms p95, measured on `POST /packs` before launch.

### AD-8 — Trades reserve the offer `[ADOPTED]`

- **Binds:** CAP-10, CAP-11
- **Prevents:** a card promised twice; partial transfers; one-way transfers; deadlocks; a friend freezing a player's cards; a repeated send creating a second trade; two unsent edits overwriting each other.
- **Rule:**
  - A friendship is one row per pair, the lower player id first, unique. It exists once an invitation is accepted. An invitation (by link or by friend code) is pending, accepted or ignored; accepting creates the friendship in the same operation. Each player has a short random friend code in `Game`, never derived from an id.
  - Every trade operation requires the two players to be friends and neither to be private (AD-13's `open_to_friends?`).
  - Two friends may have any number of open trades at once (author, 2026-10-31); reservations and the acceptance check keep a card from being promised twice across them. `Game::ProposeTrade` refuses, under the two bank locks, a proposal whose offer and request equal those of an open trade the same player proposed to the same friend (`Failure(:trade_already_sent)`), so a repeated send creates nothing.
  - The browser keeps two kinds of unsent edits: one new-proposal draft per friend, keyed by the player's token then the friend's token, and one counter draft per trade and proposal, keyed by the player's token, the trade's token and the proposal's expiry. "ÉCHANGE" and "ÉCHANGER" open the friend's stored new-proposal draft, empty when there is none, never an open trade. A send from the board forgets that draft; a send from a suggestion row leaves it.
  - A proposal holds an offer and a request, at most 4 distinct card-seasons per side, each with a quantity. At every send, proposal or counter-proposal, the request holds at least one card; the sender's offer may be empty, which leaves the other player to choose (the open request). An empty offer reserves nothing.
  - Only the current proposal's offer is reserved: sending it raises `reserved` on the sender's rows, up to `quantity - reserved`. A counter-proposal releases the previous offer and reserves the new one, then hands the turn over. Declining, cancelling and expiry release the offer.
  - Acceptance is one transaction: it refuses a proposal past its expiry, locks both players in the order of AD-10, refuses, on the locked trade after the current-terms check, a trade with an empty side, checks that the requested cards are still free, moves both sides and closes the trade. No card ever moves one way.
  - A proposal expires 7 days after it was sent; a periodic job closes expired trades, one trade per transaction.
- **Costs:** the per-pair partial unique index on `game_trades` is dropped, concurrently, in its own migration; `Game::ProposeTrade` neither checks nor expires a pair's trades (its `trade_already_open` refusal, the new-trade redirect and their locale keys go); `OpenTradesByFriend` stops mapping a friend to one trade; the trade actions on the friend row, the friend profile and the public profile open the friend's new-proposal draft; the remove-friend dialog counts the open trades it cancels.

### AD-9 — No row is written by every player `[ADOPTED]`

- **Binds:** CAP-6, CAP-12, CAP-13, CAP-16, CAP-17, CAP-21, CAP-23
- **Prevents:** lock queues on a hot row.
- **Rule:** Shared figures are derived from per-player rows. Uniqueness is left to the database: one daily-bonus row per player and UTC day, one first-discovery row per card-season, one reward row per player and week, one set-tier row per player, set and tier, one unlock row per player and card back. The last season whose allocation a player received and the last one they saw are on their `game_player_states` row, as season numbers; null means none.

### AD-10 — Events are the only bridge to derived data `[ADOPTED]`

- **Binds:** CAP-6, CAP-12, CAP-13, CAP-14, CAP-17, CAP-19, CAP-20, CAP-21, CAP-22, CAP-23, CAP-31, CAP-32
- **Prevents:** a feed, gauge, unlock or achievement computed three different ways; personal data frozen in a log; a race or a duplicate aborting an opening.
- **Amended 2026-11-20:** the lock order places buy orders, Archive stock rows and capacity rows (market volume).
- **Amended 2026-12-02 (social release):** the lock order places squad rows and war rows, a player's `accounts_players` row where an operation rechecks standing, and a step a handler calls publishes no event of its own.
- **Amended 2026-12-08 (lanes duel):** seum rows leave the lock order (AD-68 is retired); a duel's placements are inserted under the duel lock and never locked themselves.
- **Amended 2026-12-09 (author ratified):** a data-protection purge may rewrite an event's metadata, and `Game::OpenPack` also publishes one `Game::CardDiscovered` per first discovery.
- **Rule:**
  - An operation that changes state publishes one primary Rails Event Store event inside its transaction; an operation that changes nothing publishes nothing, and housekeeping writes (last seen, the NOUVEAU watermark) publish none. Events are never modified, except by a data-protection purge of personal data from their metadata, run as a migration (the request's IP address was removed once, 2026-10-09).
  - An operation that raises a player's quantities then inserts a set-tier row (unique per player, set and tier) with `ON CONFLICT DO NOTHING` for each tier of a published-season set whose required count the player now holds, counting any edition of each member (AD-5); it finds those sets through each credited card's card-season in the published season, so an earlier edition received by trade crosses current tiers. Each new row records once how it was reached (a pack, a trade or the allocation): the opening's response and its replay read the rows of that pack, the allocation screen reads the allocation's rows, the season recap reads the rows reached in play. Each new row publishes exactly one event: `complete` publishes `Game::SetCompleted`, any other tier `Game::SetTierReached`. Every set has a `complete` row, at 100 % of its cards, after its other tiers. A tier once reached stays reached when cards leave. `game_set_tiers` replaces `game_set_completions`, with no backfill. A tier row's season is its set's season: that is the tier's mark. Sets of earlier seasons earn no new tier. Achievements that count sets (first complete set, three complete sets) count distinct set kind and key; those that count cards count games (AD-5). `Game::OpenPack` also publishes one `Game::CardDiscovered` for each card whose first-discovery row it inserts, as it publishes one event per new tier row.
  - `Game::ReceiveSeasonAllocation` runs once per player and published season. It inserts the tier rows the player already meets in the published season's sets, records the received season even when nothing is carried, and publishes one `Game::SeasonAllocationReceived` carrying the inserted rows; the carried rows publish no `Game::SetTierReached` or `Game::SetCompleted`. The card back and achievement handlers answer it; the feed handler does not. A player with no holding from an earlier season receives nothing.
  - Every operation that raises a player's quantities (`Game::OpenPack`, `Game::AcceptTrade` for both players, and a market settlement for the winner, AD-45) reads the published season once, right after its bank locks, and passes it to the receipt, the draw (`Game::DrawPool` for that season), the tier pass and its response. It then receives each player's pending allocation as a step of its own transaction, before any credit, so it celebrates only the tiers it crosses itself; the allocation's event precedes the caller's. The received season is checked under the bank lock, so concurrent operations receive once.
  - The allocation is received and seen apart. While the player's last seen season is below the published one and they hold a card-season of an earlier season, the hub and the booster page redirect to the allocation screen (a GET that writes nothing, AD-11, reading this check from the primary); the screen's POST receives the allocation if still pending and marks it seen, a housekeeping write that publishes nothing.
  - A handler runs in that transaction, never publishes an event (a step it calls, such as `CancelOpenTrades`, `DropFriendsAndTrades` or `Game::Squads::RemovePlayerFromSquad`, publishes none either: the outer operation's event is the one event, and its subscribers re-read what changed), and writes only rows of that player or new rows: a feed entry, a weekly contribution, an achievement, a card back unlock, the player's latest activity. Unique rows are inserted with `ON CONFLICT DO NOTHING`; a duplicate never fails the operation.
  - Lock order inside a transaction: a player's `accounts_players` row `FOR SHARE` where an operation rechecks that player's standing (before every other lock, since the Accounts transaction that publishes the change already holds it), then each player's advisory lock (`Game::BankLock`) in ascending player id, then squad rows in ascending id, then war rows (a war, its sides, its roster rows) in ascending id, then trade rows in ascending id, then market listings in ascending id, then a duel row, then its seats and stakes, then decks and their cards, then holdings in ascending player then card-season, then buy orders in ascending id (AD-58), then Archive stock rows in ascending card-season (AD-60), then the players' `game_player_states` rows, then the player's capacity rows (AD-62), custom sets and their games, then the edition price rows in ascending card-season, then market wallets in ascending player id. Holdings and player states are both taken under the bank lock, so either may come first. A duel operation takes the bank locks of both seated players first, a removed player's skipped; `Game::Market::Ledger.post` runs once per transaction, last.
  - Totals across players (the gauge) are summed by one periodic job.
  - State tables are the truth; events are not replayed to rebuild them.
  - Events carry identifiers only. Deleting an account anonymises the player record.
  - When the dependency direction forbids a call, a pack reacts to another pack's event.

### AD-11 — A separate read path `[ADOPTED]`

- **Binds:** CAP-6, CAP-7, CAP-8, CAP-13, CAP-18, CAP-21, CAP-23, CAP-33, CAP-34
- **Prevents:** a rewrite when a read replica is added.
- **Rule:** Requests that only read and tolerate a second of delay run under the database `reading` role, declared from the start and pointing to the primary. A GET never writes the primary: it runs with writes prevented, and a write a page needs after rendering (the NOUVEAU watermark) is a separate POST to an operation. Enqueuing a job is not a write to the primary.

### AD-12 — Backends are swapped by configuration `[ADOPTED]`

- **Binds:** all
- **Prevents:** code tied to one queue, cache or pub/sub product.
- **Rule:** Jobs go through Active Job, caching through `Rails.cache`, real time through Turbo Streams. No code calls Solid Queue, Solid Cache or Solid Cable directly. Recurring schedules are configuration, not code.

### AD-13 — Broadcasts are batched and leave after commit `[ADOPTED]`

- **Binds:** CAP-8, CAP-10, CAP-11, CAP-12, CAP-13, CAP-20, CAP-31, CAP-33
- **Prevents:** broadcasts of uncommitted state; one message per event at high load; a per-friend fan-out; a hidden player shown.
- **Amended 2026-12-09 (author ratified):** the private stream also keeps the player's own screens current: balance, daily bonus, seen marks, market lines, duel turns and a friend removed.
- **Rule:**
  - Jobs are enqueued only after their transaction commits (`enqueue_after_transaction_commit`). Broadcasts are sent by a job, never inside a transaction. The gauge is broadcast about every ten seconds; feed entries leave in small batches. Feed and gauge streams are public. The choice of what enters the feed lives in `Game::FeedEntry`'s `record_*` methods, called by thin handlers. A set feed entry names the player, the set (season, kind, key) and the tier, with no pack or card.
  - Each player has one private Turbo Stream, named by an opaque random key held in `Accounts` and rotated on ban and deletion. It carries only what calls for an answer or keeps the player's own screens current: trade proposals, their state changes and the trade seen mark; friend invitations and a friend removed; duel challenges, shots and reminders, and their outcomes (AD-55); outbid and other market notices (AD-44); the player's own PiCoin balance, which the market, order, wanted-table, Archive and slot events change; the daily bonus; a finished mission (AD-87); and achievements and card backs unlocked outside an opening. The cable connection identifies the player from the session and refuses a banned one.
  - The feed's Friends tab and friends' presence are read when the page renders; nothing is broadcast to every friend.
  - Every surface that names a player beside their cards asks one question, `Game::Visibility.visible?(viewer, owner)`, at render or at broadcast; nothing is stored on the entry. Public surfaces show an entry only if every player it names is public and not banned or deleted, name-only surfaces excepted (AD-49); the Friends tab also shows friends-only friends.
  - A second question, `Game::Visibility.open_to_friends?(player)`, is false for a private player (and a banned or deleted one). Trades (AD-8), presence (AD-24), duels (AD-54) and the trade and duel actions on the friend row and friend profile ask it; nothing else needs it, since `visible?` already hides a private player from friends.

### AD-14 — Identity and access `[ADOPTED]`

- **Binds:** CAP-1, CAP-8, CAP-14, CAP-15, CAP-18
- **Prevents:** a second sign-in path; an unprotected mutation; a ban that takes effect late; a private profile shown; data left behind by a deletion.
- **Amended 2026-12-08:** brought in line with the code: a removed player's duels end through `LoseByRemoval` and a private player's challenges through `EndChallengesOf`; the seum rows leave the deletion list (AD-68 retired).
- **Amended 2026-12-09 (author ratified):** sign-in is no longer Steam only: AD-34 makes each provider an identity. The session carries technical marks beside the player id.
- **Rule:**
  - Sign-in is Steam through OmniAuth and `omniauth-openid` (the Steam-specific verification lives in `Steam` and hands a Steam id to `Accounts`), or Discord, Google, Apple or an email code proved by Clerk (AD-34). The only link to Steam is Valve's official sign-in image. Signing in and out are full page loads.
  - The session is an encrypted cookie holding the player id and short-lived technical marks, none of which is read for a decision about the player: when their presence was last noted (AD-24), a nonce binding a sign-in or a Steam link to the browser that began it (AD-34), and a push device mark. Each request reloads the player and checks the ban.
  - Every controller action has a Pundit policy; a signed-out player is refused with `sign_in_required`. A record owned by a player is found through a query scoped to the current player (`TradesOf.find(current_player, token)`), so another player's token is a not-found; the policy only gates the action. Every `Game` operation acts for one player given as input; work over many players is a job running that operation once per player, or an `ApplicationOperation` that writes only rows belonging to no player.
  - Roles: signed-out visitor, player, moderator, administrator.
  - Profile visibility is public, friends only or private, stored in `Accounts`. The profile policy and AD-13's visibility questions combine it with `Game`'s friendship query. Setting it to private publishes `Accounts::VisibilityChanged`; `Game` handles it by cancelling the player's open trades and releasing their reservations under AD-10's lock order (bank locks of both players in ascending id, taken before any trade row), (an open challenge to or from them ends through `EndChallengesOf`, as a lapse does, releasing its stakes (AD-67); a duel already started goes on, and a ban ends it as the banned player's loss through `LoseByRemoval`, AD-56), and `PlayerStream` tells the partners, as it does for a deletion.
  - Deleting an account publishes `Accounts::PlayerDeleted`; `Game` handles it by cancelling open trades, releasing reservations and dropping friendships, invitations, set tiers, card back unlocks, custom sets with their games (the Steam library list included), active goals, decks, duel notices and its private key; before deleting holdings it settles the player's staked duels and ends their staked challenges (AD-67); every other duel in progress ends at once as the player's loss (AD-56), the finishing step nulls a deleted seat's player, and the handler nulls the player on seats of duels already finished, so the opponent's history reads "anonyme". First discoveries keep their player, so the card's first discoverer reads as anonymous (AD-49). AD-46 takes the player out of the market. A ban hides the player everywhere through AD-13. The data export is assembled in the web layer from `Accounts` and `Game` queries, custom sets, the Steam library list, active goals, decks and duel history included.

### AD-15 — No internal id in a URL `[ADOPTED]`

- **Binds:** CAP-6, CAP-7, CAP-8, CAP-9, CAP-10, CAP-27, CAP-33
- **Amended 2026-10-30:** the preview carries a generated image (AD-39); custom sets have tokens.
- **Prevents:** counting or enumerating players; a share link exposing its sharer.
- **Rule:** Players are addressed by a random token, cards by a slug, packs, invitations, custom sets and share images by a token, game sets by season number, kind and key. Database ids never appear in URLs, HTML, JSON, DOM ids or stream names. The share link addresses a card-season and never a player; its page and its preview image show the card only, and its preview carries the title, the rarity and, once rendered, the image of AD-39.

### AD-16 — Server-rendered pages, Hotwire only `[ADOPTED]`

- **Binds:** CAP-4, CAP-5, CAP-11, CAP-20, and every screen
- **Prevents:** a second view layer in the browser; a card face drawn two ways; markup built by script; game state held only in the browser; a screen reaching into the page chrome.
- **Rule:**
  - Pages are rendered by Rails with ViewComponent and Hotwire, with no client-side view library. The server renders all markup. Markup that appears later arrives by Turbo Frame, by Turbo Stream, by a server-rendered `<template>` cloned by a controller, or as server-rendered HTML inside a JSON answer. Only the opening exchange (AD-23) and the trade faces batch carry HTML in JSON, and one shared helper in `app/frontend/lib` places it unchanged as a `<template>`'s content, cloned like any other. Script builds no other markup, except decorative `aria-hidden` nodes (glitter, effect layers) and canvases. Chart.js is the one chart library and draws only inside a canvas (AD-51).
  - A card face has one renderer: the card ViewComponent. The booster receives faces as server-rendered HTML and draws only the back, the flip and its choreography. Server HTML carries no `style` attribute; dynamic values are set as custom properties by a controller.
  - What the game must remember changes only through a server endpoint that runs an operation. Only the state of an interaction in progress (an opening charging, a card turning, a banner showing, a zoom, a navigation lock) lives in the browser, in a TypeScript module in `app/frontend/lib` that touches no DOM and is tested by Vitest; browser storage (the trade draft) is read and written only by such a module.
  - Behaviour lives in named Stimulus controllers written in TypeScript (`card-art`, `tilt`, `starfield`, `countdown`, `ticker`, `dialog`, `toast`, …). A controller is thin: it turns a DOM event into a transition of its module and reflects the result in the DOM; CSS and the Web Animations API draw. A rich screen is built as AD-30 says.
  - A screen talks to the page chrome (top bar, tab bar, toasts) only through typed `gameble:*` DOM events (for example `tier-revealed`, `bank-changed`, `navigation-locked`, `trades-updated`), all declared in one TypeScript file. No `gameble:*` event carries a screen's own traffic.
  - The filter client, tilt, reduced motion and `t()` are shared modules in `app/frontend/lib`.
  - There is no client-side router and no global client store.
  - Styles are plain CSS; the tokens of `DESIGN.md` are CSS custom properties.
  - The booster and the trade board, first built as React islands, leave React as AD-31 says.

### AD-17 — The image filter is a standalone package `[ADOPTED]`

- **Binds:** CAP-5, CAP-6, CAP-7, CAP-8
- **Prevents:** several implementations of the card art treatment; code that cannot be published; the filter blocking the opening animation.
- **Rule:**
  - Pixelation and reduction to 32 colours by median cut, without dithering, come from `pixelcrush`, the author's npm package (published from github.com/theiereman/pixelcrush), with no dependency on gameble. Cropping to the art box (anchored at 42 %), pixelation at 2 CSS px per art pixel and the card-art worker live in `app/frontend/lib/card_art`.
  - The filter runs in a Web Worker with `OffscreenCanvas`, lazily, with 2 to 4 jobs at once. One palette per game is computed from the largest size needed and reused at every size. A browser without these APIs (public pages are open to older browsers) gets the cover pixelated without palette on the main thread.
  - Filtered bitmaps are kept in a bounded in-memory cache and closed when evicted. Images are loaded from Steam's CDN, never stored, never in a service worker or browser storage, and no palette or other image-derived data is stored server-side, except the share preview image of AD-39 (amended 2026-10-30) and the Daily Pixel steps of AD-83 (amended 2026-12-15).
  - **Amended 2026-12-27 (asked for by the author):** the Légendaires' art is the exception to "loaded from Steam's CDN, never stored". Each of the 125 is cut by hand into planes, one PNG per game in `app/frontend/images/card-planes/` with its depths in `config/card_planes.json` (125 × 128 art pixels per plane, 8 of them margin). A Légendaire with planes draws them on every card face, so a cover changed on Steam no longer changes that card; `CardPlanes` decides which cards have them. The worker resamples the planes to the face's size, without a new palette. They lean with the card on the l and xl faces and in the capsule reveal, on one canvas redrawn only while the card tilts. Thumbnails outside a card face, the share image and the Daily Pixel steps still read the cover.
  - Image requests carry no added header and no referrer. A CORS failure is retried once on the main thread with a plain image and drawn pixelated without palette; a failure is not cached for the session.
  - A decoded image under 300 × 450 or whose grey tones are nearly uniform counts as missing; legitimate grayscale covers remain valid.

### AD-18 — One place for copy `[ADOPTED]`

- **Binds:** all
- **Prevents:** strings translated in two places; a locale shipped incomplete; plurals or numbers formatted per screen.
- **Rule:**
  - All interface copy lives in Rails locale files, in French and English, and follows `brotherhood-tone.md` (copy says "vous"; the back-office's French is not bound by it, since only staff read it). The interface says "booster", "réserve" and "objectif communautaire"; code and docs keep pack, bank and weekly goal. The locale is the first segment of the URL. Card text and the roadmap's wording per locale live in `Catalog`. CI fails on a key missing in either locale.
  - Copy is rendered by the server. A fixed string a screen switches between is rendered in each of its variants and shown by CSS from the screen's `data-*`. Only a string that takes a count or a value at run time is composed in the browser: its templates, with `zero`/`one`/`other` forms and named `%{…}` placeholders, reach the controller that composes it as a Stimulus value, read by one shared `t()` that applies Rails' plural rule and falls back to `other`. A rich screen's templates live under one scope, `<screen>.strings`, and reach its root alone.
  - Strings are stored in natural case; uppercase is applied by CSS. Numbers are formatted by one helper on each side that groups digits with U+00A0.
  - Relative times are server-rendered `<time>` elements refreshed by a Stimulus controller.

### AD-19 — The import is a separate, resumable process `[ADOPTED]`

- **Binds:** CAP-2, CAP-3
- **Prevents:** play depending on Steam; an import that cannot be watched or resumed; covers dying between seasons.
- **Rule:**
  - The import reads the keyed Steam Web API only (`GetAppList`, `GetTagList`, `GetItems`), with the key from the environment; the keyless store API is not used. Every season re-imports every game, with card text per UI language.
  - A run that ends its cards pass is `ready`, waiting for promotion; one run waits at a time (a partial unique index), and while it waits no import starts and the season is not published. Promoting it makes it `promoted`; discarding it, or abandoning a failed run, deletes its staged rows and abandons it. A rescore reopens the latest completed or promoted run and stages a new batch from the stored Steam data, reviewed and promoted like an import; a failed run keeps its staged rows so a resume continues.
  - Import jobs run on their own queue with one throttled worker, resume after interruption, and write idempotently. An administrator starts a run by hand. Each run has a record with its step, counts and errors, shown in the back-office.
  - The cover address is the `library_capsule` asset built from `GetItems`' `asset_url_format`; a game without one is excluded.
  - A weekly recurring job on the same queue re-reads `GetItems` for the published season's cards and replaces an `image_url` only with a new valid address, through a dedicated `Catalog` operation; it never clears one.

### AD-20 — Proven gems first `[ADOPTED]`

- **Binds:** all
- **Prevents:** each session re-implementing a solved problem its own way.
- **Rule:** Use a long-proven, maintained gem when one fits. Write custom code only when none does. A new dependency is added to the Stack table with its version.

### AD-21 — One image, separable processes `[ADOPTED]`

- **Binds:** all
- **Prevents:** deployment choices that block scaling out; downtime at deploy.
- **Rule:**
  - One container image runs as web, general jobs and the import worker. Kamal 2 deploys them. At the start general jobs run inside Puma (`SOLID_QUEUE_IN_PUMA`); moving them to their own process is configuration.
  - App instances are stateless. Configuration comes from environment variables only; production refuses to boot without a valid `PUBLIC_URL`.
  - Web answers a health check at `/up`; web and job processes drain on `SIGTERM`.
  - PostgreSQL has four logical databases: primary, queue, cache, cable. Each can move to its own server.
  - Nothing slow runs on `default`: share image renders run on `share_images`, and the calls to Claude, GitHub and Clerk run on `external`, which shares that one thread because a worker costs 14 of the 80 connections (`config/queue.yml` lists them); Steam calls run on `import` and `steam_library`, both served by the import worker's single thread (`config/queue_import.yml`). `CardShareImageJob`, built on `default`, moves to `share_images`.
  - Files are Active Storage attachments; only AD-39's share images exist. Today they sit on the `local` disk service under `/rails/storage`, the `gameble_storage` volume of each destination. The author's S3-compatible object storage is the chosen target (2026-10-30): one private bucket per destination, its credentials in `.kamal/secrets.<destination>`, the disk service kept in development and test. The images are derived data, so moving copies no file: the service changes and `CardShareImage::RENDER_VERSION` is bumped.
  - Every schema change is expand/contract; `strong_migrations` refuses a migration that would block the database.
  - Cloudflare sits in front. Sentry receives errors. Backups exist before launch.
  - Environments are Kamal destinations sharing `config/deploy.yml`: `staging` (test.gameble.net) and `production` (gameble.net), each on its own home lab LXC reached only through a Cloudflare Tunnel: `cloudflared` on the LXC forwards to kamal-proxy, Cloudflare terminates TLS, no inbound port is open. Kamal's SSH goes through the same tunnel (`ssh-staging.gameble.net`, `ssh.gameble.net`), guarded by Cloudflare Access. Each has its own servers, host, `PUBLIC_URL` and `.kamal/secrets.<destination>`; both run `RAILS_ENV=production` with `assume_ssl` and `force_ssl`.

### AD-22 — What CI refuses `[ADOPTED]`

- **Binds:** all
- **Prevents:** untested rules in a language without static types.
- **Amended 2026-12-09 (author ratified):** the `Friendship` reference check belongs to the social release.
- **Rule:** Tests are Minitest with fixtures. Each operation is tested for success and for every failure. The draw has a statistical test against the published odds. Each policy is tested, including for the signed-out visitor. Each key flow of `EXPERIENCE.md` has one end-to-end test. CI fails on a test failure, a pack boundary violation, a missing translation, an unsafe migration or, from the social release (AD-71), a reference to `Friendship` outside `Game::Connections` and the friendship operations.

### AD-23 — The opening exchange `[ADOPTED]`

- **Binds:** CAP-4, CAP-5, CAP-6, CAP-20
- **Prevents:** each session inventing its own opening request; a lost response costing a reveal; a double activation opening two packs.
- **Amended 2026-12-09 (author ratified):** the response no longer carries an unlocked card back, and the request and its failures name the reserve and the special pack.
- **Rule:**
  - The booster sends `POST /:locale/packs` as JSON with an idempotency key generated per activation, the `reserve` it opens from (`standard` or `special`) and, to open one given special pack, that pack's `pack` token, and locks its trigger until the answer.
  - Success returns the pack's kind and its 3 or 5 cards in drawn order (each as its `CardComponent` faces, one per size the booster's layouts show, plus slug, tier and cover URL), the bank count and availability times, the server time, the pack's card back, the per-tier counts before the opening, the set tiers reached and sets completed by it (each with the set's kind, key, name and tier). A card back unlocked by the opening reaches the player on their private stream (AD-13, AD-25).
  - Failure uses the JSON error convention with the codes `no_pack_available`, `pack_not_available`, `invalid_reserve`, `invalid_idempotency_key`, `throttled`, `sign_in_required`.
  - The key and the active card back, with the season mark it wears, are stored on the opened pack; the key is unique per player. A repeated key returns that pack as it was opened, before any throttle or availability check, and opens nothing more.
  - The opened pack's page (`/:locale/packs/:token`) stays as "mon dernier booster": cards face up, no reveal.
  - When the last card is face up, the booster sends `POST /:locale/packs/:token/reveal` with the mode: `all` when "Tout révéler" was used at all, `one_by_one` otherwise. It is accepted only for the player's most recently opened pack while its mode is null; a repeat answers success and changes nothing; it answers no content (amended 2026-10-30).

### AD-24 — Presence is read, not tracked `[ADOPTED]`

- **Binds:** CAP-21
- **Prevents:** presence drifting after a crash or a deploy; a write inside a GET; presence pushed to every friend.
- **Rule:**
  - "Last seen" is `last_seen_at` on the player's row in `Accounts`. A request enqueues a job that updates it, at most about once a minute per player. "Online" means seen within a short window.
  - The activity shown ("Ouvre un booster") is the player's latest game action and its time, written by a `Game` handler on the player's `game_player_states` row from the events of AD-10, and shown while recent.
  - Presence is not built on Action Cable connections. It is read when the friends page or menu renders (AD-13). Whether a friend can receive a duel challenge is a separate, stricter question (AD-55). A private friend's presence is never read: the row says "profil privé" and the online count skips them.

### AD-25 — Card backs live in code `[ADOPTED]`

- **Binds:** CAP-20, CAP-22, CAP-23
- **Prevents:** two catalogues of backs; unlocks granted from several places; a back or a title duplicated per season.
- **Amended 2026-11-23:** profile titles leave this decision: they are job titles on stored grades (AD-64). Menu themes and the active theme stay as written.
- **Amended 2026-12-07:** a menu theme per theme set, held on that set's `complete` row, replaces the themes held on counts of 3, 10 and 25 complete sets (author).
- **Amended 2026-12-07:** the active menu theme moves from `game_player_states` to the player's own row, beside the other display settings, so that no page reads it with a query of its own; that it is held is checked when it is chosen, not at each render (author).
- **Amended 2026-12-07:** a theme's colours are no longer derived from its set's back: one hand-composed scheme per theme key, turning every colour token but the rarities' and the goals' (author).
- **Amended 2026-12-09 (author ratified):** unlocks go through a job and there is no group operation; an unlock is announced on the private stream only; the active back also shows on the flip side of its owner's profile stage, public profiles included (author, 2026-12-09).
- **Rule:**
  - The back catalogue is one constant in `Game`: each back has a key, an exported asset file and an unlock rule. Adding a back is a commit. A set's back unlocks on that set's back tier, once: in each season, the first of the set's tiers whose required count is at least half its distinct cards (`gold` in seasons published before the table). The seasons it was earned in are read from the player's rows of that tier of that set, and the active back records the season whose mark it wears.
  - Menu themes (CAP-22) are read from the player's set-tier rows, not stored as unlocks: one theme per theme key of the back catalogue, held when the player has a `complete` row for a set of kind `theme` and that key, in any season. The active menu theme is a display setting on the player's row in `Accounts`, read with the player on every request: `Game` checks that the theme is held when the player chooses it and writes it through `Accounts`' settings operation in the same transaction. A `complete` row is deleted only with the account, so the choice is not checked again at render; a stored key outside the catalogue reads as the default theme. A theme's colour scheme (the hue of its accent, the tint of its grounds and the hue of its primary button) is one constant in code keyed by theme key, composed by hand; the export script turns every colour token but the rarities' and the goals' by it into a generated stylesheet, contrast checked over every key. The layout names the active theme on the root element; server HTML carries no colour. Profile titles are AD-64's.
  - Unlocks are rows per player and back, unique. The active back is a column of the player's `game_player_states` row. Every account has `standard`.
  - Unlocks are written only by `Game::UnlockCardBack`, which publishes `Game::CardBackUnlocked`. The `Game` handlers of the events that can earn a back enqueue `Game::GrantCardBacksJob` after commit; the job computes what the player has earned and calls the operation once per back, one transaction each. A release that adds a back runs `Game::BackfillCardBacksJob` as a data step; its grants are retroactive (no toast).
  - An unlock is announced on the player's private stream (AD-13); a retroactive grant is not announced.
  - The active back shows on its owner's face-down cards at opening, as stored on the pack, and on the flip side of the showcase of the owner's profile, public profile included (author, 2026-12-09); never on the detail of a card nor on another player's cards in a trade, the market or a duel.

### AD-26 — NOUVEAU is a watermark `[ADOPTED]`

- **Binds:** CAP-6, CAP-11
- **Prevents:** a write per card seen; a write inside a GET; cards marked new by a reservation.
- **Rule:**
  - A holding has `last_gained_at`, set only when its quantity rises. The player's `game_player_states` row holds a "collection seen up to" watermark.
  - A holding is new when its quantity is above zero and `last_gained_at` is after the watermark.
  - Only the player's own collection page, once rendered, posts the largest `last_gained_at` it showed to an operation, which keeps the greater of that and the current watermark (AD-11).

### AD-27 — Layout, motion and assets `[ADOPTED]`

- **Binds:** every screen
- **Prevents:** layouts guessed from the mocks; navigation motion fighting Turbo; unbounded animation cost; procedural art at runtime; a CSP that blocks the app.
- **Amended 2026-12-08 (lanes duel):** the duel board is the one screen that fits the viewport instead of scrolling, and it has no landscape layout of its own (author).
- **Amended 2026-12-09 (author ratified):** the policy names its third-party origins.
- **Rule:**
  - Nothing is scaled. The document scrolls, with the top bar and the ticker; the phone tab bar is fixed with safe-area padding. Breakpoints are 720, 900 (the booster's narrow row) and 1180 px, content is capped at 1280 px, the phone is a column of at most 480 px with `viewport-fit=cover`, and the body clears the side safe areas. No orientation is locked, in the manifest or in the native apps: a phone held sideways takes the layout of its width, the duel board included. The duel board is the exception to scrolling: from 360 × 640 CSS px it fits the viewport, each side pinned and the lanes taking the room left; below that size it scrolls.
  - Screen changes use View Transitions through Turbo's `view-transition` meta tag, rendered only when motion is allowed. Phone sub-views are Turbo Frames that advance the URL, wrapped in a View Transition by one Stimulus controller. The star field, scanlines and vignette are `data-turbo-permanent` and absent from the back-office. Lock-in animations are skipped on Turbo previews. Booster and trade pages are never cached by Turbo. Browser Back is always allowed.
  - "Animations réduites" is stored on the player in `Accounts`, mirrored in a cookie for signed-out visitors, follows the system by default, and is read through one shared switch by CSS and Stimulus; when on it stops the LIVE ticker and every looping or blinking effect.
  - Infinite animations animate only `transform` or `opacity`; animation loops stop when nothing moves or the page is hidden; at most six infinite animations show at once on a phone view, not counting a Légendaire's glitter, which twinkles in three stepped opacity animations per face and only on faces in the viewport; offscreen grid cards use `content-visibility: auto`. Listeners and timers are removed on disconnect or cleanup. Mocks are a reference, never source.
  - Pixel-art assets (backs, canister, icons, avatars, planet, logo) are exported once by a script to static files under `app/frontend/images/pixel/`.
  - Fonts are self-hosted subsetted woff2 files.
  - The production Content-Security-Policy has no inline script and `script-src 'self'` plus, for sign-in, the Clerk bot-protection origins and the Cloudflare analytics beacon, named in `config/initializers/content_security_policy.rb`; nonces cover styles only, except on the Mission Control Jobs pages of the back-office, whose own scripts carry a nonce; `img-src` and `connect-src` allow the Steam image hosts, `connect-src` the cable's `wss:` origin and also the Clerk API and probes and Cloudflare analytics; `frame-src` allows the Clerk bot-protection origins; `worker-src 'self' blob:`; `font-src 'self'` and `data:`. Development has its own policy for the Vite server. It runs report-only for one release first.
  - Supported browsers are Rails' `allow_browser :modern`, except the public pages a link can open.

### AD-28 — Reworking the first direction `[ADOPTED]`

- **Binds:** every screen built in epics 1 to 4
- **Prevents:** two interfaces maintained at once; screens restyled by sessions that disagree on the shell; built code left contradicting this spine.
- **Rule:**
  - One story replaces the shell first: tokens, fonts, layout, top bar, tab bar, toasts and base components. Screens are then reworked one at a time; in between a screen may show old content in the new shell. There is no feature flag and no second stylesheet.
  - Data changes follow expand/contract (AD-21): `dust_tier` leaves the card-season record; card-season numbers are added (AD-5); holdings gain `last_gained_at`; `game_player_states` is created and backfilled; tier code names become `common`, `uncommon`, `rare`, `epic`, `legendary` with integers 1 to 5 unchanged.
  - Built code brought into line: `Card.tsx` and the two-renderer preview give way to AD-16's single face; the daily bonus and the goal reward join an uncapped special reserve (AD-7); jobs enqueue after commit (AD-13); GETs run on the reading role with writes prevented (AD-11).

### AD-29 — The roadmap is staff data `[ADOPTED]`

- **Binds:** CAP-25
- **Prevents:** a generated roadmap every contributor must keep in step with the initiative; an automatic pass overwriting what staff wrote.
- **Amended 2026-12-09 (author ratified):** the roadmap is no longer generated from the epics.
- **Rule:**
  - `Catalog` owns the roadmap: its milestones and the player-facing stories under each, each with its wording in French and English, whether it is shown, its status (done, in progress, to come) and its position. The web layer reads them through `Catalog` queries and changes them only through `Catalog` operations, from administrator back-office pages. Staff write the whole roadmap, milestones and stories, in one back-office form; nothing is generated from the initiative.
  - A roadmap left stale is accepted: nothing in CI compares it with the initiative.

### AD-30 — Anatomy of a rich screen `[ADOPTED]`

- **Binds:** CAP-4, CAP-5, CAP-11, CAP-20: the booster, the trade board, and any screen whose behaviour spans several regions
- **Prevents:** two rich screens wired in incompatible Stimulus styles; one attribute written by two controllers; React's props rebuilt as one JSON value; a screen's layouts tripled in the DOM; interaction state erased by a morph.
- **Rule:**
  - A rich screen has one root controller named after the screen (`booster`, `trade-board`) on its root element, and child controllers named `<screen>-<part>`, one per region of markup. The root alone holds the instance of the screen's module, `app/frontend/lib/<screen>.ts` (state and pure transitions; helpers in `lib/<screen>_*.ts`): it applies every transition, runs every multi-step sequence and writes the screen's state on its own element.
  - A child reports an intent with `this.dispatch`, handled by a `data-action` on the root, and is driven only by the root through the root's outlets. Outlet selectors stay inside the screen's root and never reach the chrome; children never reference each other; a peer that may be absent is checked with `has…Outlet`; no outlet is kept past a disconnect. A `<template>` is a target of the controller that clones it.
  - State shows as `data-*` attributes, and as `hidden`, `aria-*`, focus and live-region text where accessibility needs them. Each attribute has one writer.
  - Initial state comes from the markup: scalar Stimulus values and `data-*` on targets. An `Object` value carries only string templates (AD-18).
  - A screen whose layouts differ in structure renders one tree holding every layout's elements. The root writes `data-layout` from AD-27's breakpoints through `matchMedia`, and changes it only when its module says the screen is idle; CSS draws each layout from it. A card shown at a different size per layout has one face per size as a `<template>`, and the root clones the one the layout needs.
  - A screen a live refresh can morph holds the refresh while an interaction is in progress (`data-live-refresh-hold`), and its root reapplies its state after a morph.

### AD-31 — The port off React `[ADOPTED]`

- **Binds:** CAP-4, CAP-5, CAP-11, CAP-20, the front-end toolchain
- **Prevents:** a feature built on a screen being ported; React and Stimulus side by side on one screen; system tests bent to fit a port; React leftovers in the toolchain.
- **Rule:**
  - The booster and the trade board, built as React islands mounted with Turbo Mount, are ported to AD-16 and AD-30. The trade board's port lands before the booster's starts, and the booster follows the conventions it set.
  - Until the last port lands, both screens take bug fixes only: no feature, in React or Stimulus, lands on either. A bug fixed in an island while its port is open is fixed in the port too, with a test.
  - Each screen is ported in one change that removes its island whole. No screen runs React and Stimulus side by side, and no `gameble:*` event bridges them; `trade-changed` and `trade-editing` leave with the trade board's port.
  - A port keeps its screen's system tests as they stand, selectors and wording included. It may only replace the island's code-loading failure test with the promise that remains (the form working without JavaScript) and rename locale scopes per AD-18.
  - The last port removes React, react-dom, `@types/react` and `@types/react-dom`, Turbo Mount (gem and npm), `@vitejs/plugin-react` and its `react()` plugin, `vite_react_refresh_tag`, the `react-jsx` compiler option, and the development policy's `'unsafe-inline' 'unsafe-eval'` scripts unless something else still needs them.

### AD-32 — Domains live under `app/domains` `[ADOPTED]`

- **Binds:** all
- **Supersedes:** the layout of AD-1 and AD-2, where each domain was a pack at `packs/<name>`. The reasons of both entries stand; only the place and the name change.
- **Prevents:** domain code split between a `packs/` tree and `app/`; a second naming for the same four units; autoloading that loads a domain twice or under the wrong constant.
- **Rule:**
  - Each domain lives at `app/domains/<name>/app/<kind>/<Namespace>/...`, its former pack tree moved down one level. Constants keep their names (`Accounts::Player`, `Game::OpenPack`).
  - `app/domains` is kept out of Rails' autoload roots by one line in `config/application.rb` (the exclusion of `domains` from the `app` path); each domain's `app/<kind>` directories are the roots, so no constant gains a `Domains::` prefix.
  - Packwerk names a package by its path, `app/domains/<name>`, and `packs.yml` lists `app/domains/*`. The dependency arrows of the diagram above do not change.
  - Settled by the author on 2026-10-27 after a trial that moved `accounts` with packwerk, Zeitwerk and the whole suite green.

### AD-33 — Exotic cards are a tribute season `[RETIRED]`

- **Retired (author, 2026-12-07):** the exotic cards will not be made and nothing was built on this rule. No season of kind `tribute`, no tier 6 and no `tribute` pack exist; the rule below is kept as a record and binds nothing.

- **Binds:** the exotic cards epic; a capability to add to the spec (author, 2026-10-29: the exotic tier, a drop of one in 10,000, the beta-builder capsule).
- **Prevents:** a second card table beside `catalog_card_seasons`; holdings, trades, showcases and reposts forked for people's cards; the five-tier checks leaking.
- **Rule (approved by the author on 2026-10-29, as the tribute season with exotic as a sixth rarity):**
  - The six cards are `catalog_card_seasons` rows of one permanent season of kind `tribute`, numbered 0, never the one `PublishedSeason` returns, never carried over or reset (the allocation reads the regular seasons only). Everything keyed by card-season (holdings, showcases, trades, reposts, first discoveries) works unchanged.
  - Exotic is tier 6: `Catalog::Rarity::TIERS` gains `6 => :exotic` and the tier checks widen to 1..6 in an expand then contract pair, a tribute card being the only tier 6 (a model validation, as a check cannot see the season).
  - The six cards sit in one `tribute` set of that season; the set tiers machinery runs on it unchanged, and it has no back (AD-25 grants backs for themes and hall of fame sets only).
  - The draw odds take tier 6 from the Commune share of the regular pack only: `REGULAR` becomes 1 => 7_599 and 6 => 1 out of 10,000; the guarantee, bonus and reward odds hold none. A draw that lands on tier 6 picks one of the six evenly. The draw pool holds the tribute cards beside the published season's.
  - The beta-builder capsule is a pack of kind `tribute` in the special reserve (AD-23's reserves), granted by one administrator operation run from the console for a group of players, one player per transaction, as AD-25's back grant is. It publishes the events any pack does.
  - Collection and totals read the published season's card-seasons, so exotic cards stay outside the season's totals; they show in the grid as owned tiles, and the tribute set shows with its own progress.
- **Costs:** every query keyed on `Rarity::TIERS` or on a season's number handles tier 6 and season 0 (about 37 files read the tiers); the card face drops the season mark for a tribute card.
- **Rejected:** a card table of its own (forks every feature); a null season (breaks the joins and the unique indexes); a seventh tier inside a regular season (the drop, the totals and the carry-over would treat it as a game).

### AD-34 — Sign-in providers are identities, Clerk proves them `[ADOPTED]`

- **Binds:** CAP-18 (sign-in), CAP-19 (privacy and deletion); the author's decisions of 2026-10-29: Discord and Google beside Steam, a player without Steam allowed, Clerk for the identity step only, the free plan.
- **Prevents:** `steam_id` as the player's key; a provider's verdict deciding bans or roles; two sign-ins merging a player behind their back.
- **Rule (approved by the author on 2026-10-29, with the add-a-sign-in and email-hash rules):**
  - A player is still `accounts_players` (`id`, public token, role, ban, deletion). Each way in is a row of `accounts_identities` (`player_id`, `provider` in `steam`, `apple`, `discord`, `google`, `email`, `uid`, unique on provider and uid; Apple's identity is keyed like Discord's and Google's, and the same email-hash check applies). Steam's row is backfilled from `steam_id`; `steam_id` stays for now and is null for a player without Steam. The check that ties `steam_id` to deletion becomes "a deleted account has no `steam_id`".
  - One sign-in operation takes a provider and a uid, finds or creates the player through the identity, refuses a banned one and registers a new one, exactly as `Accounts::SignIn` does for Steam today. Steam keeps its OpenID path and calls it with `steam` and the Steam id.
  - Clerk proves the identity only: the player is sent to Clerk's sign-in, and the app verifies Clerk's session token with Clerk's keys, reads the external account's provider and provider user id from Clerk's backend API, and opens its own session as today. Bans, roles, deletion and the public token never depend on Clerk. The identity is keyed on the provider's uid, not on the Clerk user id, so a Clerk user that the provider's email would merge still gives one player per provider.
  - No merging of two existing players for now (author, 2026-10-29), and Clerk's automatic account linking is switched off. A signed-in player can add a sign-in to their own account from the settings (an identity row for the same player); it is refused when that identity already belongs to another player. Merging two existing players is a later decision.
  - Email sign-in (author, 2026-10-29): Clerk's email code or link is a fourth way in, the identity `email` keyed on the Clerk user id; the address itself is never stored by the app. Its email hash is computed from a normalised address (lower case, the `+tag` removed, dots removed for Gmail) so aliases of one mailbox give one hash, and the Clerk instance blocks disposable domains. The same duplicate check applies as for Discord and Google.
  - Erasure also deletes the player's Clerk user through Clerk's Backend API, for every provider; a failure of that call is retried by a job and never blocks the local erasure.
  - One person, one account when the provider shows it (author, 2026-10-29, important): an identity stores a hash of the provider's verified email (salted with a server secret, never the email itself). A new Discord or Google identity whose verified email hash matches another player's identity opens no account; the screen says that an account already exists through that provider and asks the player to sign in with it and add this sign-in from the settings. Steam gives no email and is outside this check. An unverified email is never used.
  - A player without Steam has a handle in place of a Steam persona name: generated at registration (not the provider's real name, which Google exposes) and shown wherever a persona name is. Screens that name Steam or link to a Steam profile hide for them.
  - A banned player is refused through any of their identities, as today. A deleted player's identity rows are removed with the account, as `steam_id` is nulled today, so the same person who returns gets a new account; the author confirms this parity.
  - Sign-in screen (author, 2026-10-29): every sign-in button on the site (top bar, landing, card page, invitation page) is a link to one sign-in screen at `/<locale>/sign-in?origin=<path>`, where the visitor picks Steam or a Clerk option; the terms and privacy acceptance sits on that screen only, and the origin is accepted only as a site path.
  - Environments (author, 2026-10-29): local and staging use the Clerk development instance, production uses the production instance; each destination has its own secret key file and its own publishable key in its Kamal configuration, and the return URL is built from the destination's public URL.
  - Clerk is a data processor: the legal and privacy pages, the retention page and the export name it; two instances (staging, production) with their keys in the Kamal secrets, and the return URLs per destination.
- **Costs:** 16 files read `steam_id`; the export and the deletion notice gain the identities; the sign-in throttles key on provider as well. The email hash is personal data: the privacy page, the retention page, the export and the deletion (the hash goes with the identity row) name it.
- **Rejected:** Clerk as the session (bans and roles would live in two places); the Clerk user id as the key (its email merging would link accounts silently); fusing accounts in the first version. Banning by email hash across identities was offered and not retained (author, 2026-10-29); a later decision.

### AD-35 — Custom sets and active goals live in `Game` `[ADOPTED]`

- **Binds:** CAP-6, CAP-11, CAP-27, CAP-28
- **Prevents:** a custom set stored as a catalog set and earning rewards; goals that bend the draw; each screen computing a goal's missing cards its own way; a player's private set shown to others.
- **Amended 2026-12-22 (author):** a custom set is private until its author shows it (`shared_at`); a shown set is read by others under `Game::ProfileAccess.visible?`.
- **Amended 2026-12-22 (author):** a shown set is followed, never copied: `game_custom_set_follows` (player and set unique together, 50 at most, no slot used). `Game::SharedCustomSets.visible_to(viewer)` is the one rule of which sets a player sees, `Game::ListedCustomSets` lists them, and an album or tile measures the viewer's own cards, except on the author's profile and the album it opens, which measure the author's. A goal may aim at a followed set, so `game_goals` is unique per player and set; an edit, a deletion or a set or author out of sight has each goal holder rechecked by `RecheckSharedGoalsJob`, one job per holder.
- **Amended 2026-11-20:** goal positions run 1 to 10 and both limits read `Game::Capacity` (AD-62); `OrderServed`, `WantedChoicesApplied` and `ArchivePurchased` also remove a completed goal.
- **Amended 2026-12-09 (author ratified):** the Steam library set can be an active goal; its missing games feed suggestions and the wanted table.
- **Rule:**
  - `Game` owns custom sets: `game_custom_sets` (player, public token, name, kind `custom` or `steam_library`, the library's sync state) and `game_custom_set_games` (custom set, `catalog_cards` id), unique per set and game. A set lists only games with a card-season in a published regular season, through one `Catalog::PublishedCardIds` query that both the picker and `Steam::OwnedGames` filter by; a game later seasons drop keeps counting (any edition held counts) and its empty slot shows its card-season of the latest published season that holds it. A custom set lists games, never card-seasons, and is never a `catalog_sets` row: it earns no `game_set_tiers` row, title, back, celebration, feed entry or allocation.
  - Limits are checked by the operations under the player's bank lock: a `custom` set holds 3 to 50 games and a player at most `Game::Capacity.limit(player, :custom_set)` of them (AD-62); one `steam_library` set per player (a partial unique index), with no size cap, outside the custom-set limit. Only AD-36's sync writes a library set's games.
  - A custom set's progress and album read `Game::HeldGames`, as a game set's do (AD-5: any edition counts), through one `Game::CustomSetStandings` query that the album, the sets list, the hub and `Game::GoalNeeds` share. A set's games and goals reference it with `ON DELETE CASCADE`. A custom set and the library set have no tiers (author, 2026-10-30): only owned / total is read; nothing about progress is stored.
  - A custom set shows to its owner only until the owner shows it (`ShowCustomSet`, `HideCustomSet`; never the library set). `Game::SharedCustomSets` is the one read of another player's shown sets, always under `Game::ProfileAccess.visible?`; a private, unknown or library set's token answers as a missing page. `CopyCustomSet` makes an independent private set and publishes `CustomSetCopied`; `original_token` and `original_author_id` name the first set and its author, through copies of copies and after the original is deleted, `original_token` is unique per player, so a player holds one copy of a set until they delete it, and a deleted account clears its `original_author_id`. A reported name is kept or refused by staff (`KeepCustomSetName`, `RefuseCustomSetName`): refusing clears `shared_at` and stores `refused_name`, which bars showing that name, compared without case, until it changes. Goals on custom sets are refused to anyone but their owner.
  - Active goals are `game_goals` rows (player, position checked between 1 and 10, unique per player and position, so the database caps them at the ceiling of ten; the operations hold a player to `Game::Capacity.limit(player, :goal)`, AD-62), each targeting exactly one of a game set by kind and key (checked) or a `custom` set, unique per player and target; a tribute set is never a goal; the Steam library set may be one, once it holds a game (`Failure(:library_set_empty)` otherwise). A goal is addressed by its target (a game set by season, kind and key, a custom set by token), never by position; goals are never reordered: a goal keeps its position until removed and a new goal takes the lowest free one (author, 2026-10-30). A goal whose set becomes complete is removed by the `Game` handler of the event that credited the card (`Game::PackOpened`, `Game::TradeAccepted` for each player, `Game::Market::AuctionSold`, `Game::Market::OrderServed`, `Game::Market::WantedChoicesApplied` and `Game::Market::ArchivePurchased` for each buyer), in that transaction, freeing its position; as every handler, it publishes nothing. A game set goal reads the published season's set of that kind and key; when a newly published season has none, the goal leaves by itself, removed by the handler of the season's publication event in its transaction, with no notice (author, 2026-10-30).
  - One query, `Game::GoalNeeds(player)`, returns each goal's games, owned or not, and its missing ones; the collection grid, the albums, the capsule reveal, the card detail, the profile and AD-38 read it, and marking stores nothing. The hub reads no goal (author, 2026-10-30). The profile shows the goals on game sets only, under `Game::Visibility.visible?` (AD-13).
  - Draws never read goals or custom sets: `Game::DrawPool` and the odds take no player input, and the draw's statistical test is unchanged.
- **Costs:** `game_goals_position_check` is widened to 1 to 10 expand/contract (AD-5's way); `Game::CustomSet::PER_PLAYER` gives way to `Game::Capacity`, in its callers too (AD-62).

### AD-36 — The Steam library set is synced by a web-layer job `[ADOPTED]`

- **Binds:** CAP-27, CAP-14
- **Prevents:** a new dependency arrow into or out of `Steam`; play waiting on Steam; a private or failing Steam answer erasing a library; the library list kept as raw Steam data or frozen in an event; the key's daily quota spent by the sync.
- **Amended 2026-12-09 (author):** besides the daily run, a player may sync their own library set on demand from the settings, at most once every 5 minutes per player (`throttle_player`). These calls sit outside `STEAM_LIBRARY_DAILY_SYNCS`; the author accepts that share of the key's quota.
- **Rule:**
  - `Steam::OwnedGames` calls `IPlayerService/GetOwnedGames` with the key from the environment, `include_appinfo=false`, `include_played_free_games=true` and `skip_unvetted_apps=false` (without it, profile-limited games are left out), and returns the `catalog_cards` ids of the owned games present in the catalog, `Failure(:library_private)` only when Steam answers 200 without a games list, or `Failure(:steam_unavailable)` on a timeout, a 429 or a 5xx, which the job retries later and which leaves the set and its state unchanged. An empty answer is never read as an empty library.
  - `SyncSteamLibrariesJob` in `app/jobs`, scheduled once a day in `config/recurring.yml` (AD-12), enqueues one `SyncSteamLibraryJob` per player with a library set on the `steam_library` queue, served by the import worker's single thread (`config/queue_import.yml` lists `[import, steam_library]`), so Steam is called one request at a time. Each job takes the player id and the set's token only, never a Steam id or a games list, so no list sits in a job's arguments. It reads the Steam id through an `Accounts` query, calls `Steam::OwnedGames`, then `Game::SyncLibrarySet`, which takes the bank lock first (refusing a deleted player), re-finds the set by token, succeeds without writing when it is gone, never creates one, and applies the difference to the set's games in one transaction, or, on `:library_private`, `Game::MarkLibraryPrivate`, which keeps the last list and records since when Steam stopped sharing it. The set is created automatically (author, 2026-10-30): after a Steam sign-in commits, the web layer enqueues `CreateSteamLibrarySetJob`, which creates the player's library set through a `Game` operation when they have none and does nothing otherwise; the new set waits for the next daily run, where a set never synced comes first, so creating it adds no Steam call outside `STEAM_LIBRARY_DAILY_SYNCS`. No domain calls another to do this; only the arrows of AD-2 are used.
  - The key's quota is 100,000 calls a day (Steam Web API Terms of Use). Each day the sync enqueues at most `STEAM_LIBRARY_DAILY_SYNCS` sets (configuration), least recently synced first, so no counter is kept and the rest of the quota stays with the import; sets of banned or deleted players are skipped.
  - `Game::SyncLibrarySet` publishes `Game::LibrarySetSynced` with the player and the set only, when the games changed; events never carry the list (AD-10).
  - A player without a Steam identity (AD-34) has no library set. Pages read the stored list; nothing waits on Steam.
  - The library sync is a player setting in `Accounts`, on by default (author, 2026-10-30). Turning it off publishes the settings operation's event, whose `Game` handler deletes the library set and its games in the same transaction; the creation after a Steam sign-in skips a player who turned it off, and turning it on creates the set, its first sync enqueued after commit.
  - The privacy page, the retention page and the export name the stored library list, as Valve's terms require telling players what Steam data is kept.

### AD-37 — Achievements are metrics read from state `[ADOPTED]`

- **Binds:** CAP-17, CAP-20
- **Prevents:** a condition computed one way live and another way in the backfill; achievements counted from events; an achievement lost or doubled by a rename; a reveal mode invented by the server.
- **Rule:**
  - The catalogue stays one constant, `Game::Achievements`: a key, a metric and a threshold. Every metric is read from state tables by `Game::AchievementProgress`, the one query both the live grant (`GrantAchievementsJob`, after the events of AD-10) and the release backfill (`BackfillAchievementsJob`) use; no condition reads events or a stored counter. The query computes only the metrics of achievements the player has not unlocked.
  - A metric is the best the tables can show: one-capsule metrics count opened packs whose `card_season_ids` match (a standard capsule is a pack of kind `regular`); streak metrics are the longest run over opened `regular` packs in `opened_at` order, or over consecutive days of `game_daily_bonus_claims`; holding metrics are the current maximum over `game_holdings` (held at once; copies of a game summed across its editions); community metrics count `game_first_discoveries`, repost feed entries of a card-season the player first discovered, and accepted trades per partner. A game is a card (AD-5); a studio is the card's first developer normalised by the `Catalog` function studio sets use, read through `Catalog`. The achievement backs already in AD-25's constant stay.
  - The reveal mode is stored on the opened pack: `game_packs.reveal_mode`, null, `all` or `one_by_one`, set once by `Game::RecordReveal` from the POST of AD-23, accepted only for the player's latest opened pack while its mode is null; it is trusted from the client since it moves no card, and publishes `Game::PackRevealed`. The reveal streaks run over every opened pack, any kind, in `opened_at` order; a pack without a mode breaks both, so packs opened before the column grant nothing.
  - `GrantAchievementsJob` also follows `Game::DailyBonusCollected`, `Game::CardDiscovered`, `Game::PackRevealed` and `Game::DuelFinished`.
  - A release that adds achievements runs the backfill as a data step of its deploy, before the new code takes traffic, so no live grant announces history as new; its grants are retroactive (no toast; AD-25's back handler honours the flag). Under the bank lock, `GrantAchievement` re-reads only the metric of the achievement it grants.
  - Keys never change. An achievement's title, condition and flavor text are the locale keys `achievements.names`, `achievements.conditions` and `achievements.flavors` under its key; renaming one is a locale change. Achievement backs are entries of AD-25's constant.

### AD-38 — Trade suggestions are read, not stored `[ADOPTED]`

- **Binds:** CAP-8, CAP-11, CAP-28
- **Prevents:** a suggestion table drifting from holdings and goals; the list and the prefilled proposal disagreeing on what is spare; a second way to create a trade; a private player exposed; a sent suggestion offered again; a look at a suggestion wiping a hand-built draft.
- **Amended 2026-12-09 (author ratified):** a library set that is a goal feeds the player's suggestions; a game the friend declined is not offered again.
- **Rule:**
  - `Game::TradeSuggestions(player)` computes the suggestions on read, on the reading role (AD-11), from `Game::GoalNeeds` of the player (all their goals) and of each friend for whom `Game::Visibility.open_to_friends?` holds (their goals on game sets only, so a private custom set never shows through), and from their holdings. Nothing is stored or broadcast; a private player neither appears nor sees suggestions.
  - A spare is a free copy of a game (`quantity - reserved`, summed over its editions) beyond the one its holder keeps. The holder keeps a copy at their best minted rarity; the edition placed is the one with the most free copies among the rest, then the earliest season. The same rule reads the player's own spares, and only this query applies it. A game already on the friend's side of an open trade between the two players, whoever's turn it is, is not a spare of that friend for the player's suggestions; a game already on the player's side of such a trade is not one of the player's spares for that friend. A game that appeared in a trade the friend has declined is not offered to that friend again (author, 2026-11-02); this reads the declined trades, so nothing about suggestions is stored.
  - The query returns at most 3 suggestions, one per friend (author, 2026-10-31). Friends are ordered by mutual first, then the number of distinct games they spare for the player's goals before the cap of 4, then the friendship's creation, then the friend's token. A suggestion's friend side holds up to 4 games: a game ranks by the lowest position of the player's goals that hold it, then its placed edition's rarity, rarest first, then its slug. A mutual one also holds every spare of the player that the friend's game-set goals miss, up to 4, ranked the same way on the friend's goals. Each placed line has quantity 1. The query fills the suggestions in friend order: a game already placed on the friend's side of a higher suggestion, and a copy of the player's already placed on the player's side of one, is not placed again; a suggestion left with no friend card is not shown, and the next friend takes its place. A suggestion names the friend and the cards, never the friend's goal, set or tier. A library set that is one of the player's goals feeds the player's side like any goal, through `GoalNeeds`; a friend's side reads game-set goals only. Suggestions are never dismissed by the player.
  - A suggestion row's send posts its card-seasons to `Game::ProposeTrade` like any other proposal, checked by AD-8 at send and acceptance. Its opener is a link whose address carries the friend's token and the suggestion's card-seasons (slug and season, AD-15), whatever trades are open between the two friends; the board renders that prefill and does not write it. The stored new-proposal draft for that friend is replaced only when the player changes the prefilled board or sends it; the board then replaces its address with the friend's plain new-trade address, so a reload or Back resumes the stored draft and never re-applies the suggestion. A suggestion left unsent stays a suggestion.

### AD-39 — The share preview image is rendered once and stored `[ADOPTED]`

- **Binds:** CAP-9
- **Supersedes:** "its preview carries the title and rarity and no image" (AD-15) and AD-17's ban on stored image-derived data, for this image only.
- **Prevents:** a render inside a GET; an image per sharer leaking who shared; a stale image after a card changes; a broken page when the render fails; an image too heavy for a link preview.
- **Rule (ratifies commit 46a61856):**
  - `Catalog` owns `catalog_share_images` (`Catalog::ShareImage`): one row per card-season and locale (the rarity is a card-season's), with a public token, the fingerprint of what it shows and its PNG attached; a new fingerprint gets a new image under a new token, so an image cached for a year under the old token is never served for the new one. The images are derived data: the store is a cache, never backed up, and a row whose file is missing counts as missing (the page drops the tags and enqueues the render) through Active Storage (AD-21), written only by `Catalog::StoreShareImage`, which publishes `Catalog::ShareImageStored`. The PNG is uploaded before its transaction; under the card-season row's lock the store refuses with `Failure(:stale_render)` a render whose fingerprint no longer matches the card. Nothing in it depends on a player.
  - `CardShareImageJob` (`app/jobs`) renders with ruby-vips through `CardShareImage` (`app/models/card_share_image`): 1200 × 630, the Steam cover pixelated in the card's frame, rarity colours and fonts, the title and rarity in the link's language. libvips quantises with libimagequant, not `pixelcrush`'s median cut, so the art is close to the card's, not identical. A failure is reported to Sentry and leaves the page on its text-only preview.
  - The fingerprint covers the render version, the locale and every value the image draws. The card page's GET reads the stored row and enqueues the render on the `share_images` queue (at most once an hour per image, throttled through `Rails.cache`) when it is missing or its fingerprint no longer matches; it writes `og:image`, `twitter:image` and a large-image `twitter:card` only for an image that matches. Every `Catalog` operation that changes a card's cover or texts, AD-19's refresh included, publishes `Catalog::CardIdentityUpserted`, which renders its images again; bumping `CardShareImage::RENDER_VERSION` renders every image again as each card page is next opened.
  - The image is served at `/share-images/<token>.png`, outside the locale scope, signed out, without a session cookie, `noindex`, with a year-long immutable cache behind Cloudflare. Active Storage's own routes are not drawn.
  - The image stays under 300 KB, checked by a test on its byte size; a larger render is saved with a palette.

### AD-40 — The market lives in `Game` `[ADOPTED]`

- **Binds:** CAP-29, CAP-30, CAP-31, CAP-32, CAP-33, CAP-34, CAP-35, CAP-36, CAP-37, CAP-44, CAP-45, CAP-46, CAP-47, CAP-48, CAP-49
- **Prevents:** two domains locking the same rows in different orders; a fifth domain reaching into `Game`'s holdings, tiers and allocation.
- **Amended 2026-11-20:** binds market volume; orders, direct sales (removed, see AD-60, amended 2026-12-08), the wanted table's validation and Archive and slot purchases are rate limited; `:market_busy` covers every ledger post; one refusal code for missing PiCoins; forms carry no id.
- **Rule:**
  - Market models, operations, queries and jobs live in `Game` under `Game::Market`, in tables prefixed `game_market_`. Back-office pages stay in the web layer and call `Game::Market` operations. The 100-6-Tron is `Game::Market::Mint`; `bank` keeps meaning the capsule reserve.
  - Every player-acting operation is a `Game::Operation` taking `player:`. An operation with no acting player inherits `ApplicationOperation`, as `Game::SumWeeklyGoal` does.
  - `Failure(:market_busy)` answers `ActiveRecord::Deadlocked` in every operation that calls `Ledger.post`, `Game::BuySlot` included; the player can retry. A price above `available` answers `Failure(:more_than_available)`, as `PlaceBid` does, in `PlaceOrder`, `BuyFromArchives` and `BuySlot`. Listing, bidding, entrusting, placing and cancelling orders, validating the wanted table, buying from the Archives and buying a slot are rate limited per player with explicit limits.
  - A card-season with no rarity can be neither entrusted, listed nor bought from the Archives.
  - Market forms name an edition by card slug and season number and an order by its token; the controller resolves the ids (AD-15).
  - Player-facing words are locale keys (AD-18), and every amount goes through one `picoins` helper giving the compact form, never a euro sign.

### AD-41 — PiCoins are a wallet and a permanent record `[ADOPTED]`

- **Binds:** CAP-29, CAP-30, CAP-31, CAP-32, CAP-36
- **Prevents:** a balance that changes with no trace; PiCoins created outside entrustment; a settlement paid twice; two ways of moving money; a surplus left committed.
- **Amended 2026-12-23:** a `mint` entry also holds the number of copies it was minted for (`copies`, AD-89), which moves no PiCoin.
- **Amended 2026-11-20:** entries gain `order_id`; kinds `archive_purchase` and `slot_purchase`; both purchases are destroyed, the destroyed kinds one constant; the settlement index extends to orders; an entry's version is the one that priced it.
- **Rule:**
  - `game_market_wallets` holds one row per player with `available` and `committed`, both `bigint`, each checked `>= 0`. A player with no row has zero.
  - `game_market_ledger_entries` is insert-only and holds the player, `kind`, `available_delta`, `committed_delta`, the listing or the buy order when there is one (`listing_id`, `order_id`, never both, checked), and the time. Each kind moves exactly this:

    | Kind | Player | `available_delta` | `committed_delta` |
    | --- | --- | --- | --- |
    | `mint` | entruster | `+value` | 0 |
    | `stamp` | seller | `-stamp` | 0 |
    | `hold` | bidder or order owner | `-amount` | `+amount` |
    | `release` | bidder or order owner | `+amount` | `-amount` |
    | `purchase` | winner or served order's owner | 0 | `-final price` |
    | `sale` | seller | `+final price` | 0 |
    | `commission` | seller | `-commission` | 0 |
    | `forfeit` | deleted account | `-remaining available` | 0 |
    | `archive_purchase` | Archive buyer (AD-60) or winner of an Archive auction (AD-44) | `-price` | 0 |
    | `slot_purchase` | slot buyer (AD-62) | `-price` | 0 |

  - `Game::Market::Ledger.post(entries)` is the only writer of both tables, and a test refuses any other reference to their write methods. One transaction makes one call, after every other lock: it upserts missing wallets and locks them in ascending player id, nets the deltas per wallet, applies them, then inserts every entry. The model raises on update and destroy; `db/schema.rb` cannot carry a trigger.
  - Player rows are anonymised, never deleted (AD-14), so entries keep their player id and account deletion never touches them.
  - A partial unique index on listing, player and kind, its predicate written as `kind = 'stamp' OR kind = 'purchase' OR kind = 'sale' OR kind = 'commission'`, makes the database refuse a second settlement. A second partial unique index on order, player and kind, its predicate `order_id IS NOT NULL`, makes it refuse a second hold, release or serving of one order.
  - Only `Game::Market::Mint` makes `mint` entries, and only the entrust step shared by `EntrustCards` and `ApplyWantedChoices` (AD-59) calls it; it returns the entry to the caller's single post. Across all entries, the sum of the deltas equals minted minus the destroyed kinds, `Game::Market::LedgerEntry::DESTROYED_KINDS` (`stamp`, `commission`, `forfeit`, `archive_purchase`, `slot_purchase`), the one list the reconciliation, `DailyFigures` and the snapshot (AD-48) read.
  - Each entry's `settings_id` is the version whose value priced it (AD-59 for a direct sale).
  - `AuctionMath.commission(price, percent)` is the integer floor of `price * percent / 100`. `sale` is always the full final price.
  - A nightly job checks, in one `REPEATABLE READ` read, each wallet against its entries and the global sum, and reports any difference to the error tracker and the indicators (AD-48).
- **Costs:** the kind check gains the two purchase kinds, expand then validate; `LedgerEntry` gains `order_id`, its foreign key added `validate: false` then validated and its index built concurrently; the "`listing_id`, `order_id`, never both" check added `NOT VALID` then validated; the order, player and kind unique index built concurrently in its own migration; `Mint.credit` returns its entry instead of posting; `DailyFigures::DESTROYING_KINDS` and `ReconcileWallets`' `kind IN (...)` literal give way to `DESTROYED_KINDS`.

### AD-42 — Economy settings are versioned `[ADOPTED]`

- **Binds:** CAP-13, CAP-29, CAP-30, CAP-31, CAP-32, CAP-34, CAP-35
- **Prevents:** a live auction changing rules midway; two app instances reading different values; a change with no author; two changes overwriting each other.
- **Amended 2026-11-20:** the version holds the Archive prices, the slot prices and the order duration; orders, direct sales (removed, see AD-60, amended 2026-12-08), Archive and slot purchases submit the version they drew; a direct sale's commission reads the version the seller confirmed.
- **Amended 2026-12-09 (author ratified):** the Archive price is a weekly figure, not a bounded column (the Archive shop became the PiCoin sink, `change-archive-weekly-showcase`, approved 2026-11-24). The per-rarity purchase caps and windows are gone from the version: a player buys at most `Game::Market::ArchiveCaps::WEEKLY_PURCHASES` (5) editions from the Archives per UTC week, whatever the rarity, counted from `game_market_archive_withdrawals` since Monday 00:00 UTC under the bank lock (the `archive_cap_*` columns are ignored and await their drop).
- **Rule:**
  - `game_market_settings` is insert-only, one row per version, holding every value of `market-economy.md` and whether the market is open. Each row names the version it replaces, unique, so of two concurrent changes the second refuses with `Failure(:settings_changed)`. The highest id is current, read from the database by each operation, never cached in process.
  - `Game::Market::ChangeSettings`, taking the administrator as `player:`, validates the whole candidate row, the no-loss floor included. The double-or-halve bound of `market-economy.md` covers amounts, minimums and the cap; commission, percents and durations have ranges of their own.
  - The form carries the Brotherhood's announcement, typed by staff in both languages. The same transaction publishes it through `Accounts::CreateAnnouncement`, which replaces the announcement currently shown.
  - A listing stores its version at creation, and that auction's durations, increment, soft close and commission read it. Entrustment values, the cap, the stamp and minimum at listing, the feed threshold, the average-price window and the unusual-maximum confirmation threshold read the current version. A form drawing settings-derived amounts submits the version it drew; entrusting and listing refuse a stale version with `Failure(:amounts_changed)`, charging and paying nothing.
  - Market volume values are columns of the version: `archive_price_<rarity>` per rarity, nullable: the rarity's back-office reference, used only while the rarity has fewer than five auction sales in 90 days (a null reads as the default in code), with no check against the minimum and no double-or-halve bound; `slot_price_goal_<n>` and `slot_price_custom_set_<n>` for slots 6 to 10 and `slot_price_deck_<n>` for slots 4 and 5, the price by slot number; and `order_duration_days`. The double-or-halve bound covers the slot prices.
  - `Game::Market::ArchivePrices` gives each rarity one price for a whole week from Monday 00:00 UTC: a coefficient times the rarity's reference (the median auction sale over 90 days, the top and bottom tenth left out, from five sales), never under five times the rarity's entrustment value. The coefficient starts at 2, stays between 1 and 10 and moves each Monday by a fifth: down when under a quarter of the previous week's list found a buyer, up when over half did, from the week of 2026-12-28 on. The Archive price is therefore not read from the version a form drew: the purchase confirms the week's price (`:amounts_changed` when it moved).
  - An order stores its version at placement, and its reachable rarities and `expires_at` read it (AD-58). A slot price reads the current version (direct sales: removed, see AD-60, amended 2026-12-08). `PlaceOrder`, `ApplyWantedChoices`, `BuyFromArchives` and `BuySlot` refuse a stale version with `Failure(:amounts_changed)`.
- **Costs:** the expand migration adds the Archive prices null on every existing version, which the code reads as the default reference, and adds the slot prices and the order duration with `market-economy.md`'s values as defaults `[ASSUMPTION: the slot prices and the 7-day duration need no administrator's change to start]`.

### AD-43 — Entrusting and the Archives `[ADOPTED]`

- **Binds:** CAP-29, CAP-48
- **Prevents:** a popular card's row locked by every player; a batch half applied; holdings that lower by a path other than trades; a stock recomputed over a purchase.
- **Amended 2026-11-20:** the Archives sell (AD-60): a stock is deposits less withdrawals, summed and decremented under one lock order; no write sets a stock to zero.
- **Amended 2026-12-09 (author ratified):** a stock is deposits less withdrawals less open or sold Archive auctions (AD-44).
- **Rule:**
  - `Game::Market::EntrustCards` takes one player and an ordered list of card-seasons and quantities, under the player's bank lock, then their holdings (AD-10). Only `quantity - reserved` can be entrusted.
  - The daily cap is read from the player's `mint` entries of the current UTC day. The batch applies in the given order, whole cards only; a card that does not fit is skipped and later cheaper ones may fit. It returns what was entrusted and what stayed, posts one `mint` entry, and publishes one `Game::Market::CardsEntrusted` listing the cards.
  - Lowering a holding uses the same step as a trade, shared by both, and removes unheld showcase entries.
  - `game_market_archive_deposits` holds one row per player and card-season with a quantity. Deposits survive account deletion. `game_market_archive_stocks`, one row per card-season, is summed by a periodic job. Nothing writes a stock row per entrustment (AD-9).
  - `game_market_archive_withdrawals` holds one row per Archive purchase (AD-60); withdrawals survive account deletion. A stock is the card-season's deposits less its withdrawals less its Archive auctions that are open or sold (AD-44); an auction nobody wins gives its copy back to the stock. `SumArchiveStocks` runs in one `READ COMMITTED` transaction: it locks the existing stock rows in ascending card-season, upserts only the card-seasons whose deposits less withdrawals and auctions is above zero and deletes the rows whose net is zero or less, so no write sets `quantity` to 0 (its check `quantity > 0` is not deferrable). `BuyFromArchives` deletes the row it locked when its quantity is 1 and decrements it otherwise.
- **Costs:** `SumArchiveStocks` is rewritten: its one upsert of deposits and its delete of rows without a deposit become the positive-net upsert and the non-positive delete.

### AD-44 — Listings and bids `[ADOPTED]`

- **Binds:** CAP-30, CAP-31, CAP-33, CAP-44, CAP-46, CAP-47
- **Prevents:** a copy sold and traded at once; a price computed in two places; a maximum leaking; deadlock between a bid and a settlement; a wanted card announced once per listing in the bell; an order's end notice dropped or a line outliving its order; each notice story deciding its own push.
- **Amended 2026-11-20:** notices carry an order; order kinds and their lifecycle; one grouped wanted line, its seen state a bell read; the device push ratified; tied accounts join the staff-only reads.
- **Amended 2026-11-24:** `ListCard` turns the eligible orders at or above the starting price into bids (the conversion below); two notice kinds, `order_leads` and `order_beaten`.
- **Amended 2026-12-09 (author ratified):** the Archives auction Epics and Legendaries every week, as listings with no seller.
- **Rule:**
  - A listing is one copy of one card-season: `game_market_listings`, reached by token, with status `open`, `sold`, `unsold`, `cancelled` or `withdrawn`, and `sold_at` and `final_price` once sold. An open listing carries `reserved + 1` on the seller's holding (AD-6), so trades and entrustment see it as taken. Going private does not touch listings.
  - `Game::Market::ListCard` runs under the seller's bank lock, then the holding, then the ledger (`stamp`). `CancelListing` requires `leader_id` to be null.
  - **Conversion of orders (author, 2026-11-24).** `ListCard` first reads `EligibleOrders` (AD-59) for the copy without a lock and keeps those whose price is at or above the starting price, best first. It takes the bank locks of the seller and of those owners in one ascending player-id set, before the seller's holding and the order rows, so two sellers whose orders sit on each other's cards never wait on each other in a circle. It then locks the order rows in ascending id, reads `now` after those locks and rechecks the candidates against `EligibleOrders` at that `now`: a candidate no longer open and unexpired is left out, and an order placed after the first read is not converted. The best becomes the leader: its `hold` with `order_id` is released and replaced in the same `Ledger.post` by a `hold` of the same amount on the listing, so the PiCoins are held once. The others are beaten at once: `release` of their order hold, the order ends. One `game_market_bids` row is written per converted order, outcome `leader` or `beaten`, in the order's `created_at` then id, and the listing's price and leader follow `AuctionMath` over those maximums. An order below the starting price is not converted. A removed owner's order is never converted (`EligibleOrders` skips it). `PlaceBid` and `CloseAuction` never read orders: after the conversion the auction knows bids only. `ListCard` publishes `CardListed` carrying the converted orders (leader and beaten).
  - A listing holds its `current_price`, `leader_id`, `leader_maximum` and `ends_at`. At most one maximum is held per listing: the leader's. The top two maximums are always that one and the new bid.
  - `Game::Market::AuctionMath` is the only computation, pure and with no loop. `increment(x)` is the version's percent of `x`, rounded up to a whole PiCoin. The displayed price is `min(highest maximum, second-highest maximum + increment(second-highest maximum))`, or the starting price with one bidder; on equal maximums the earlier one leads. The minimum bid is `current_price + increment(current_price)`, or the starting price with no leader.
  - `Game::Market::PlaceBid` takes the bidder's bank lock (AD-10). It locks the listing, reads `now`, and checks status, end, bidder and seller; a removed seller refuses. A removed leader counts as no leader and is released in the same post. Then one branch applies:

    | Branch | Funds needed from `available` | Entries | Listing |
    | --- | --- | --- | --- |
    | New leader (no leader, or maximum above the leader's) | the maximum | `hold` of it, `release` of the previous leader's | leader, maximum, price |
    | Beaten at once (maximum at or below the leader's) | the maximum | none | price |
    | Leader's raise (above their own maximum) | the difference | `hold` of the difference | maximum only |

  - `game_market_bids` gets one row per validated bid, with the player, `maximum`, the price after, the outcome and `extended_until`. A raise is private to its owner. A bid changing the price or leader within the soft-close window moves `ends_at` and fills `extended_until`, which adds the history's extension line.
  - `PlaceBid` publishes one event, `Game::Market::BidPlaced`, carrying the player outbid.
  - Only queries for their owner and for the back-office read `leader_maximum`, `game_market_bids.maximum`, ledger entries of kind `hold` and `release`, and alt signals; tied accounts are read by the back-office and, server-side only, by AD-63's queries. The public history selects player, price after the bid, outcome, `extended_until` and time.
  - An outbid notice is a `game_market_notices` row owned by the player, written by a handler, shown by the bell and sent on the player's private stream (AD-13). Later notices use the same table and channel. The listing's public stream is named by its token and only asks each viewer to refetch, sent by a batched job after commit.
  - A notice carries a listing, a buy order or both (`listing_id` nullable, `order_id`, at least one, checked). Kinds add `order_served` and `order_expired` (order only), `order_leads` and `order_beaten` (the order and the listing it was converted on) and `listed_above_order` (the order and the listing). Three partial unique indexes: player and listing for a notice with no order; player and order for `listed_above_order`; player and order for the order's end notice (`order_served`, `order_expired`, `order_leads` or `order_beaten`; an order ends once). Each upsert names its index and replaces kind, listing and amount; these notices never use `ON CONFLICT DO NOTHING`.
  - An order's end (served, expired, cancelled, withdrawn) deletes its `listed_above_order` notice in that transaction; served and expired then write their end notice, cancelled and withdrawn none. A conversion (above) ends an order the same way: its `listed_above_order` notice goes and `order_leads` or `order_beaten` is written, with the push. No notice is written for a removed player: `Notice.record` refuses one, tested.
  - A new listing's handler (`CardListed`, and each listing of `WantedChoicesApplied`, AD-45) writes, for each player `WantingPlayers` returns (AD-61) except the seller, `listed_above_order` on that player's open order on the game when the order reaches the listed edition's rarity (AD-58) and the starting price is above the order's price (an order at or above the starting price was converted, and gets its conversion notice instead), replacing the order's previous listing, else a `wanted` notice. The handlers of the listing's end (`ListingCancelled`, `ListingWithdrawn`, `AuctionSold`, `AuctionUnsold`) delete the notices of kind `listed_above_order` pointing at it, and only those.
  - The bell shows every `wanted` notice of an open listing as one grouped line, computed on load: it counts distinct cards, a card holding a `listed_above_order` line counted there instead, and is unseen when a listing of it was created after the player last saw the line. The last time seen is the `read_at` of one fixed `game_bell_reads` key (`wanted:grouped`), written by the bell's read POST (`Game::MarkBellRead`, AD-11), whose pruning to `BellRead::KEPT_PER_PLAYER` never drops that key.
  - Device pushes ratify the code: a web-layer subscriber adds an event's notices to an `AfterCommitBatch`, whose job pushes them from the notices table. `MarketPushNotice` pushes every market line of the bell that is not a wanted card, `order_served` and `order_expired` included (it hears `OrderServed`, `OrderExpired` and `WantedChoicesApplied`'s sales); `WantedCardNotice` pushes `wanted` and `listed_above_order` lines for each new listing of `CardListed` and `WantedChoicesApplied`, under its quiet window (`WantedCardNotice::QUIET_FOR`, one hour).
  - **Archive auctions (`change-archive-weekly-showcase`).** Each Monday `Game::OpenArchiveAuctionsJob` draws, at random from the Archives' stock, up to five Epic and one Legendary editions (none once that week's auctions are open), and `Game::Market::OpenArchiveAuction` (an `ApplicationOperation`, no acting player) opens one listing per edition with no seller, for 48 hours, at the least `ArchivePrices.reserve` allows (the rarity's reference, never under the entrustment floor). It pays no stamp and converts no order, takes the copy out of the stock, and publishes `CardListed` with `seller_id` nil. `CloseAuction` closes it like any listing, with no acting player; on a sale the winner receives the copy through the settlement step, the winner's maximum is released and `archive_purchase` is posted, so the price is destroyed (no `sale`, no `commission`), `AuctionSold` is published and the sale counts for `EditionPrice` and the feed; unsold, the copy returns to the stock. A listing may therefore have no seller: every reader that names or locks the seller treats nil as the Brotherhood's Archives.
- **Costs:** `game_market_notices` gains `order_id` (foreign key added `validate: false` then validated) and the kind check its three kinds, expand then validate; `listing_id` becomes nullable and the "at least one" check is added `NOT VALID` then validated; the unique index on player and listing becomes partial (`order_id IS NULL`) beside the two order indexes, each built concurrently in its own migration; `Notice` declares `belongs_to :listing, optional: true` and `Notice.record` upserts with `unique_by:` the index name its row needs, never columns; `MarketPushNotice::EVENTS` and `WantedCardNotice::EVENTS` gain the events above.

### AD-45 — An auction closes once `[ADOPTED]`

- **Binds:** CAP-13, CAP-28, CAP-32, CAP-34, CAP-47, CAP-48
- **Prevents:** a double settlement; a bid landing during a close; a bought card skipping allocation, tiers or showcase rules; a market sale feeding the weekly goal; an Archive purchase in the feed; a move of a free copy freeing another reservation; a handler seeing a half-applied composed operation.
- **Amended 2026-11-20:** the event table gains the order, Archive and slot events and the two summary events; a direct sale's feed entry carries its order; a move names what it releases.
- **Amended 2026-11-24:** `CardListed` carries the converted orders (AD-44); its handlers write their `order_leads` and `order_beaten` notices and refresh their owners' wanted rows; `ApplyWantedChoices`' listings do the same.
- **Rule:**
  - `Game::Market::CloseDueAuctionsJob` calls `CloseAuction(player: seller, listing_id:)` (no player for an Archive auction, AD-44) once per due listing, one per transaction, with `require_account` as `Game::ExpireTrade` does, reporting an error and moving on. A bid at or past `ends_at` is refused.
  - `CloseAuction` reads seller and leader without a lock, takes their bank locks, locks the listing, reads `now` and rechecks that it is open, due and has that leader; otherwise it does nothing and the next run retries. Removal is read after the bank locks, for both `banned_at` and `deleted_at`.
  - With no leader, the listing becomes `unsold` and the reservation is released. A removed seller makes it `withdrawn`, releasing the leader's maximum. A removed leader's maximum is released and the listing becomes `unsold`.
  - The settlement step reads the published season, receives the winner's allocation, moves one copy with its `reserved`, records set tiers with `reached_by: "trade"`, removes unheld showcase entries and refreshes the edition price (AD-47). It returns entries rather than posting them: `purchase`, `release` of the maximum less the price when there is a surplus, `sale` and `commission`. The caller makes the single `Ledger.post` and publishes one `Game::Market::AuctionSold`.
  - A step that moves a copy names what it releases: only a listing's settlement releases its one reserved copy. A direct sale, an Archive purchase and every step of `ApplyWantedChoices` move a free copy and release nothing; a test sells one free copy beside a stake, a trade offer and an open listing on the same edition and finds `reserved` unchanged.
  - Steps publish nothing. A composed operation publishes one summary event after all its writes: `ApplyWantedChoices` publishes `Game::Market::WantedChoicesApplied` (its sales with order, buyer, card-season and price; its listings; its entrusted cards), `Game::BuySlot` publishes `Game::SlotBought` (the kind, and the goal it added). Their handlers do for each part what the part's own event triggers, writing rows in ascending player id, then key.
  - A relist is a new listing with a new stamp.
  - Event consumers:

    | Event | Heard by | Never heard by |
    | --- | --- | --- |
    | `BidPlaced` | outbid notices | feed |
    | `AuctionSold` | outbid notices when someone was outbid, the sale's feed entry, `GoalsReached`, `Achievements`, wanted refresh, the end of `listed_above_order` notices | `WeeklyContribution` |
    | `CardsEntrusted` | `Achievements`, wanted refresh | feed |
    | `CardListed` | wanted and `listed_above_order` notices and their push (AD-44) | feed |
    | `OrderServed` | the end of the order's `listed_above_order` notice, `order_served` notice and its push, the sale's feed entry by the sale rule, `GoalsReached`, `Achievements`, wanted refresh (both players) | `WeeklyContribution` |
    | `WantedChoicesApplied` | per sale, what `OrderServed` hears; per listing, what `CardListed` hears; for the entrusted cards, what `CardsEntrusted` hears; wanted refresh of the seller and each buyer, once each | `WeeklyContribution` |
    | `ArchivePurchased` | `GoalsReached`, `Achievements`, wanted refresh | feed, `WeeklyContribution` |
    | `OrderExpired` | the end of the order's `listed_above_order` notice, `order_expired` notice and its push, wanted refresh | feed |
    | `OrderCancelled`, `OrderWithdrawn` | the end of the order's `listed_above_order` notice, wanted refresh | feed, other notices |
    | `OrderPlaced` | wanted refresh | feed, notices |
    | `OrderRepriced` | the end of the replaced order's `listed_above_order` notice, wanted refresh | feed |
    | `Game::SlotBought` | with a goal, what `GoalAdded` hears (wanted refresh) | feed |

- **Costs:** `Game::MoveHoldings#move` serves trades, entrustment, settlement, direct sales and Archive purchases, given what it releases; the `game_feed_entries` kind check gains `sale`, expand then validate; `FeedEntries.visible`, `NewFeedEntries` and `VisibleFeedEntry` let this kind through (AD-49); `BankLock`'s comment follows AD-10. For direct sales, `game_feed_entries` gains `order_id` (foreign key added `validate: false` then validated, unique index built concurrently): a `sale` entry carries exactly one of listing and order, unique per order as per listing, its check swapped expand/contract, the old check dropped before any code writes an order's entry (AD-50). `SaleFeed`, `GoalsReached`, `Achievements`, `WantedNotices`, the push subscribers and `PlayerStream` subscribe to the new events as the table says.

### AD-46 — Removed players leave the market `[ADOPTED]`

- **Binds:** CAP-14, CAP-15, CAP-30, CAP-31, CAP-32, CAP-44, CAP-46
- **Prevents:** a card or a held maximum stuck on a removed account; a handler writing another player's wallet; PiCoins refunded with no entrustment; held order money stuck on a removed account; a removed player counted as wanting a card.
- **Amended 2026-11-20:** removed players' orders are withdrawn; their wanted rows and tied-account rows go; the export adds orders, Archive purchases and slots.
- **Rule:**
  - `Game::Market::DropPresenceJob` finds banned or deleted players with an open listing, a leading bid, an open buy order or, once deleted, a wallet holding PiCoins, and runs one operation per listing or order, one per transaction, as `CloseAuction` does.
  - As order owner: `WithdrawOrder` makes the order `withdrawn`, posts its `release` and publishes `OrderWithdrawn`, with no notice; a banned owner's PiCoins return to `available`, a deleted owner's are then forfeited by `ForfeitBalance`.
  - As seller: the listing becomes `withdrawn`, the leader's maximum is released and the stamp is kept. `Game::ReleasePlayer` has already deleted a deleted player's holdings synchronously, so releasing a reservation is a no-op on a missing row.
  - As leader: the maximum is released, a `voided` line joins the history, and the auction resumes at its starting price with no leader, its end unchanged. Releasing a leader never depends on the seller.
  - A final `ForfeitBalance` posts `forfeit` for a deleted player with no open listing, lead or order left, the retention job's deletions included. A banned player's wallet stays.
  - `ReleasePlayer` also deletes the player's market notices, their wanted rows (through `RefreshWanted`, AD-61), the `game_market_tied_accounts` rows naming them on either side (as it deletes their alt signals) and, as for every feed entry, their sale entries; it deletes their capacity rows with their goals, custom sets and decks `[ASSUMPTION: bought slots die with the account]`. Orders, withdrawals and ledger entries keep the anonymised player id. A banned player's wanted rows go with their withdrawn orders' refresh, and every wanted read skips removed players; an unban rebuilds them (AD-61).
  - The data export (AD-14) adds the wallet, entries, listings and bids with the player's own maximums, buy orders with the sales to orders the player made, Archive purchases and bought slots. The privacy and retention pages name them.

### AD-47 — The average price is stored per edition `[ADOPTED]`

- **Binds:** CAP-34, CAP-47
- **Prevents:** a collection sort computing averages per row; two formulas; a stale average after concurrent sales; a direct sale missing from the average.
- **Amended 2026-11-20:** served orders are sales: the average, its refresh, `rarity_average` and `EditionSales` read them beside sold listings.
- **Amended 2026-12-09 (author ratified):** the rarity average reads sales, not edition averages.
- **Rule:**
  - `game_market_edition_prices` holds one row per card-season, with the average and the number of sales used. `Game::Market::EditionPrice` is the only formula, reading one sales source: sold listings (`sold_at`, `final_price`) and served orders of the card-season (`served_at`, `price`), merged in time order, then source and id, which `EditionSales` (AD-51) and `rarity_average` read too: no sale is dropped under 3 sales, and the result is floored to an integer. A settlement upserts and locks the card-season's row, before the ledger post (AD-10), then reads the sales. A nightly job refreshes the rows whose window moved. The collection joins this table to filter and sort.
  - The settlement, and a direct sale (AD-59), also stores the row's new average on the sold listing or the served order (`average_after_sale`), so a sale keeps the average it produced.
  - A rarity's average price is the median of the final prices of all its sales in the average window, null when there are none, computed only by `Game::Market::EditionPrice.rarity_average`. The Archives' reference (AD-42) is a different, assumed formula: a 90-day median with its top and bottom tenth left out.

### AD-48 — Indicators and signals are computed by jobs `[ADOPTED]`

- **Binds:** CAP-35, CAP-36, CAP-37
- **Prevents:** a back-office GET writing or scanning the whole ledger; an alert changing a setting by itself; a figure computed two ways.
- **Amended 2026-11-20:** destroyed reads `DESTROYED_KINDS` (AD-41), Archive and slot purchases included; the refresh also writes tied accounts and the Archive signal (AD-63).
- **Rule:**
  - `Game::Market::WriteDailySnapshot`, an `ApplicationOperation`, writes one `game_market_daily_snapshots` row per UTC day after the reconciliation and the edition price refresh: PiCoins created (`mint`), destroyed (`LedgerEntry::DESTROYED_KINDS`, AD-41, with forfeits also stored apart), PiCoins in circulation at the end of the day, PiCoins per player active over 90 days, the median daily earnings, each rarity's average price (`EditionPrice.rarity_average`), the top 1% share and the reconciliation result. It publishes `Game::Market::DailySnapshotWritten`; a second run for the same day changes nothing. Days before the market's first opening have no row.
  - Circulation at the end of a day is the sum of every entry's deltas before the next UTC midnight, read in the reconciliation's `REPEATABLE READ` snapshot and handed to the snapshot operation. A test checks that each day's circulation equals the previous day's plus created less destroyed.
  - An active player opened a pack in the period, read from `game_packs.opened_at`. Earnings are `mint` plus `sale` less `commission`. The day's median daily earnings is the median over the players active that day whose earnings are positive, null when there is none. A price in days of income is `price.fdiv(median)`, null when either is null, computed only by `Game::Market::EconomySeries` (AD-51).
  - The back-office indicators are the four of `market-economy.md`: destroyed against created over 30 days, PiCoins per active player over 90 days, prices in days of income, and the top 1% share. Their alert thresholds and day-of-income targets are settings (AD-42).
  - An alert is derived from `EconomySeries`' last point of an indicator and the current thresholds, and proposes a prefilled `ChangeSettings` form. Nothing applies without an administrator's validation. Explanations are locale keys (AD-18).
  - `Game::Market::RefreshAltSignals`, an `ApplicationOperation`, replaces `game_market_alt_signals` daily, one row per account and signal with the facts behind it, and `game_market_tied_accounts` in the same transaction (AD-63). These rows are staff data, read in the back-office and by AD-63's server-side queries only. Thresholds are constants of `Game::Market::AltSignals`. A signal changes nothing on the account.

### AD-49 — One component names a player `[ADOPTED]`

- **Binds:** CAP-8, CAP-13, CAP-33
- **Prevents:** a surface linking a profile the viewer may not see; a banned or deleted name shown; each screen deciding differently.
- **Rule:**
  - The bid history, the pioneer row and a market sale's feed entry render a player through one component given the player and the viewer. It prints the persona name, with a link to the profile only when `Game::Visibility.visible?(viewer, owner)` is true. A banned or deleted player prints the anonymous locale key, with no link.
  - A sale's feed entry has kind `sale`, names the buyer as `player_id`, and is unique per listing, or per order for a direct sale (AD-45). It shows whatever the buyer's visibility, unless banned or deleted, and is deleted with the account. A feed broadcast renders with no viewer, so with no link; the page render links.
  - These name-only surfaces are the exception to AD-13's rule that a public surface hides an entry naming a non-public player.

### AD-50 — Opening and running the market `[ADOPTED]`

- **Binds:** CAP-32, CAP-33, CAP-35, CAP-36
- **Prevents:** a market opened before its legal conditions; no way to stop it; a stuck close going unnoticed; two recurring schedules chosen ad hoc; an order placed before it can be served.
- **Amended 2026-11-20:** order expiry joins the schedule and the health check; market volume's rollout.
- **Amended 2026-12-09 (author ratified):** the Archive auctions' weekly job joins the schedule.
- **Rule:**
  - Every deploy creates, idempotently, a first closed settings version with the starting values. Until a first opening is recorded, the market address shows the teaser; after it, a closed version shows the suspended banner above readable listings. In both cases entrusting, listing and bidding refuse with `Failure(:market_closed)`; cancelling a listing stays allowed.
  - `Game::Market::OpenMarket`, for administrators, opens it, and refuses unless the administrator confirms that the terms forbid real-money trading and that the draw odds are published; the confirmation is recorded on the version. `ChangeSettings` copies `open` from version to version and can close the market; closing, order expiry and removal jobs keep running.
  - Rollout: expand migrations and the feed check first, deploy closed, exercise on staging, then open.
  - Market volume rollout: expand migrations first; the contract migrations (old feed, notice and ledger checks dropped, the notices' `listing_id` nullable) ship before any code writes an order row; the slot grant (AD-62) and `RebuildAllWantedJob` (AD-61) run as data steps of the deploy, before the wanted reads take traffic. No feature flag: market volume ships whole in one release, cut only once all its stories are on `develop` (author, 2026-11-20).
  - Recurring entries, in both the `development` and `production` blocks of `config/recurring.yml`, on queue `default`:

    | Job | Schedule |
    | --- | --- |
    | `CloseDueAuctionsJob` | every 10 seconds |
    | `ExpireDueOrdersJob` (AD-58) | every minute `[ASSUMPTION: an order's 7 days need no closer clock]` |
    | `DropPresenceJob` | every minute |
    | `ArchiveStocksJob` | every hour |
    | `ReconcileWalletsJob`: reconciliation, edition price refresh, then `WriteDailySnapshot`, in that order in one job | every day at 00:10 UTC |
    | `RefreshAltSignalsJob` | every day at 00:40 UTC |
    | `OpenArchiveAuctionsJob` (AD-44) | every Monday at 00:05 UTC |
    | `CheckMarketHealthJob` | every 5 minutes |

  - `CheckMarketHealthJob` reports to the error tracker when the oldest due open listing or the oldest due open order is over 5 minutes old, and the back-office shows both ages.

### AD-51 — Economy charts are drawn from stored figures `[ADOPTED]`

- **Binds:** CAP-34, CAP-36, CAP-38
- **Prevents:** a figure computed in the browser and again on the server; a chart recomputed on every page view; two chart renderers; a chart without a readable equivalent; series colors or words drifting from the tokens and locales; an unpublished chart leaking to players; a chart made public by data volume alone.
- **Amended 2026-11-20:** `EditionSales` reads served orders beside sold listings (AD-47).
- **Rule:**
  - Every number a viewer reads comes from the server: points, totals, differences and ratios, the day's balance included. The pure configuration module may only transform for display (draw destroyed below the axis, choose axis ticks). The browser formats numbers with AD-18's client helper and a client `picoins` compact form, tested against the server's through a shared fixture, never with a raw `Intl` call. A missing figure is `null` in the JSON, a gap in the chart and the locale's no-value mark in the table, never 0.
  - `Game::Market::EconomySeries`, a query on the reading role, is the only reader of `game_market_daily_snapshots`, for charts, summary figures and alerts alike. It returns, ending on the last complete UTC day, the Reactor over 30 days (per day: `minted`, `destroyed`, `balance`, `circulation`; summaries: last circulation, 30-day sums and the destroyed-to-created ratio), the rarity prices over 90 days (per day and rarity: average price, days of income, and an index equal to 100 on the rarity's first snapshot with a price; summary: each rarity's 90-day change) and the four back-office indicators over 90 days. A threshold or target is the current version's value as a flat `threshold` series; a changed threshold does not redraw history. Lengths are constants of `EconomySeries`.
  - `Game::Market::EditionSales`, a query on the reading role, returns a card-season's settled sales within the current average-price window, sold listings (`sold_at`, `final_price`) and served orders (`served_at`, `price`) as one shape (time, price, `average_after_sale` from AD-47) in AD-47's order, their count, and the rarity's current minimum price as a flat `floor` series. Under the minimum sale count it returns no `average` series. The card's chart shows only when its edition price row has sales used.
  - One `ChartComponent` renders every chart: a `<figure>` with its title, a `<canvas role="img">` named by that title and described (`aria-describedby`) by a summary sentence the server composes from the figures, the series as JSON in one Stimulus value, the chart's words (series names, units, threshold label, tooltip lines) as templates under `charts.<kind>` in a second value composed by `t()`, and a `<details>` table of every value it draws. The series value is the one exception to AD-30's string-templates-only rule. The JSON holds the kind, one server-rendered label per point and series keyed by meaning (`minted`, `destroyed`, `balance`, `circulation`, a rarity code name, `sale`, `average`, `floor`, `threshold`, an indicator name), never a color, an id or a token. A sparkline is a `ChartComponent` of kind `sparkline`: `aria-hidden`, with no title or table, beside a server-rendered figure carrying its value. Swatches and accents use classes, never `style`.
  - One `chart` Stimulus controller imports, on connect, one registration module in `app/frontend/lib/charts/` that registers only the Chart.js parts used, never `chart.js/auto`; nothing else imports Chart.js at run time, so a page without a chart does not load it. It builds the configuration through a pure module per kind in the same folder (tested by Vitest), resolves each key to a `--color-chart-*` or rarity token and each rarity to its shape from a TypeScript constant, uses the font tokens after `document.fonts.ready`, draws with animation off unless the shared motion switch allows it, redraws when its series value changes or forced colours turn on or off (then in system colours, series told apart by dash and shape), and destroys the chart on disconnect. Daily series use a category axis of server labels and the scatter a linear axis in epoch milliseconds; there is no date adapter. A chart has one y-axis: two measures of different scale are two charts on a shared time axis.
  - `game_market_chart_publications` holds one row per public chart kind (`reactor`, `rarity_prices`, `edition_sales`), unique, with `published_at` and `unpublished_at` and the administrator who last changed it. `Game::Market::PublishChart` and `Game::Market::UnpublishChart`, for administrators, write it, publishing `Game::Market::ChartPublished` or `ChartUnpublished`, heard by nobody at launch; publishing a published chart or unpublishing an unpublished one changes nothing and publishes nothing. Moderators see the switches read-only. Back-office charts have no switch.
  - For a player or a visitor, an unpublished chart is not rendered at all: no figure, no JSON, no table. Staff (`Accounts::Player#staff?`) always see it, marked as visible to staff only.
  - The economy page (« Bourse de la Confrérie » in the locale files) is a GET under the market, open to visitors like the market itself, whatever the market's open state. Its policy allows everyone; the controller answers not found when neither `reactor` nor `rarity_prices` is in `Game::Market::ChartPublications.visible_kinds(viewer)`, and its link shows only when one is. Every surface showing a card's detail renders the edition chart under the same conditions.
  - Caching (author, 2026-11-10: charts cached as much as possible). A published chart is served as its own fragment (the `ChartComponent` with its JSON and table) at `/<locale>/charts/<kind>/<version>`, where the version is the last snapshot's date for `reactor` and `rarity_prices` and, for `edition_sales`, the edition's public identifier (AD-15) and a fingerprint of its price row (sale count and last sale time). The fragment answers signed out, without a session cookie, with `Cache-Control: public, max-age=31536000, immutable`, so Cloudflare keeps it: a new snapshot or sale makes a new URL. It answers not found for an unpublished kind or a version that is not the current one. The page embeds it as a lazy `<turbo-frame>` whose `src` it computes from one cheap read (last snapshot date, publications, the edition's row). The server also keeps each rendered fragment in `Rails.cache` under the same key. Staff viewing an unpublished chart get it rendered inline, private and uncached. An unpublished chart's URLs already cached stay reachable until evicted; they hold only figures that were public.
  - Tests: the configuration modules in Vitest (happy-dom has no canvas), the queries and the snapshot operation in Ruby, the economy page's policy for a visitor, a player and staff, and one system test of the publication switch.
- **Costs:** `game_market_listings` gains `average_after_sale`; the settings gain the day-of-income targets if `market-economy.md`'s targets are not yet stored values; the `--color-chart-minted` and `--color-chart-destroyed` tokens join `DESIGN.md`.

### AD-52 — Decks are 8 to 12 cards within a budget that reserve nothing

- **Binds:** CAP-40, CAP-49
- **Prevents:** a deck over budget or with a game twice; a deck blocking a trade, sale or entrustment; a deck read one way on a screen and another in a duel; two formulas for a card's cost, a deck's cost or "leaves a gap"; a budget written as a number outside the rules; a deck over budget entering a duel after a change of price; an order of cards that a rule reads.
- **Amended 2026-12-02 (duel beta):** supersedes the alpha's 12-slot decks, their `reserved` block, `RemoveFromDecks` and `DeckCoverage`.
- **Amended 2026-12-08 (lanes duel):** a card's cost and the deck budget are data of the rules version, read through one function; the order of a deck's cards carries no meaning; a deck is checked against the budget when it is frozen into a duel as well as when it is saved. Brought in line with the code: game decks store their card rows, and the editor saves through `SaveDeck` (there is no `SwapDeckCard`, `MoveDeckCard` or `RenameDeck`).
- **Amended 2026-12-09 (the locked rule, `change-lanes-duel.md` Section 4.5):** a deck holds 8 to 12 cards and version 3's deck budget is 85; the slot check of `game_deck_cards` stays 1 to 12 and the unvalidated 1 to 8 check is dropped, which reverses that line of AD-82.
- **Rule:**
  - Decks live in `Game`: `game_decks` (token, player, name of 1 to 24 characters, `recipe` (`stars`, `cults`, `balanced`) or none, `edited_at`) and `game_deck_cards` (deck, card-season, the card-season's card, slot 1 to 12, held by `game_deck_cards_slot_check`), unique on deck and slot and on deck and card. A deck holds 8 to 12 cards: the smallest and the largest deck are data of the rules version (8 and 12 under version 3), and `Game::Deck::SLOTS` runs 1 to 12. A slot is the card's place on the editor's sheet and nothing else: no rule, builder, view or duel reads an order of cards, and each duel shuffles the deck (AD-54). At most `Game::Capacity.limit(player, :deck)` decks (AD-62). A deck is seen only by its owner.
  - `Game::DuelRules.for(version).cost(attack, defence)` is the only formula for a card's cost and `.deck_budget` the only budget; decks are priced under `Game::DuelRules.current`, the version new duels start under (AD-54). Under version 3 a card costs its ATQ plus 1, 2, 4, 5 or 6 for a DEF of 1 to 5 (AD-53's values), and a deck of 8 to 12 cards at most 85; these figures are data of `DuelRules::V3` and are written nowhere else in the code. The deck builder's candidates, the bot's deck, the order of the challenge view and the editor all read that function; the server renders each card's cost and the budget into the page, and the browser only adds them up. No sum of ATQ and DEF and no budget figure is written anywhere else, locale strings included (they take the budget as a value).
  - A deck reserves nothing: AD-6's `reserved` never counts deck membership, and every free copy can be traded, sold, ordered away or entrusted.
  - A game deck is a `game_decks` row with a recipe and no `edited_at`. It stores its 8 to 12 card rows like any deck, written when it is created and rewritten only by the deploy step of a rules version (AD-82), never on a collection change. `Game::DeckBuilder`, one pure object, builds a recipe's 8 to 12 cards within the budget, each game once, ties broken by card-season id, so the same collection always gives the same deck; a recipe's aim is data of the rules version (under version 3: `stars` offensive, `balanced`, `cults` defensive, each within 85, its size of 8 to 12 cards and the cost range of its cards set by its story from the locked rule's sample `[ASSUMPTION]`). `Game::CreateGameDecks` creates the three once per player, at registration and in a `CreateGameDecksJob` that the `GameDecks` handler enqueues after an event that raises holdings, as soon as the collection can field a deck (`DeckBuilder.fieldable?`); `game_player_states.game_decks_created_at` marks it done, and a deleted game deck never comes back. The practice bot's deck (`Game::BotDeck`) is 8 to 12 games drawn from the published catalog within the same budget by the same cost. The names are stored in the locale of the creation; a created deck whose name is taken gets " 2", " 3".
  - `Game::EffectiveDeck.for(deck, candidates)` is the only way to read a deck's cards: its stored rows, each edition no longer owned replaced by the lowest owned edition of the same game that keeps the deck within budget, else an empty place. A deck is complete when at least 8 of its places hold a card, and incomplete below. `Game::PlayerDecks.listing` gives each deck its cost and whether it is over budget, which only a change of price can cause, since no save and no replacement passes the budget; nothing stores that mark. The deck list, the editor, the Deck tag, the challenge sheets, practice and the freeze read these two; nothing else reads `game_deck_cards` raw but the export, which lists the stored rows as they are.
  - The Deck tag names the decks holding an edition (`Game::DecksHolding`); its "leaves a gap" warning (`Game::DeckTags`) is `EffectiveDeck.for(deck, candidates less that copy)` coming out incomplete.
  - The editor's changes are operations under the player's bank lock, each publishing one event: `SaveDeck(name:, places:, token:)` writes the name and the twelve places in one go (the 9th to the 12th optional; fewer than 8 cards saves an incomplete deck) and creates the deck when it is given no token, and `DeleteDeck` deletes it. `CreateDeck(recipe: or copy:)`, `AddCardToDeck` and `RemoveCardFromDeck` exist and no screen calls them: one that a screen comes to call checks the budget as `SaveDeck` does, which `AddCardToDeck` does not today, and the others leave with the shooting play. The editor keeps its changes in its screen module until Save (AD-30). A save fails `:over_budget`, `:game_already_in_deck`, `:card_not_owned`, `:not_yet_ranked` (an edition with no ATQ never enters a deck) or `:too_many_decks`. The first write to a game deck sets `edited_at`: from then on it is the player's own and no deploy step rewrites it.
  - `Game::FrozenDeck.for(player, deck_token:, rules:)` is the only way a deck enters a duel (AD-54), priced under the rules of that duel's version: the chosen deck, else the player's most recently changed deck that is complete and within budget. It fails `:deck_over_budget` when the chosen deck, or with none chosen every complete deck, costs more than the budget, and `:deck_incomplete` when the chosen deck, or with none chosen every deck, holds fewer than 8 cards. The snapshot holds the deck's 8 to 12 cards. An edit after the freeze changes nothing for that duel.
- **Costs:** every reader of the alpha's deck share went in the beta release, with a test that a decked edition's last copy can be requested in a trade and sold to an order with `reserved` unchanged. For the lanes duel: `DeckBuilder::BUDGET` (read by `EffectiveDeck`, `SaveDeck`, the deck and challenge views and the editor's helper), `BotDeck`'s own reading of version 2's budget, the two `Candidate#cost`, the challenge view's sum, the sum in `deck_stats.ts` and the "90" of two locale keys give way to the one function, the browser taking each card's cost from the server's HTML; `DeckBuilder` and `BotDeck` stop sorting shields first, and `DeckStats`, on the server and in the browser, stops reading the first three places as a front row; the editor loses its move controls and gains the 9th to the 12th place; `Deck::SLOTS` and `SaveDeck`'s count of places go from 8 to 12; the 1 to 8 slot check `game_deck_cards_eight_slots_check`, added and never validated, is dropped and the validated 1 to 12 check `game_deck_cards_slot_check` kept (AD-82); the events `DeckCardMoved`, `DeckCardSwapped` and `DeckRenamed`, which no operation publishes, go with the shooting play. `DeckBuilder` runs when game decks are created and in AD-82's rebuild, not at each render.

### AD-53 — ATQ and DEF are catalog columns frozen at publication

- **Binds:** CAP-7, CAP-39, CAP-40
- **Prevents:** a value computed one way on a card face and another in a duel; values that move after publication; a card face needing a query per card; the deciles computed in two places.
- **Amended 2026-12-02 (duel beta):** supersedes `game_duel_stats`, its weekly computation, the editor's arrows and the Monday feed entry.
- **Amended 2026-12-08:** brought in line with the code: ATQ and DEF show on deck and duel screens only. In a lanes duel DEF counts double and a card has a cost, both data of the rules version (AD-52, AD-54), never of the catalog.
- **Rule:**
  - `catalog_card_seasons` holds `duel_attack` (1 to 10) and `duel_defence` (1 to 5), null together when the edition has no `review_count`, held by checks. `Catalog::PublishSeason` writes them in its transaction from the season's card-seasons: ATQ is the decile of `review_count`, DEF the decile of `rating` (Steam % positive) halved and rounded up, equal values sharing the decile of their middle rank. One pure object, `Catalog::DuelDeciles`, computes both; nothing else does.
  - They never change once written: a later season gives its own editions their own values; a republication recomputes nothing that is set.
  - The deck editor, the duel snapshots, the bots and the one card component read these columns with the card-season. The component draws them only where a screen asks for its duel form, which the deck and duel screens do and the collection, the market and the card detail do not; a card's cost is a further option of that form, used in the duel hand and the deck editor only. An edition with none shows "—".
- **Costs:** the deploy step computes every published season's values (AD-70); `game_duel_stats`, `ComputeDuelStats`, its recurring entries in both blocks, the `game:compute_first_duel_stats` call in `bin/docker-entrypoint`, `DuelStatsComputed` and the `duel_stats` feed kind go in AD-70's order.

### AD-54 — A duel is frozen decks and a list of moves

- **Binds:** CAP-41, CAP-42, CAP-50, CAP-52
- **Prevents:** a deck shown to the other player then changed; a placement submitted twice, late or for another turn; rules computed in two places or changed under a duel in progress; a rules version named outside its one entry; a draw order or an unrevealed placement reaching a client, by a row or by what a hand shows; a draw chosen by a client; a board and a history that disagree; two writers of a reveal or of a result; the game placing a card for a player.
- **Amended 2026-12-02 (duel beta):** rules version 2 replaces the Top Trump rounds; version-1 duels and their `game_duel_rounds` stay, read-only, for their history.
- **Amended 2026-12-08 (lanes duel):** rules version 3, the lanes duel, replaces the shooting duel as the mode that is played (`change-lanes-duel.md`, approved by the author); version-2 duels and their `game_duel_shots` stay, read-only, for their history until AD-82's last step. Brought in line with the code: there is no `LaunchDuel`, `WithdrawChallenge` or `accepted` duel (a stake comes only from a trade, AD-67), a snapshot holds `card_season_id`, `attack` and `defence`, and a seat stores its deck's token. Nothing of version 3 is built until the author locks the mode (AD-82).
- **Amended 2026-12-09 (the locked rule, `change-lanes-duel.md` Section 4.5, the author's lock of the mode):** 1 to 3 cards a turn, turn budgets of 20, 20, 21 and 21, snapshots of 8 to 12 cards; a seat with no room confirms a placement of no card, which is not an empty turn.
- **Rule:**
  - `Game::DuelRules.for(rules_version)` is the single entry to a version's rules and values, and `Game::DuelRules.current` the version new duels start under. Nothing outside `DuelRules` names `V2` or `V3`: code asks the version of the duel in hand what kind it is (`rounds`, `shooting`, `lanes`), and the lanes tables, columns and checks below serve every version from 3 until one changes their shape in its own expand. A duel takes `DuelRules.current` when its challenge or its practice is created and keeps it; every duel operation refuses a duel of another version than the current one (`:superseded`), and the deploy step of a new version ends the duels open under the old one, as AD-82 does for version 2. A published version's values never change; any change to a rule or a value, a tuning of the price included, is a new version, so that AD-57 reads each price apart. Version 1 is the alpha engine and version 2 the shooting engine, both kept to read their finished duels.
  - `game_duels` keeps its token, seats (AD-55), `rules_version`, `mode` (`live`, `deferred`, `practice`) and lifecycle: `challenged`, `cancelled`, `lapsed`, `active`, `finished` (`refused` stays in the state check for version-1 rows, and `accepted`, which no release ever wrote, only until a contraction removes it; no lanes duel takes either). For the lanes duel it gains `revealed_turns` (smallint, not null, default 0, 0 to 4: the turns revealed so far; an active duel awaits turn `revealed_turns` + 1), `turn_days` (1 to 3, set exactly when the mode is `deferred`) and `challenger_cards_out` and `opponent_cards_out` (smallint, not null, default 0). It reuses `challenger_cards` and `opponent_cards` (the snapshots), `challenger_draw_order` and `opponent_draw_order`, `challenger_score` and `opponent_score` (what each side's lanes have dealt; the cap of 10 in `game_duels_scores_check` becomes a bound of version 1, AD-82), `move_number`, `move_deadline_at`, `result`, `capsule` and `ending`, which for a lanes duel is `points`, `absence` or `removed`. A draw is a result, not an ending. Two checks bound to `rules_version >= 3` hold this: `game_duels_lanes_check` (the state neither `accepted` nor `refused`; an ending exactly when finished, one of the three; `revealed_turns` 0 to 4, below 4 while active; `turn_days` exactly when deferred, 1 to 3) and `game_duels_started_lanes_check`, an implication (an active or finished duel has `started_at`, both snapshots of 8 to 12 cards, and each draw order as long as its snapshot). Neither names a column of version 2 (`shooter`, the lives, `shot_days`), which a lanes duel leaves null, so that their contraction cannot take a check away.
  - Each seat's snapshot is written by the operation that commits that seat, through `FrozenDeck.for` (AD-52), under the duel's version, which refuses an incomplete deck and one over the budget of the duel's version: `ChallengeFriend` and `ChallengeFromTrade` the challenger's, `AcceptChallenge` the friend's, `StartPracticeDuel` both, the bot's from `Game::BotDeck`. A snapshot is the deck's 8 to 12 cards in an order that means nothing, each with its `card_season_id` and the card-season's `attack` and `defence` as cataloged; the seat stores the deck's token and, when the deck is a game deck never edited (`game_decks.recipe` set, `edited_at` null), its `recipe` (AD-57). After its snapshot a seat reads nothing from decks, holdings or the catalog's duel values.
  - The operation that starts the duel (`AcceptChallenge`, `StartPracticeDuel`) draws each seat's draw order with `SecureRandom`, a shuffle of that seat's snapshot indexes (0 to 7 for 8 cards, up to 0 to 11 for 12), stores both and sets the first deadline (AD-56). The orders go in `challenger_draw_order` and `opponent_draw_order`, the columns that held version 1's: they keep their role, stay in the schema for version 1's history whatever is contracted, and `Duel#draw_order` already reads them, so no column is added to a wide table. In a lanes duel they hold snapshot indexes, not card-season ids. A seat's hand is the first 4 cards of its order that it has not placed in a revealed turn, so it is refilled at a reveal and at no other time. Nothing else is drawn in a duel.
  - `game_duel_placements` holds one row per card placed: `duel_id`, `turn` (1 to 4), `role` (`challenger`, `opponent`), `position` (1 to 3, the order in which the seat's cards of that turn join their lanes), `card_index` (0 to 11, the card's index in the seat's snapshot), `lane` (1 to 3) and `created_at`, each range and `role` held by a check; `card_index` and `lane` are null together, only on a row of position 1, the placement of no card that a seat with no room confirms. It is unique on duel, turn, role and position, and on duel, role and card index. A seat's placement of a turn is its one to three rows, or its one row of no card, inserted together by one operation and final once written; position 1 always exists, so the first key refuses a second submission by the same seat for the same turn. Only rows of turns up to `revealed_turns` are replayed, shown, exported or counted; a row of the awaited turn is read by its own seat's view alone, and one left by a duel that ended before its reveal is read by nothing. Nothing else is stored about the board: lanes, wear and cards out are replayed.
  - `DuelRules::V3` holds as data: 3 lanes, 4 turns, a hand of 4, at most 3 cards a turn (`most_cards_a_turn`) and 3 a side in a lane, the turn budgets 20, 20, 21 and 21, the price of a card, decks of 8 to 12 cards and the deck budget of 85 (AD-52), DEF counted double in play, and the empty turns that lose: the second in a row in a live duel, the second of the duel in a deferred one. It is pure and rolls nothing. Its board (lanes, wear, cards out, scores, each seat's empty turns) is a value that holds no hand and no draw order. `reveal(board, challenger:, opponent:)` plays one turn from the two placements; `refusal(board, hand, role, cards)` answers nil or the code that refuses a placement and is the only test of legality, read by `PlaceCards`, `PlaceBotCards` and the planner.
  - A revealed turn plays as follows. Each card joins its lane behind the cards already there, in the order of its position. In each lane a side's ATQ is the sum over its cards still in, and its DEF the sum of what they have left, twice the cataloged value less their wear; a side scores max(0, its ATQ less the facing DEF), and its cards lose together what they block, min(the facing ATQ, their DEF), shared one point at a time in lane order from the card nearest the centre (the first placed), a card at 0 being skipped. The three lanes are counted on the board as revealed, before any wear of that turn; then the wear is applied and a card at 0 DEF is out for the rest of the duel: it leaves its lane, frees its place, and no longer strikes or blocks. After turn 4 the higher score wins and equal scores are a draw, both with ending `points`. A seat has no room in a turn when its three lanes hold 3 cards each or no card of its hand fits the turn's budget (an empty hand included); `DuelRules::V3` answers it from the board and the hand. Such a seat confirms a placement of no card, its turn is revealed empty, and it is not an empty turn. A seat's revealed turn with no row is an empty turn: the clock or the deadline closed it with nothing placed. Either turn is struck like any other, and when it is the empty turn that loses, the duel then ends with ending `absence` against that seat whatever the scores, as a draw when it is both seats' `[ASSUMPTION]`.
  - Every move is an operation: `ChallengeFriend(friend_token:, days:, deck_token:)`, which carries no stake, `ChallengeFromTrade`, `CancelChallenge`, `AcceptChallenge`, which starts the duel, `RefuseChallenge`, `LapseChallenge`, `StartPracticeDuel`, which hands back the player's practice duel still open, `PlaceCards(player:, token:, turn:, cards:)`, `PlaceBotCards(token:, turn:)`, `RevealOverdueTurn(token:, turn:)` and `ForfeitByAbsence(token:, turn:)`; `EndTradeChallenge` (AD-67), `EndChallengesOf` and `LoseByRemoval` end each duel they meet by the same steps. For each duel an operation locks as AD-10 says, checks the state, raises `move_number` and publishes one event; a silent refusal raises no `move_number` (AD-55). `move_number` is the duel's revision: the challenge operations still check it and every view carries it (AD-55), but it never refuses a placement, whose key is the turn and the seat. `ChallengeFriend` and `ChallengeFromTrade` check friendship and `open_to_friends?` (AD-13), and a challenge outlives neither: unfriending and going private end it through `EndChallengesOf`. There is no surrender; a duel is lost by absence only.
  - `PlaceCards` takes one to three cards, each a card index and a lane, in the order they join. Under the duel lock it first looks for the seat's rows of the submitted turn and returns them as success, whatever the payload and the duel's state; only then does it require an active duel awaiting that turn (`:turn_over`) and write what `refusal` lets through (`:no_card`, `:too_many_cards` at a fourth card, `:card_not_in_hand`, `:lane_full`, `:over_turn_budget`). The first placement of a turn publishes `Game::DuelCardsPlaced`, whose data names the duel, the seat and the turn, never a card or a lane. The placement that completes the turn reveals it in the same transaction and publishes `Game::DuelTurnRevealed` instead, or `Game::DuelFinished` when the reveal ends the duel. A player never submits an empty turn: `PlaceCards` with no card is the placement of no card, written as its one row and accepted only from a seat with no room (`:no_card` otherwise); it is a placement like any other for the reveal, the deadline and absence (AD-56) and the notice (AD-69). Only `RevealOverdueTurn` reveals a turn in which a seat has no row (AD-56).
  - Two steps of `Game::DuelTurnSteps` are the only writers of what a turn and an end change, whichever operation calls them. `reveal` (called by `PlaceCards`, `PlaceBotCards` and `RevealOverdueTurn`) runs the engine and writes only what it returns: the scores, the cards out, `revealed_turns`, the next deadline and both seats' notices (AD-69), and enqueues after commit the turn's deadline, reminder and bot jobs. `finish` (called by `reveal`, and by `ForfeitByAbsence` and `LoseByRemoval`, which end a duel without a reveal and leave its scores as they stand) writes the result and the ending, grants the capsule (AD-57), settles the stake (AD-67) and leaves the seats.
  - **Amended 2026-12-22 (AD-82, step 5):** `DuelView` is gone. A duel reaches a player through the view of its version, `LanesDuelView`, `VersionOneDuelView` or, before the start, `ChallengeView` (`LanesSeatView`, `RoundsSeatView` and `ChallengeSeatView` for the web layer); a finished version-2 duel is read from its row, and the export no longer lists its shots. What follows holds for `LanesDuelView`.
  - `Game::DuelView.for(duel, seat)` is the only way a duel reaches a player, pages, broadcasts, the bot and the export alike; it hands a duel to the view of its rules version, versions 1 and 2 being read-only. The lanes view is built from the replay of the revealed turns only: both hands face up, both sides of the three lanes, each card with its ATQ, its DEF left in play units (doubled, less wear) and its cost, each lane's figure, both scores, the awaited turn and its budget, the engine's board, and for each revealed turn each lane's two ATQ totals, two DEF totals and points dealt each way with each card's DEF before and after, which is what the journal, the staging of a reveal and a deferred duel's play-out read. Over that it lays the seat's own placement of the awaited turn once committed, and of the other seat's only whether it is ready: between a commit and the reveal the other seat's view changes by that mark and nothing else, its hand included. It also gives the deadline, in a live turn that waits for an absent seat that seat and the time its absence ends, and the turns after the seat's `seen_turn` as unseen (AD-56). It never gives either draw order, a pile beyond its count, or a row of the other seat for a turn not yet revealed. The screen module may add a hand card's figures to the lanes' to preview a placement the player has not committed (a lane's figure, the projected stretch of the bar, the budget left): it multiplies nothing, computes no strike and decides nothing, the server refuses what is not legal, and its sums are tested in Vitest on cases exported from the engine's tests. Before the start the view gives the other seat's snapshot only, sorted by cost then title then card-season token, never its deck's name. Duel pages and the seat channel read the primary; a policy refuses a viewer with no seat.
  - A practice duel is against the player's bot (`Game::PracticeBot`, one private `Accounts` player per human). `Game::DuelPlanner`, pure, picks the bot's placement from `DuelView.for` the bot's seat: it tries the sets of 1 to 3 cards `refusal` allows on the view's board with `reveal` (the placement of no card when it has no room), so its look ahead counts wear and it writes no strike of its own, and it can read neither the player's placement of the turn nor a draw order. It runs in `Game::DuelBotJob` on the `duel_bots` queue, outside any transaction, enqueued after commit when a turn opens; `PlaceBotCards(token:, turn:)` then locks, rechecks the turn and applies as `PlaceCards` does.
- **Costs:** `game_duel_placements` and the new `game_duels` columns, their checks added `NOT VALID` then validated in a second migration (AD-82); `DuelRules::V2` is named directly about 60 times, tests included, and `DuelRules.for` has no caller: every one moves behind `DuelRules.for` or `DuelRules.current`, and one test refuses `DuelRules::V` outside `DuelRules`. `Duel#shooting?` means version 2 and its negative version 1 at eleven call sites: each becomes a choice by the version's kind, and `LoseByRemoval`, `DuelDeadlines.settle`, `DuelStreamJob` and `DuelView.for` are each tested with a lanes duel (read as they stand, a ban would fail on one and no deadline or push would reach it). The readers of `shooter` and `shot_days` (`DuelInProgress`'s badge, `DeferredDuels.waiting?`, `TradeDuels`, `PlayerStream`, `DuelPushNotice`, `DuelChallenge`) and the lists of versions (`RecentDuels`, `PendingChallenge`, `ExportOf`, `DuelsAgenda`) learn the lanes duel. The finishing step, the snapshot and the enqueuing of jobs that `DuelShooting` holds for every duel operation move to `DuelTurnSteps` first; what is left of it retires in AD-82's order with `Shoot`, `PassTurn`, `PassOverdueTurn`, `PlayBotShot`, `SeeDuelShots`, `RemindDuelShot`, `Game::DuelShotPlayed`, `Game::DuelShotReminded`, the seum steps and queries and the version-2 planner; the `duels` and `duel_bots` queues share the default worker in `config/queue.yml`.

### AD-55 — Reachable friends and one stream per seat

- **Binds:** CAP-21, CAP-41, CAP-52
- **Prevents:** a live challenge sent to a friend with no page open; a secret pushed to the wrong player; a placement seen by the other seat before its turn is revealed; a deferred duel blocking a live one; a deferred seat lost because its page closed.
- **Amended 2026-12-02 (duel beta):** seats carry the mode; deferred seats keep no lease and are not limited.
- **Amended 2026-12-08 (lanes duel):** a seat's committed placement reaches the other seat as "ready" only. Brought in line with the code: a challenge has no launch or withdrawal.
- **Rule:**
  - Whether a player can receive a live challenge is read from `accounts_presences`: one row per open player stream, opened by `PlayerStreamChannel` on subscribe through `Accounts::OpenPresence`, renewed every 2 minutes on a 5-minute lease, closed on unsubscribe, expired rows purged every minute by `Accounts::PurgePresencesJob`; housekeeping writes with no event, never on the `accounts_players` row the market locks. `Accounts::ReachablePlayerIds` is the only reader and counts players in good standing only. (Amended 2026-12-09, author: replaces `reachable_until` and `NoteReachable`; the column is dropped in a later release.) One query, `Game::ReachableFriends`, feeds every live "DÉFIER" and a live `ChallengeFriend`. A deferred challenge goes to any friend `open_to_friends?`.
  - A challenge, its cancellation, acceptance and lapse reach both players on their private streams (AD-13). A refusal changes nothing the challenger's seat can observe: no `move_number`, no broadcast, no notice (a challenge from a trade is handed back instead, AD-67).
  - Each seat has its own Turbo Stream, named by the seat's opaque random key (`stream_key`) and the locale, subscribed only by that seat's player (`DuelSeatChannel`). After commit, `DuelStreamJob` on the `duels` queue renders `DuelView.for(duel, seat)` for each human seat and pushes it to that seat's stream only. Each view carries `move_number`, everything a seat must see raises it, and the screen drops a view whose number is not greater than the one it shows. A reload renders the same view.
  - A placement is secret until its turn is revealed. After `PlaceCards` commits, the job renders each seat its own view: the seat that placed sees its cards as committed, and the other seat's view says that seat is ready and nothing more (AD-54). The cards and lanes of an unrevealed placement appear in no stream, page, JSON, event data, log line or export that the other seat can read; the reveal is the view after `DuelTurnRevealed`, pushed to both seats by one job. A placement not yet committed never leaves the browser (AD-16), and a pushed view never discards it: the board's root controller applies the view (AD-30) and keeps the cards the player is laying out while the awaited turn is the same.
  - `game_duel_seats` carries `mode`, copied from the duel. Presence is a lease on live seats only: the seat channel sets `present_until` 5 s ahead and renews it every 2 s while subscribed `[ASSUMPTION]`, through `NoteDuelPresence`, which skips other seats: renewing the lease is a housekeeping write, and a seat that leaves or returns publishes `Game::DuelPresenceChanged`. The clock reads no lease of a deferred or practice seat, and in a live turn it reads the lease of each seat that has not placed (AD-56).
  - A player has at most one live seat seated and one invited, and one practice seat seated, each held by a partial unique index on `mode`; deferred seats are not limited. `busy?`, `seated?`, `HeldSeats`, `DuelInProgress` and `ReachableFriends` read live seats only.
- **Costs:** the new partial indexes built concurrently, the old global ones dropped after.

### AD-56 — The server keeps the clock

- **Binds:** CAP-41, CAP-42, CAP-52
- **Prevents:** a turn waiting forever; a time trusted from the client; a turn revealed over a placement that arrived in time; cards a player had laid out lost at 0; one seat's deadline differing from the other's; an absent live player losing before their 60 s; a deferred challenge with two endings; a practice turn closed on the human; a lost deadline or bot job.
- **Amended 2026-12-02 (duel beta):** the beta's times and the deferred deadlines.
- **Amended 2026-12-08 (lanes duel):** one deadline per turn, awaited from both seats; the times the author accepted for the lanes duel. Brought in line with the code: a live shot lasted 30 s, not 8, and a removed player's duels end through `LoseByRemoval`.
- **Rule:**
  - The duel row stores `move_deadline_at` for what is awaited: the answer to a challenge, then the turn, one deadline for both seats. The times are constants of `Game::DuelClock`, read by the operations and by the view's countdown alike. Live: 60 s to accept, then 45 s a turn, turn 1 from the acceptance's commit and a later turn from the previous reveal's commit plus the reveal's staging time. Deferred: 48 hours from the challenge for the acceptance and the first turn together, then `turn_days` days a turn from each reveal. Practice: the human has no clock, and the deadline is the bot's alone, 1 s after the turn opens.
  - A placement that commits while its turn is still awaited is in, whatever the clock: a deadline acts only through the operations below, under the duel lock. At 0 the board's root controller submits the placement it shows, if it holds a card, through `PlaceCards`; the server acts 2 s after the deadline on what is committed and places nothing for a player.
  - At the deadline `RevealOverdueTurn(token:, turn:)` reveals the turn with what is committed: a seat with no placement has an empty turn, and the engine ends the duel when that is the empty turn that loses (the second in a row live, the second of the duel deferred, AD-54). In a deferred duel that is the whole rule.
  - In a live duel a seat whose lease has lapsed is never given an empty turn: the clock acts on a seat that has not placed only at the later of the stored deadline and that seat's `present_until` plus 60 s, and `ForfeitByAbsence(token:, turn:)` then ends the duel against every seat in that case (ending `absence`), as a draw when it is both (author, 2026-12-09). When a seat returns before that, `NoteDuelPresence` moves the stored deadline to the later of itself and the return plus 45 s, once per seat and turn (`game_duel_seats.clock_restarted_turn`), and enqueues the deadline job again (author, 2026-12-09); the one deadline moves for both seats.
  - `LapseChallenge` ends a challenge not answered by its deadline, and a deferred duel in which neither seat has placed 48 hours after the challenge (`lapsed`, no result, no reward; it keeps its `started_at`, snapshots and draw orders, and its stake and its trade settle as a draw's do, AD-67). When one seat has placed by then, the other keeps until its acceptance plus `turn_days` if that is later, so that a late acceptance cannot cost the challenger a turn `[ASSUMPTION]`; the turn is then revealed and its turn is empty.
  - In a practice duel `RevealOverdueTurn` and `ForfeitByAbsence` refuse to act: past the deadline `Game::DuelDeadlines.settle` only enqueues `DuelBotJob` again while the bot has no row for the turn.
  - An operation that sets a deadline enqueues after commit `Game::DuelDeadlineJob` on the `duels` queue for the deadline plus 2 s, with the token and the awaited turn (0 for a challenge); `AcceptChallenge` always enqueues turn 1's. A deferred turn also enqueues `Game::DuelReminderJob` for 2 hours before the deadline, which runs `Game::RemindDuelTurn`, an operation that rechecks the turn, writes the reminder of each seat that has not placed (AD-69) and publishes `Game::DuelTurnReminded`. Only these jobs and `Game::SweepDuelDeadlinesJob` (every 10 s, both blocks of `config/recurring.yml`) act on deadlines, under the duel lock, when the turn still matches and the deadline has passed; `DuelDeadlines.settle` picks the operation from `DuelClock` and nothing else decides it. The sweep also catches a lost job, the bot's included; jobs skip a duel that is not a lanes duel.
  - A banned or deleted player loses every unfinished duel at once (author, 2026-12-02): the ban handler and `ReleasePlayer` run one step, `LoseByRemoval`, which finishes each active duel with ending `removed` against them and settles its stake (AD-67), ends their challenges not started as a lapse does, and enqueues the seat broadcasts after commit.
  - `game_duel_seats.seen_turn` is the last turn the seat has seen revealed, in every mode. `Game::SeeDuelTurns`, a housekeeping write on the seat from a POST, with no event and no `move_number`, sets it once the board has played a reveal; the view marks the turns after it, so that opening a deferred duel plays them out first and a reload replays nothing already seen.
- **Costs:** `game_duels.turn_days`, `game_duel_seats.seen_turn` and `clock_restarted_turn`; `DuelClock` stops naming one mover and answers per seat; `DuelsDue` and `DuelDeadlines.settle` learn the lanes duel; the jobs keep their class names, and one queued by the old code finds its version-2 duel ended and does nothing; `shot_days`, `seen_move_number` and `clock_restarted_move` leave in AD-82's last step. A live turn of 45 s is a timing limit the accessibility floor does not allow elsewhere; the author accepted it again for the lanes duel (2026-12-08).

### AD-57 — Rewards, records and measurement read the duel tables

- **Binds:** CAP-14, CAP-17, CAP-20, CAP-42, CAP-51, CAP-59
- **Prevents:** a capsule earned twice a day or over a removed player; a record reset by a tuning change or counting practice; a head-to-head stored apart from the duels it counts; a feat or an achievement earned by the other player's absence; a table of deck shapes that disagrees with the duels it counts, or that mixes two prices; an opponent's hidden cards in an export.
- **Amended 2026-12-02 (duel beta):** rewards and achievements turn on from rules version 2.
- **Amended 2026-12-08 (lanes duel):** the two feats, the achievements, the back-office figures and the export read lanes duels; the record of deck shapes and winners (CAP-59) is read from the stored snapshots, with no table of its own.
- **Amended 2026-12-09 (the locked rule):** decks hold 8 to 12 cards, so the record of deck shapes also reads each deck's size.
- **Rule:**
  - The finishing step (AD-54) grants the winner's duel capsule (the `duel` pack kind, AD-7) when the duel is not practice, has a winner, its ending is not `removed` (a win by `absence` grants it, (author, 2026-12-02)) and the winner has no duel pack for that UTC day (the unique index on player and `duel_day`); it stores `capsule`.
  - Records count duels since the beta, `rules_version >= 2`, whatever the version (author, 2026-12-02): wins, losses and draws and the head-to-head between two players (`Game::DuelRecord`) are queries over finished non-practice duels, on the reading role; nothing stores them. The two feats read the stored scores of the player's lanes wins ended `points`: Plus gros écart is the widest gap between the two scores, Victoires d'un point the wins by a gap of 1. The shooting duel's Plus beau coup and wins at 1 life were never built on the record, so the two feats are new lines and a new query. "Staked" is read from `game_duel_stakes`.
  - Duel achievements read the same duels through `AchievementProgress` (AD-37), keys unchanged; each metric names its rules versions in its own SQL, since the score columns mean one thing under version 1 and another in a lanes duel. The counting ones count as the record does, since the beta. The three restated ones read lanes wins ended `points`: none of the player's cards out (`challenger_cards_out` or `opponent_cards_out` at 0 for the winner's seat), a win by one point (the scores), a deck of Commune and Peu commune cards only (the seat's snapshot joined to its card-seasons' rarity). A win with each of the three game decks reads `game_duel_seats.recipe`, set at the freeze when the frozen deck is an unedited game deck. The seven duel metrics in the code are still the alpha's, and every duel achievement is withheld (`Achievements::OFFERED`): the release that first offers them grants what history already holds through AD-37's backfill, without a toast.
  - The back-office duel page (CAP-51) reads the same tables per `rules_version` (`Game::DuelBalance`): duels played, draws, the mean score and the mean gap of the duels ended `points`, the share of empty turns (a seat and a revealed turn with no placement row; a placement of no card is not one, AD-54), wins by absence, the staked share and capsules per pair; practice duels apart, with the players' win rate against the bot. Version 2's figures stay read from its shots while they exist.
  - The record of deck shapes (CAP-59) is `Game::DuelDeckShapes.call(rules_version)`, a query on the reading role over the finished non-practice duels of that version ended `points`: one line per duel with, for each seat's snapshot, its size (8 to 12 cards), its ATQ total, its DEF total and its cost by `DuelRules.for(rules_version).cost`, and the result. The back-office page groups the lines into its table of styles against each other. No table, column or job stores a shape: a snapshot is never rewritten, and a tuning of the price is a new version, so each version reads under its own price.
  - The export lists the player's decks, finished duels with their moves (a lanes duel's revealed placements and scores, a version-2 duel's shots, a version-1 duel's rounds), and stakes, the opponent unnamed; an unfinished duel appears as `DuelView.for` the player's seat, so without the other seat's unrevealed placement or either draw order. A deleted player's seat keeps its moves with no player.
- **Costs:** `game_duel_seats.recipe`; `DuelBalance` keeps its shot figures for version 2 only; the profile's two lines and the duel metrics are written, not converted; `RecentDuels` lists lanes duels.

### AD-58 — A buy order holds its price until it ends

- **Binds:** CAP-44, CAP-46, CAP-47
- **Prevents:** an order's money spent twice; two open orders of one player on one game; reachable rarities moving with the settings; an order bidding on an auction already open; an order left open past its end.
- **Amended 2026-11-24:** two statuses, `bid` and `beaten`, written only by `ListCard`'s conversion (AD-44).
- **Amended 2026-12-09 (author ratified):** `RepriceOrder` replaces an open order by one at a new price.
- **Rule:**
  - `game_market_orders`: token, player, `catalog_cards` id, `price` (`bigint`, `> 0`), settings version, status `open`, `served`, `expired`, `cancelled`, `withdrawn`, `bid` or `beaten`, `expires_at`, `created_at`, and once served `seller_id`, `served_card_season_id`, `served_at` and `average_after_sale`, set together (checked, as a listing's sold columns, AD-44). A partial unique index on player and card where `status = 'open'` holds one open order per player and game; `PlaceOrder` checks for one under the bank lock before inserting (`Failure(:order_already_open)`), the index the backstop.
  - An order is open while `status = 'open'` and `expires_at > now`. Every reader of orders (`EligibleOrders`, `BestVisibleOrder`, the order screens) treats a due order as ended, and every serving operation rechecks it under the order's lock with `now` read once after its locks. Only `ExpireOrder` writes `expired`; a due order not yet expired still blocks a new order on its game until the job runs, and its wanted row goes with `OrderExpired`.
  - An order reaches a rarity when that rarity's `minimum_price_<rarity>` in the order's stored version is at or below its price; `Game::Market::Order.reaching(rarity)` is the only formula. An order reaching no rarity is refused (`Failure(:order_below_minimum)`).
  - `Game::Market::PlaceOrder(player:, card:, price:, settings_token:)` runs under the player's bank lock: it refuses a closed market (`:market_closed`), a stale version (`:amounts_changed`), a game with no card-season in a published season (`Catalog::PublishedCardIds`, `:card_not_published`), and a price above `available` (`:more_than_available`); it sets `expires_at` from the version's `order_duration_days`, posts `hold` with `order_id` and publishes `Game::Market::OrderPlaced`. `CancelOrder` runs under the owner's bank lock, then the order row: an open order becomes `cancelled`, posts `release` and publishes `OrderCancelled`; it is allowed while the market is closed, as cancelling a listing is (AD-50). `RepriceOrder(player:, order_id:, price:, settings_token:)` runs under the owner's bank lock, then the order row: it refuses a stale version and an order that is not open, and does nothing at the same price; otherwise the order becomes `cancelled`, a new open order is created on the game at the new price with its own token and an `expires_at` drawn from the current version, one `release` of the old hold and one `hold` of the new price are posted (`:not_covered` when `available` plus the old hold cannot pay), and `OrderRepriced` is published.
  - `Game::Market::ExpireDueOrdersJob`, running while the market is closed too (AD-50), calls `ExpireOrder(player: owner, order_id:)` once per due open order, one per transaction, with `require_account`, reporting an error and moving on (AD-45's close). Under the owner's bank lock and the order row it rechecks that the order is open and due, then makes it `expired`, posts `release` and publishes `OrderExpired`; otherwise it does nothing.
  - Every order operation locks the owner's bank lock, then the order row (AD-10), and changes an order's status only from `open`. Only `ListCard`'s conversion (AD-44) moves an order into a bid: the leading order becomes `bid`, its held PiCoins becoming the listing leader's maximum, and the others become `beaten` with their PiCoins released. A `bid` or `beaten` order is ended: when its bid is later outbid, the maximum is released as any maximum is and the order does not reopen. `PlaceBid` and `CloseAuction` never read orders.
- **Costs:** besides the open unique index, each built concurrently in its own migration: a partial index on `expires_at` where open (the expiry job), one on card, price descending, `created_at` and id where open (`EligibleOrders`), one on `served_card_season_id` and `served_at` where served (`EditionPrice`, `EditionSales`); `ExpireDueOrdersJob` joins both blocks of `config/recurring.yml`.

### AD-59 — A direct sale serves the best eligible order the seller saw

- **Binds:** CAP-13, CAP-34, CAP-45, CAP-47
- **Prevents:** a sale to an order the seller did not see; a sale to one's own order; eligibility computed per screen; a copy sold to an order and listed at once; a wanted table half applied; a stamp paid with money the same validation was about to receive and then refused; a sale turned into an entrustment the seller never saw; a commission the seller did not confirm; a deck block, trade offer or listing freed by a sale.
- **Amended 2026-11-24:** `SellToOrder` and the table's `order` choice serve a Common or Uncommon only; the table's auction step is `ListCard`'s, with its conversion of orders (AD-44).
- **Amended 2026-12-08:** the direct sale is removed with the Common and Uncommon market. `Game::Market::SoldRarities` (Rare, Epic, Legendary) is the one rule naming what the market sells; `ListCard` and each auction line of `ApplyWantedChoices` refuse another rarity (`Failure(:rarity_not_sold)`), and `Order.reaching`, `OrderRarities`, `EligibleOrders`, `WantedCopies`, `WantedTable`, `SellableCopies` and `CardsToOrder` read it, so an order reaches Rare at least and a card published only below Rare takes none (`Failure(:order_below_minimum)`). `SellToOrder`, `OrderServing`, `BestEligibleOrder`, `DirectSale`, `EligibleOrders.draw`, `sales#sell` with its route and the table's `order` choice are gone; the table keeps two steps, auction and entrust. `OrderServed`, the `served` status, the `sales` of `WantedChoicesApplied` (always empty now) and their handlers stay, so past sales, the export and the alt signal still read; nothing publishes `OrderServed` any more. Sales and orders open on the two rarities run out with no data step. What the rule below says of the direct sale is history (author, 2026-12-08).
- **Rule:**
  - `Game::Market::EligibleOrders(card_season, except: seller)` is the only reader of eligibility, for the direct sale and for `ListCard`'s conversion: the open orders (AD-58) on the edition's game, not the seller's, reaching the edition's rarity, whose owner is neither banned nor deleted, best price first, then the oldest, then the lowest id. `BestEligibleOrder` is its first row. The listing form's banner, the entrust recap, the wanted table and the sales read them.
  - `Game::Market::SellToOrder(player: seller, card_season_id:, order_token:, settings_token:)` reads the best eligible order without a lock, takes both bank locks in ascending player id, checks the market is open and the version is current and the copy's rarity is Common or Uncommon (`Failure(:direct_sale_not_for_rarity)` otherwise), locks the seller's and the buyer's holdings in ascending player id, then the order row, and rechecks under those locks that the best eligible order, open and unexpired at the `now` it read, is still the one the seller saw; otherwise `Failure(:best_order_changed)`, and nothing moves. It needs one free copy (`:copy_not_free`).
  - It moves one free copy, releasing nothing (AD-45): the buyer's allocation received, the copy moved, set tiers recorded with `reached_by: "trade"`, unheld showcase entries removed, the edition price row refreshed and its average stored on the order (AD-47). The order becomes `served` with the seller, the card-season and `served_at`. One `Ledger.post`: `purchase` for the buyer (committed less the price) and `sale` for the seller, both with the order's version, and `commission` computed from and stamped with the version the seller confirmed, each with `order_id`; no stamp. It publishes `Game::Market::OrderServed`.
  - The Confier wanted table is one operation, `Game::Market::ApplyWantedChoices(player:, lines:, settings_token:)`, each line a card-season, its copies and a choice: `order` with the order tokens the table drew, `auction` with a starting price and duration, or `entrust`. The table draws each game's eligible orders best first across all its lines, each order assigned once, one copy each; a copy the table drew no order for is shown, and applied, as entrusted. A line above Uncommon offers no `order` choice: an `order` line on a Rare and above is refused (`:invalid_choices`), and its `auction` choice opens the listing with the conversion of orders (AD-44).
  - In one transaction it reads the drawn orders without a lock, takes the player's and every drawn order owner's bank locks in ascending player id, checks the market and the version, locks holdings, then the order rows in ascending id, and rechecks that each drawn order is open, unexpired and the best eligible order left for its copy after the earlier assignments. Otherwise, whatever happened to the order, `Failure(:best_order_changed)` names the changed lines and their new best order, and nothing moves.
  - Every field is checked before any write: each card-season's copies summed over every line against its free copies, a starting price under its minimum, a duration not offered, and stamps that `available` plus the validation's proceeds cannot pay, the entrustment proceeds computed from `CapLeft` in the table's order as the entrust step applies them. Any of these refuses the whole table with `Failure(:invalid_choices)` naming each invalid line and its code `[ASSUMPTION: the one failure that carries line detail beside its symbol, for the table's per-field refusals]`; a post that would send a wallet below zero is that failure, never an exception.
  - It then serves the orders (`SellToOrder`'s step), opens one listing per `auction` copy (`ListCard`'s step, its stamp included) and entrusts the `entrust` copies (`EntrustCards`' step, in the table's order, a copy over the daily cap skipped, named in the result and kept). Every step moves free copies and releases nothing. The edition price refreshes are collected and run after every move, in ascending card-season. One `Ledger.post` carries every entry (mint, stamps, purchases, sales, commissions), so the stamps net against the proceeds. Its steps publish nothing; it publishes one `Game::Market::WantedChoicesApplied` (AD-45). "Entrust them all anyway" is `EntrustCards` on every set-apart copy.
- **Costs:** `ListCard`'s listing step and `EntrustCards`' entrust step return their ledger entries instead of posting and publish nothing; the settlement step serves both a listing and an order, takes what it releases and the commission's version; `refresh_edition_price` writes `average_after_sale` on either.

### AD-60 — The Archive shop withdraws from the stock

- **Binds:** CAP-37, CAP-48
- **Prevents:** a copy sold that the Archives do not hold; a stock recomputed over a purchase; a row per Archive copy; an Archive purchase in the feed or the average price; a player buying every copy above Uncommon with PiCoins alone.
- **Amended 2026-11-24:** a purchase is capped per player, rarity and window above Uncommon.
- **Amended 2026-12-09 (author ratified):** the shop is a weekly list at the week's prices with one weekly purchase limit; Epics and Legendaries are auctioned (AD-44).
- **Rule:**
  - The shop is a weekly list. Every Monday 00:00 UTC the Brotherhood lists the same editions for every player, `archive_list_size` of them (back-office setting): up to 10 editions wanted by players, most sought first, then up to 10 Rares, then Uncommons and Commons drawn for the week, from the editions the Archives hold or sold since Monday (`Game::Market::ArchiveOffers`). Epics and Legendaries are not in the list; they are auctioned (AD-44).
  - `Game::Market::BuyFromArchives(player:, card_season_id:, purchase_token:, settings_token:, price:)` runs under the player's bank lock: it refuses a closed market (`:market_closed`), a stale version (`:amounts_changed`), an edition that is not on the week's list (`:not_in_shop`, or `:out_of_stock` when the Archives hold none), a price that is not the week's (`:amounts_changed`), a sixth purchase in the UTC week (`:archive_cap_reached`, checked before the balance), a price above `available` (`:more_than_available`) and an edition the player already bought this week (`:already_bought`); it locks the player's holding, then the card-season's stock row, refusing a missing row (`:out_of_stock`).
  - The confirmation carries a single-use purchase token; `game_market_archive_withdrawals` is unique on player and token, so a double click or a retried POST finds the purchase already made and buys nothing more (as a repeated trade send creates nothing, AD-8) (author, 2026-11-20).
  - It inserts a `game_market_archive_withdrawals` row (player, card-season, purchase token, price, settings version, time), decrements or deletes the stock row (AD-43), and moves one copy in, releasing nothing, as AD-45's settlement step does for a winner: allocation received, set tiers with `reached_by: "trade"`. It posts `archive_purchase` (`available` less the price), destroyed, and publishes `Game::Market::ArchivePurchased`, which no feed handler hears. It refreshes no edition price: an Archive purchase is not a sale.
  - Deposits per player and card-season stay the record of who entrusted; no row per copy (AD-6, AD-9). An Archive copy's provenance is the set of its edition's depositors: no copy or withdrawal is attributed to one depositor, and AD-63's signal names the tied depositor. Staff read deposits and withdrawals in the back-office; no player-facing query reads a depositor.
  - The shop reads the week's list at the week's prices and, for the viewer, what is left of the weekly limit. The count needs an index on `game_market_archive_withdrawals` by player and time, built concurrently in its own migration, and a rarity on the row or a join to the edition's rarity.

### AD-61 — Wanted is a table one operation writes

- **Binds:** CAP-29, CAP-44, CAP-45, CAP-46
- **Prevents:** two definitions of a wanted card; a count scanning every goal and custom set per card; a seeker's name reaching another player; a removed player counted; a row left by a goal removed without its event; two refreshes of one player racing.
- **Amended 2026-11-20:** the refresh after an event runs in a job, not in the event's transaction.
- **Amended 2026-12-09 (author ratified):** the event list is wider and the unban handler enqueues `RefreshWantedJob`.
- **Rule:**
  - `game_market_wanted` holds one row per player, `catalog_cards` id and reason (`goal` or `order`), unique on the three, and for `order` the order's reachable rarities (`rarities`, a `smallint[]` of tier integers written only from `Order.reaching`, null for `goal`) `[ASSUMPTION: stored so a count by edition needs no join to orders and settings]`.
  - Only `Game::Market::RefreshWanted.call(player)` writes it: it replaces the player's rows from `Game::GoalNeeds(player)`'s missing games and the player's open orders, writes none for a banned or deleted player, and publishes nothing. It runs only while its player's bank lock is held (it asserts the lock and never takes one) and inserts with `ON CONFLICT DO NOTHING`. A test refuses any other writer, as AD-41's does for the ledger.
  - The handler of every event that changes a player's goals, custom sets, holdings or orders enqueues after commit `Game::Market::RefreshWantedJob` for each player concerned (one job per player, deduplicated while one is pending), which runs `RebuildWanted` for that player; the table may lag a commit by the queue's delay, never a pack opening's request time (author, 2026-11-20, POST /packs p95): `PackOpened`, `TradeAccepted` and `AuctionSold` (both players), `OrderServed` (both), `WantedChoicesApplied` (the seller and each buyer), `CardsEntrusted`, `ArchivePurchased`, `GoalAdded`, `GoalRemoved`, `SlotBought` with a goal, `CustomSetEdited`, `CustomSetDeleted`, `OrderPlaced`, `OrderRepriced`, `OrderCancelled`, `OrderExpired`, `OrderWithdrawn`, `LibrarySetSynced`, `CardListed` (the owners of the orders it converts) and every `DuelFinished` (both players).
  - `Game::Market::RebuildWanted(player:)`, an `ApplicationOperation`, takes the bank lock, calls `RefreshWanted` and publishes nothing, a housekeeping write (AD-10). `Catalog::SeasonPublished`'s handler enqueues after commit `Game::Market::RebuildAllWantedJob` (queue `default`), which runs it for every player not removed, one per transaction, as `HealBanksJob` runs its operations (AD-7); the release runs the same job as a data step of its deploy. `Accounts::PlayerUnbanned`'s `Game` handler enqueues after commit `Game::Market::RefreshWantedJob` for that player.
  - A test compares `game_market_wanted` with a fresh `RefreshWanted` after every path that changes goals without `GoalRemoved`: goal completion, the season's goal removal and the custom set cascade.
  - Two queries read it, both skipping banned and deleted players and the given player, and both counting a `goal` row at every rarity and an `order` row at its `rarities` only: `WantingPlayers(card_season, except:)`, for the wanted notices' handler only, and `WantedCounts(card_ids, except: viewer)`, the distinct players per card and rarity. Pages get counts only; the player's own rows (the VOULUE tag, the market's wanted filter and its count) are read for their owner alone.
- **Costs:** `WantingPlayers` reads the table instead of goals, custom sets and holdings; `MarketsController#wanted_card_ids` and `ListingFilters.wanted` read the viewer's own rows instead of `goal_marks`.

### AD-62 — Capacity slots are bought counts

- **Binds:** CAP-27, CAP-28, CAP-40, CAP-49
- **Prevents:** a slot paid twice; a limit computed in several places; a ceiling passed by a race; a purchase that charges and leaves the action blocked; a player charged for a slot they already use.
- **Amended 2026-12-08:** a fourth kind, `sale`: 5 open sales free, 10 at most, slots 6 to 10 priced by the version's `slot_price_sale_<n>` (500, 1,000, 2,000, 3,000, 5,000). The kind check is widened expand/contract: `game_capacity_slots_kind_v2_check` added unvalidated, validated, then the old check dropped. `Game::Market::OpenSales` counts the seller's listings with status `open`, an ended one not yet closed included and the Archives' never. `ListCard`, and `ApplyWantedChoices` for each auction copy, read it after `lock_bank`, which `CancelListing`, `CloseAuction` and `WithdrawListing` also hold, and refuse `Failure(:sale_slots_full)` past `Game::Capacity.limit(player, :sale)`; in the table the lines past the room are refused as an unpaid stamp is and nothing is applied. `BuySlot` is unchanged; `slot_purchases` takes the capacity `sales`, and a bought slot returns to the sale form with the copy chosen. A seller above the limit keeps their sales and opens no other until under it; no grant is needed (author, 2026-12-08).
- **Rule:**
  - `game_capacity_slots` holds one row per player and kind (`goal`, `custom_set`, `deck`) with the `bought` count, unique on player and kind, checked between 1 and 5 for goals and custom sets and between 1 and 2 for decks; the goal position check (1 to 10, AD-35) holds the goal ceiling.
  - `Game::Capacity` holds the free counts (5, 5, 3) and the ceilings (10, 10, 5); `Game::Capacity.limit(player, kind)`, free plus bought, is the only limit every operation and screen reads (AD-35, AD-52).
  - `Game::BuySlot(player:, kind:, slot:, settings_token:)`, with the blocked action's input, runs under the player's bank lock, then the capacity row: it refuses a slot other than the current limit plus one (`:slot_already_bought`), a slot past the ceiling (`:slot_ceiling`), a stale version (`:amounts_changed`) and a price above `available` (`:more_than_available`); it prices the slot from the version's `slot_price_<kind>_<slot>` (AD-42), raises `bought`, posts `slot_purchase` (destroyed) through `Game::Market::Ledger`, last, and publishes one `Game::SlotBought` carrying the kind and the goal it added (AD-45). It never asks whether the market is open; a deadlock answers `:market_busy` (AD-40).
  - For a goal it adds the goal in the same transaction through the goal step, which publishes nothing here. It succeeds only when the step inserts a new goal; any other outcome, an existing goal included, rolls the whole transaction back with the step's code, and no slot or PiCoin moves. For a custom set or a deck the blocked action is opening its editor: the purchase raises the limit and its answer opens the editor, whose save creates the set or deck under the new limit `[ASSUMPTION: no custom set can be created empty, and the deck editor creates its deck on save]`.
  - A slot is kept for good: deleting a goal, custom set or deck never lowers `bought`.
  - A data migration grants free slots, with no ledger entry, computed per player when it runs: `custom_set` `max(0, custom sets - 5)` and `deck` `max(0, decks - 3)`, a row only where the grant is above zero. The old limits (10 custom sets, 5 decks) keep every grant within the bought bounds, so no player is left above their limit.
- **Costs:** `Game::CustomSet::PER_PLAYER`, `Game::Deck::PER_PLAYER` and the goals' cap of five give way to `Game::Capacity`, in their callers too: `app/views/library/_custom_sets.html.erb`, `app/views/pages/how_it_works.html.erb` and its copy in both locales, `app/models/deck_list.rb`; the limit screens show the next slot's price.

### AD-63 — Tied accounts are staff data a few queries read

- **Binds:** CAP-37, CAP-46, CAP-48
- **Prevents:** an alt's order shown to its main account as the price to beat; a tie computed two ways; a tie shown to a player; an Archive round trip between alts going unseen; staff data naming a deleted account.
- **Rule:**
  - `RefreshAltSignals` also replaces `game_market_tied_accounts` in its transaction (AD-48): one row per pair and signal, the lower account id first (checked), with the facts behind it. A pair is tied when a pair signal names it: one-way trades, sales outside price and minimum-price sales, the ties `bids_on_tied_seller` already reads. Served orders join the sale signals before the ties are computed; `archive_purchase_of_tied_deposit` and `order_sale_to_tied_buyer` read ties and make none. The refresh drops deleted accounts (`without_deleted_accounts`), and `ReleasePlayer` deletes a deleted account's rows (AD-46).
  - The rows are staff data, never shown or named to a player. Server-side, the stake operations refuse a tied pair with a reason that names no tie (AD-67), and `Game::Market::BestVisibleOrder(card, viewer)` reads them: the order form's best other order on the game, open, placed more than an hour ago, its owner neither banned nor deleted nor the viewer nor tied to the viewer; it returns a price only `[ASSUMPTION: the hour is a constant of the query, as the signal thresholds are of AltSignals]`.
  - A new signal, `archive_purchase_of_tied_deposit`: an Archive purchase within `MARKET_WINDOW_DAYS` of an edition whose deposit row of an account tied to the buyer was updated within the same window `[ASSUMPTION: a deposit row's updated_at is its last entrustment, the only time stored per player and edition]`.
  - The sale signals read served orders as sales beside sold listings, and a direct sale to an order of an account tied to the seller is the signal `order_sale_to_tied_buyer` `[ASSUMPTION: the signal's name and its reading of served orders; the decisions name only the Archive signal]`.
- **Costs:** `AltSignals::SIGNALS`, which `AltSignal` validates against, gains the two signals, each with its label in both locales.

### AD-64 — Job titles are stored grades per service

- **Binds:** CAP-22, CAP-13, CAP-17, CAP-23, CAP-8
- **Prevents:** a title computed from set tiers in one place and from grades in another; a grade that drops when thresholds float; two writers of a grade; a title stored as text; a first run flooding the feed.
- **Rule:**
  - `Game::Services` is one constant: the five services (`archives`, `bourse`, `exchanges`, `exploration`, `strategy`), each with its measure, its top feat's achievement key and its locale keys. `Game::ServiceMeasures`, one query on state tables (AD-37's rule: no event, no stored counter), returns each active member's figure per service, optionally over a time window: sets completed (`game_set_tiers` `complete` rows by `reached_at`), turnover (ledger `sale`, `purchase` and `mint` deltas by `created_at`, absolute), trades accepted (`closed_at`), first discoveries (`discovered_at`), duels finished without practice (`ended_at`). Days of service are distinct `game_daily_bonus_claims.day`. Active means a claim in the last 30 days; banned, deleted and bot accounts never count.
  - Tables: `game_service_thresholds` (service, grade 2 to 5, value, computed on; replaced daily), `game_service_grades` (player, service, grade; unique per player and service; a grade only rises, written by an upsert that keeps `GREATEST(old, new)`), `game_service_standings` (player, service, figure, percentile; replaced daily for active members), `game_service_snapshots` (the standings copied each Monday by week start, kept 12 weeks plus the current). `game_player_states` gains `worn_service` (nullable) and `title_display` (`post`, `none` or `staff`, default `post`).
  - `Game::ComputeServiceThresholds` and `Game::GradeMember(player:)` are `ApplicationOperation`s run nightly after the reconciliation by `Game::GradeMembersJob`, which computes thresholds and standings once, then runs one `GradeMember` per active member, each under the player's bank lock. A grade 2 to 5 needs the figure at the threshold of p50, p75, p90 or p97 of active members and the floor of 14, 30, 90 or 180 days; grade 5 also needs the service's top feat unlocked (AD-37). `GradeMember` raises grades, sets `worn_service` to the service of the highest grade, keeping the current one on a tie and replacing it only on a strictly higher grade, and publishes one `Game::MemberGraded` carrying the services and grades raised; it publishes nothing when none was.
  - The first run, a data step of the deploy that ships the titles, before the new code takes traffic, passes `retroactive: true` as AD-37's backfill does: handlers write no feed entry or notice. The same step (`game:grade_members_first_run` in `bin/docker-entrypoint`) then creates the Direction's one `reorganisation` feed entry, which is itself the marker that the first run is done.
  - A threshold is never below 1. Under 20 active members (`Services::MINIMUM_COHORT`) the job grades nobody and leaves thresholds and standings as they were.
  - Handlers of `Game::MemberGraded` (AD-10): from grade 3 a `promotion` feed entry, below it a notice to the player in the bell; a retroactive event writes neither. A member inactive for 30 days shows no title (`WornTitle` reads active status) and keeps every grade.
  - The first grading of a member with no stored grade is silent on any day. `game_weekly_pioneers` keeps one row per past week, its first of the pioneer ranking (the Exploration feat), kept without its player when the account is deleted, so a week is never awarded twice; `game:backfill_weekly_pioneers` names the weeks still missing at each boot. The race and the Committee do not name a member to a viewer who may not see their profile.
  - `Game::WornTitle.for_players(players)`, a query on the reading role, replaces `ProfileTitles` and `ActiveProfileTitle`: the staff title from role when `title_display` is `staff` (administrator "Conservateur des Archives", moderator "Officier"), else the seat, else the post of `worn_service` at its grade, none below grade 2 or when inactive or `none`. It returns keys; the text is the locale key `titles.<service>.<grade>` or `titles.<service>.seat`, never stored. `Game::ChooseTitleDisplay` replaces `ChooseProfileTitle`.
  - Retiring the set-tier titles is expand then contract: first the columns and tables above with the new reads, then a migration dropping `active_title_kind`, `active_title_key`, `active_title_rank` and their check constraint, in its own release step once no code reads them (`DropTheSetTitlesColumns`, 2026-12-22). `game_set_tiers` stays (backs, themes, recap).
- **Costs:** the feed's `KINDS` gains `promotion` and `nomination`; a bell line for a promotion and one for a dethroned seat holder; grades are not achievements, so `GrantAchievementsJob` ignores `Game::MemberGraded`.

### AD-65 — Seats are awarded once per season publication

- **Binds:** CAP-22, CAP-23, CAP-13
- **Amended 2026-12-15:** a member holds at most one seat. `Game::SeatAssignment` ranks each service's members of grade 3 or more, then assigns the seats: a member leading several races keeps the service where their stored percentile is best (tie: the larger lead over the runner-up, then `Services::KEYS` order), and each seat they leave goes to the next candidate of that race; a service left with no candidate stays vacant. `Game::AwardSeats` and `game:award_seats_first_run` both use it; the rule below says number one where the assignment now applies.
- **Prevents:** a seat held on a rolling window that flickers; two awards for one publication; a dethroned member's grade lost.
- **Rule:**
  - `game_service_seats` has one row per service and published season (unique), with the holder and the season number; the seat of a service is its latest row. A dethroned member keeps their grade rows, so returning to their grade is the absence of a row, not a write.
  - `Game::SeasonPublished`'s handler enqueues `Game::AwardSeatsJob` after commit, as it does for the duel stats. `Game::AwardSeats(season:)` reads `Game::ServiceMeasures` over the window of the season that ended (previous publication to this one), takes each service's number one among members of grade 3 or more in it (ties by the earlier last counted event, then player id), inserts its rows `ON CONFLICT DO NOTHING` (a second run changes nothing) and publishes one `Game::SeatsAwarded`. A service with no candidate gets a row with no holder: the seat is vacant, and the previous season's holder does not show past the publication.
  - Handlers: one `nomination` feed entry by the Direction (no player), a bell notice to each dethroned holder, and the season recap reads the table. `WornTitle` shows the seat title in place of the post.
- **Costs:** one job and one table; the recap screen's query (AD-11).

### AD-66 — The star and the metrics read stored standings

- **Binds:** CAP-22, CAP-8, CAP-11
- **Amended 2026-12-15:** the seat race of `Game::OwnMetrics` reads the same `Game::SeatAssignment` over the current window, so the number one is the member who would really take the seat; the player's rank and the member behind follow from the assigned order.
- **Prevents:** a percentile computed per request; a star shown where the profile is private; the owner's figures leaking.
- **Rule:**
  - `Game::ServiceStar.for(player, viewer)`, on the reading role, returns each service's grade, post key, figure and percentile from `game_service_standings` and `game_service_grades`, and the seat; nothing when the viewer may not see the profile (CAP-8). The dialog is a GET with no write.
  - `Game::OwnMetrics.for(player)`, readable only by the player (a Pundit policy), returns the next grade's conditions with the current and next thresholds, the threshold's rise over 4 weeks from `game_service_snapshots`, the nearest mutation, the 12-week series, and the seat race: the number one, the player and the member behind with the gap, computed by `ServiceMeasures` over the current season's window. The chart is a `ChartComponent` of kind `sparkline` or `line` (AD-51).
  - No database id appears in the dialog or the metrics (AD-15).
- **Costs:** snapshot copy each Monday by `Game::SnapshotStandingsJob`; the 12-week series has no point before the first snapshot.

### AD-67 — A stake is a reservation the finish settles

- **Binds:** CAP-53, CAP-11
- **Prevents:** a staked card traded or sold during the duel; a pot paid twice, one way or not at all; a stake left reserved after its challenge ended; a refusal the challenger can see; a double-or-nothing duel and its trade both settling; a tie shown to a player.
- **Amended 2026-12-08:** brought in line with the code as it stands since 2026-12-03: a stake comes only from a trade, so a challenge between friends carries none, and there is no `accepted` state, `LaunchDuel` or `WithdrawChallenge`. The lanes duel changes nothing here: a stake needs only a winner or a draw.
- **Rule:**
  - `game_duel_stakes` holds one row per staked card-season and side: duel, side, card-season, quantity and `reserved_at`, at most 4 card-seasons per side and at least 1 on each, as an AD-8 proposal side (author, 2026-12-02). Cards only; no ledger entry, stamp or commission.
  - A stake comes only from a trade: `ChallengeFriend` carries none. `ChallengeFromTrade` reserves the challenger's side as AD-8 reserves an offer; `AcceptChallenge` takes the friend's side from the trade's reservation (below) and starts the duel in the same transaction, under both bank locks (AD-10). There is no launch step.
  - Every end before the start (cancel, the refusal of a trade's challenge, lapse, unfriending, going private, a deletion) runs one step, `ReleaseStakes`, which releases what each side has reserved; two accounts that become tied end nothing, the acceptance fails and the challenge lapses at its deadline. A deferred duel that lapses after its acceptance, no card having been placed (AD-56), settles its stake and its trade as a draw does.
  - A refusal of a challenge between friends is silent: `RefuseChallenge` sets the friend's seat `left` and publishes an event only the friend's surfaces hear; at the deadline `LapseChallenge` ends it `lapsed`. Nothing the challenger reads differs from no answer. Refusing a trade's challenge hands the trade back: the challenge ends `cancelled` and the trade stays open at its terms.
  - The operation that finishes a staked duel moves the loser's side to the winner through `MoveHoldings`, with what a trade receipt runs (the published season, the pending allocation, set tiers with `reached_by: "trade"`, unheld showcase entries removed), and releases the winner's side; a draw moves nothing: it releases both sides, or, while the two are still friends, reopens the trade at its terms with its offer still reserved. `DuelFinished` joins AD-61's wanted-refresh events for both players. The pot is not in the feed `[ASSUMPTION]`.
  - A banned or deleted player's staked duel settles at once through `LoseByRemoval` (AD-56), for a deletion before `ReleasePlayer` deletes holdings: their side goes to the opponent, the opponent's side is released, the duel finishes with ending `removed` and no capsule (author, 2026-12-02); a staked challenge not started ends through `ReleaseStakes`. A duel lost by absence settles as any other.
  - Double-or-nothing: `ChallengeFromTrade(trade)`, a deferred challenge by the player who received the current proposal, stakes its request as the challenger's side and its offer as the friend's, stores the trade and its revision on the duel, and fails `:open_request` when a side is empty. The offer stays reserved by the trade; `AcceptChallenge` locks the trade row before the duel, fails `:trade_changed` unless the trade is open at the stored revision, moves that reservation to the stake and closes the trade (`duelled`). While the challenge is open, `AcceptTrade` and `CounterTrade` fail `:in_duel`, and cancelling or expiring the trade ends the challenge (`EndTradeChallenge`). A refusal, or a lapse before the acceptance, leaves the trade open at its terms; a lapse after it settles the trade as a draw does, where the shooting duel left it `duelled` for ever (AD-82 closes those); a trade is played as a duel once (`:duel_played`).
  - Accounts tied in `game_market_tied_accounts` (AD-63) cannot stake against each other: `ChallengeFromTrade` and its `AcceptChallenge` fail `:stake_unavailable`, a reason that names no tie; screens do not differ by tie. No alt signal reads a stake yet; settled stakes are to feed `RefreshAltSignals` as one-way transfers `[ASSUMPTION]`.
- **Costs:** `Game::ReservedCopies` gains the at-stake share ("En jeu"); `game_trades` gains the status `duelled`; `ReleasePlayer` deletes stakes after settling.

### AD-68 — Seum is a gauge per friend that one duel holds at a time `[RETIRED]`

- **Retired (author, 2026-12-08):** the lanes duel has no seum (`change-lanes-duel.md`; CAP-54 leaves the spec). The gauges players hold are deleted at the switch and `game_duel_seum`, `seum_ready` and the shots' `seum` leave in the contract release (AD-82). The rule below is kept as a record of what version 2 ran and binds nothing.

- **Binds:** CAP-54
- **Prevents:** one full gauge spent in two duels; seum spent by the game; a gauge read in two places.
- **Rule:**
  - `game_duel_seum` holds one row per player and opponent (directed): `notches` 0 to 3 and `held_by`, a duel or none. The finishing operation of a staked duel first frees this duel's holds, then raises the loser's notches against the winner by 1, capped at 3, and empties the winner's against the loser.
  - When a seat commits (AD-54) against a friend with a full gauge that no duel holds, the seat takes it: `held_by` is set and the seat's `seum_ready` is true. `Shoot(seum: true)` requires `seum_ready`, clears it and sets the gauge to 0 and free, in the shot's transaction; a pass or a bot shot never spends it. A duel that ends with it unspent, or never starts, frees the gauge, still full.
  - Seum rows are locked after the seats in AD-10's order. Rows stay when a friendship ends `[ASSUMPTION]`; `ReleasePlayer` deletes the rows naming the player on either side.
- **Costs:** the table; `seum_ready` on seats; `seum` on shots.

### AD-69 — Deferred duels tell the player through notices

- **Binds:** CAP-52
- **Prevents:** a deferred turn the player never hears of; a bell holding one line per turn; a "your turn" left to a seat that has placed; a push sent before commit; a refusal reaching the challenger.
- **Amended 2026-12-08 (lanes duel):** a turn is awaited from both seats, so each seat holds "your turn" until it has placed; `your_shot` and `to_launch` are no longer written.
- **Rule:**
  - `game_duel_notices` holds at most one line per player and deferred duel (unique), replaced as the duel moves: `received`, `your_turn`, `reminder`, `lapsed` for the challenge's sender, `finished`. In an active duel each seat that has not placed in the awaited turn holds `your_turn`, or `reminder` once reminded; the line of a seat that places is deleted in that transaction, and the reveal gives both seats `your_turn` for the next turn. The operations write it in their transaction (`DuelNotice.follow`); the bell hides it through `MarkBellRead` keys like every bell line. It replaces `DuelLine` for deferred duels; a live duel keeps its resume line.
  - Device pushes follow AD-44's path: the web-layer subscriber hears the deferred duel's events (sent, accepted, `DuelTurnRevealed`, `DuelTurnReminded`, lapsed, finished) and adds the push to an `AfterCommitBatch`. A reveal tells both seats it is their turn; a reminder goes to each seat that has not placed; `DuelCardsPlaced` sends nothing, since the other seat already holds its line `[ASSUMPTION]`. A refusal sends nothing to the challenger. A live duel sends no push.
  - The DUELS tab count is one query over À VOUS DE JOUER's rows: the challenges received and the deferred duels in which the player's seat has not placed in the awaited turn.
- **Costs:** the notice kind check gains `your_turn` (a new check added `NOT VALID`, validated, then the old one dropped, AD-82); a notice kind in the bell's union and the subscriber's map; `ReleasePlayer` deletes the player's notices.

### AD-70 — The duel beta ships in one order

- **Binds:** CAP-39, CAP-40, CAP-41, CAP-42
- **Prevents:** decked copies reserved forever; old code and new code each changing `reserved`; an alpha duel left with no engine; a check or index dropped before its rows; a queued job naming a removed class.
- **Amended 2026-12-08:** steps 1 to 3 ran with release 1.4.5 (2026-12-04), less two things: the 1 to 8 slot check was added and never validated, and the old job classes were removed, not kept as no-ops. Of step 4 the old seat indexes are gone; the rest has not run and becomes AD-82's first step. Brought in line with the code: step 2's game decks were created with their card rows by `ReplaceAlphaDecks`, for the players whose collection could field one. The lanes duel follows the same order (AD-82).
- **Rule:**
  - Before the deploy, a read-only count in production of decked editions whose holding has `reserved < 1`.
  - 1. Expand migrations: the new columns and tables of AD-52 to AD-69, per-version and slot checks `NOT VALID`, new indexes concurrently, the `duel_bots` queue.
  - 2. A data step before the new code takes traffic, as AD-37's backfill, one player per transaction under the bank lock: every version-1 duel not ended becomes `lapsed` (challenged) or `cancelled` (active), with no result or reward and its seats `left`; `reserved` drops by 1 for each edition in the player's alpha decks (`WHERE reserved >= 1`, rows skipped reported), then the alpha decks are deleted and the three game deck rows created; then, once, every published season's ATQ and DEF and the deletion of `duel_stats` feed entries.
  - 3. The new code, with the removed job classes kept as no-ops for one release and an announcement that decks were replaced; then the checks validated.
  - 4. A later release contracts: `game_duel_stats`, `practice`, `bot_archetype`, `forfeited_by`, the old seat indexes, the `duel_stats` feed kind and its checks and index.
- **Costs:** two releases; the step's report read before validating.

### AD-71 — Squads are a namespace of Game, and one concept answers "are they connected"

- **Binds:** CAP-55, CAP-56, CAP-57, CAP-8, CAP-10, CAP-11, CAP-41, CAP-52, CAP-53
- **Prevents:** a squad domain that `Game` and `Squads` each depend on (a cycle packwerk refuses); squadmates who may trade but not see each other's profile; a squadmate counted as a friend in one query and not in another; a stored friendship that outlives the squad; a new feature that reads `game_friendships` directly, in SQL a CI check cannot see; an unfriend that cancels what a squad still allows; a handler that publishes.
- **Amended 2026-12-08:** brought in line with the code: a challenge has no launch step and no `accepted` state, so the pending challenges of a pair are the `challenged` ones, ended through `EndChallengesOf`.
- **Rule:**
  - Squads, wars, conversations and their queries live in `Game` under `Game::Squads` and `Game::Conversations`, as `Game::Market` does. Packwerk's arrows are unchanged. The duel operations this release names (`ChallengeFriend`, `ChallengeFromTrade`, `AcceptChallenge`, `Game::ReachableFriends`, AD-54) and `Game::ServiceMeasures` (AD-64) are specified in the spine and built by their own epics; AD-80 orders the social release after them.
  - `Game::Connections` is the one read concept for "these two players may treat each other as friends": a friendship row or the same current squad. It answers `connected?(a, b)`, `among(viewer, player_ids)` (one query, for lists and the feed), `ids_for(player, kinds:)` (`friend`, `squadmate`, both by default), `kind(a, b)` (`friend`, `squadmate` or `both`), `since(a, b)` (the friendship's `created_at`; for a squadmate the later of the two `joined_at`) and `scope(player)` (a relation of connected player ids, for joins and raw SQL). It creates and stores nothing, and a squadmate never gets a `game_friendships` row (spec CAP-55).
  - Two tests exist, and the code keeps both. Every gate and every list asks `Connections`: `FriendsOf` (the Friends tab, and `GrandInventoriesController` and `PioneerRankingsController` through it), `FriendsPresence` (including `online_count`'s raw SQL), `FriendsHolding`, `Counterparts` (so `PlayerStream` and `ExportOf`), `TradeSuggestions` (its `friendship_dates` becomes `Connections.since`), `FortuneBoard`, the feed's Friends tab, `ShellHelper#shell_friends_online`, the trade operations' check (`TradeSteps#friends`, `TradeProposals#befriended?`), `FriendProfilesController`, the duel gates (`Game::DuelEligibility`, AD-75) and `Game::Visibility.visible?`, whose friendship fallback becomes `Connections`; `Game::Visibility.open_to_friends?` reads no friendship and does not change. `Game::FriendshipBetween` stays the row test of the friendship itself: `RemoveFriend`, `SendInvitation` (`:already_friends`), `ProfileRelation`, `InviteLinksController` and `InviteCandidates`, so two squadmates can still become friends and `kind` then answers `both`. The friends achievements (`friends_10`, `friends_25`, `friends_50`) keep counting friendship rows in `AchievementProgress`'s own SQL; a squadmate earns none. `ExportOf` counts friends through `ids_for(player, kinds: [:friend])` and lists the squad apart.
  - `FortuneBoard` and `FriendsHolding` count squadmates as friends because the spec says every friendship gate does; the author confirmed it on 2026-12-02.
  - A CI check, `script/check_friendship_references` (run by `bin/ci` and the workflow like AD-22's other checks; tests exempt), refuses the constant `Friendship` and the table name `game_friendships` in any file but `Connections`, `FriendshipBetween`, `AcceptInvitation`, `RemoveFriend`, `DropFriendsAndTrades` with `Game::DropFriendsAndTradesJob`, `InviteCandidates` and `AchievementProgress`.
  - Two screens tell the kinds apart: the Amis screen lists friends and squadmates in separate sections (a player who is both is listed as a squadmate only), and the remove-friend dialog counts only the trades cancelled once no connection remains. `RemoveFriend` cancels the pair's open trades and pending challenges only when `Connections.connected?` is false after the row is deleted; the dialog's count and the operation read the same check.
  - Whatever ends a squad connection (`LeaveSquad`, `RemoveFromSquad` or `RemovePlayerFromSquad`, AD-72) runs one step, `Game::Squads::Departure`. In the same transaction it cancels the open trades and the pending challenges (`challenged`; an `active` duel finishes) between the player and every other player that no connection still allows, releasing reservations as AD-8 and AD-67 do, challenges through `EndChallengesOf` and its `ReleaseStakes` step (AD-54, AD-67). The partners are read from the player's own trade and challenge rows and locked with the player's bank lock in ascending id, as `DropFriendsAndTrades` does, never from the squad's member list, so a member who joins mid-leave is covered; a partner found only after the locks restarts the step once with the wider set. AD-75 adds what a departure does to war challenges.
  - `RemovePlayerFromSquad` is one more step of `DropFriendsAndTrades` (which a ban, a deletion through `ReleasePlayer` and the sweep behind `game:drop_friends_and_trades` already run; the sweep's `players_with_ties` gains `game_squad_members`) and of `Handlers::VisibilityChanged` (going private). It is called by handlers and publishes no event (AD-10); the outer event is the one published, and its subscribers re-read what changed, as AD-14 already has `PlayerStream` do.
  - `Counterparts` returns `Connections.ids_for`, so `PlayerStream` (subscribed before the handlers, so it reads ties before they are dropped) tells a squadmate's `friends` topic on a ban, a deletion or going private; each squad event carries the squad token and the player ids of the members it concerns, and `PlayerStream` adds a `friends` notice for each of them.
- **Costs:** about two dozen read sites change; each friendship test gains a squadmate case; `Connections` gains an index-backed `among` and `scope`; one new CI script; the sweep and `DropFriendsAndTrades` learn squads.

### AD-72 — A squad is rows and constants; its operations are the only writers

- **Binds:** CAP-55, CAP-14
- **Prevents:** two squads with one name; a player in two squads; a leaderless squad; a crest stored as free data; a squad id in a URL; a removed player who rejoins at once; two stories reading the same leader, name or invitation rule differently; a squad line in the bell with no table.
- **Rule:**
  - Tables:
    - `game_squads`: token, `serial` (a display number, never a key; a global sequence, so it leaks the number of squads ever created, which is accepted), `name`, `name_key`, `visibility` (`public` or `private`), `leader_id`, the crest keys `crest_shape`, `crest_pattern`, `crest_color_1`, `crest_color_2`, `crest_icon`, `name_review` (AD-77) with `name_review_at`, `renamed_on` and `renames_today`, `created_at`, `dissolved_at`.
    - `game_squad_members`: squad, player (unique), `joined_at`; a row deleted on leaving.
    - `game_squad_invitations`: token, squad, inviter, invitee, `status` (`pending`, `accepted`, `ignored`, `expired`, `void`), `expires_at`; a partial unique index on (squad, invitee) where `pending`.
    - `game_squad_exclusions`: squad, player, `created_at`; unique per squad and player.
    - `game_squad_notices`: player, `kind` (`war_started`, `war_result`, `removed`, `invitation`, `name_hidden`), subject token (a war, squad or invitation token), `created_at`; unique per player, kind and subject.
  - `name_key` is the name under NFKC, case-folded, accents removed and every non-alphanumeric dropped; the name is 3 to 24 characters, refuses control, zero-width and bidi characters, and refuses a name whose key matches the placeholder's (AD-77). A partial unique index on `name_key` where `dissolved_at` is null makes a name unique ignoring case and look-alikes. The crest pieces (six shapes, six patterns, the palette, eight pixel icons) are one constant in code, as AD-25 keeps card backs; the columns hold their keys and the operation validates a key against the constant, the database keeping only `NOT NULL` and length checks. Nothing is uploaded.
  - One current member per player is the unique index on `game_squad_members.player_id`; at most 5 members is checked under a lock on the squad row. A private squad is joined only through an invitation; a public one by `JoinSquad`; neither admits a private-profile player (`open_to_friends?`, AD-13).
  - Lock order is AD-10's: a join or an answer first takes the joining player's `accounts_players` row `FOR SHARE` and rechecks `open_to_friends?` under it, as the visibility and ban handlers take it by updating it; then bank locks where trades are cancelled, then the squad row, then war rows. Every leader-only operation re-reads `leader_id` under the squad lock and fails `:not_leader`; every check comes after the locks.
  - Operations and their failures:
    - `CreateSquad`, `RenameSquad` (at most 3 a day), `SetSquadVisibility`, `SetSquadCrest`, `HandOverSquadLeadership`: leader only where they change a squad.
    - `JoinSquad` fails `:squad_dissolved`, `:squad_private`, `:squad_full`, `:already_in_squad` (a unique-index violation maps here), `:profile_private` and `:removed_from_squad`.
    - `InviteToSquad` requires an invitee who is a friend of the leader by a real `Friendship` row (the row test, not `Connections`), in no squad and `open_to_friends?`; at most 10 pending invitations per squad; it clears the invitee's `game_squad_exclusions` row for that squad (the only way back after a removal) and writes the `invitation` notice. Failures `:not_a_friend`, `:invitee_in_squad`, `:profile_private`, `:squad_full`, `:too_many_invitations`, `:already_invited`.
    - `AnswerSquadInvitation` re-checks, under the locks, seat, membership, visibility, standing and expiry; an accepted invitation joins as `JoinSquad` does. A pending invitation becomes `void` when the invitee joins another squad or the squad fills, and `expired` past `expires_at` (7 days after sending; filtered on read, and set by the sweep below).
    - `LeaveSquad` is a voluntary leave: a leader first passes the role with `HandOverSquadLeadership`, except the only member, who leaves by dissolving; the last member leaving sets `dissolved_at` and voids the squad's invitations.
    - `RemoveFromSquad` is the leader's removal of another member: it writes the exclusion row and the `removed` notice.
    - `RemovePlayerFromSquad` is the departure of a ban, a deletion or going private (AD-71), and needs no hand-over: if the player led, the remaining member with the earliest `joined_at` (then the lowest player id) becomes leader, else the squad dissolves. It publishes no event and is called only by handlers and `SweepJob`, whose outer operation or housekeeping publishes none (AD-10).
    - Every operation but `RemovePlayerFromSquad` publishes one event (AD-10): `Game::SquadCreated`, `SquadJoined`, `SquadLeft`, `SquadMemberRemoved`, `SquadLeadershipHandedOver`, `SquadRenamed`, `SquadVisibilityChanged`, `SquadCrestSet`, `SquadInvitationSent`, `SquadInvitationAnswered`, each carrying the squad token and the ids of the players it concerns. All run `Departure` (AD-71) where a connection ends. A Pundit policy per action (AD-14).
  - A player changes squad as often as they like, with no cooldown (author, 2026-12-17): join, leave, create, invite and rename carry Rails `rate_limit` through `ApplicationController.throttle_player` (Conventions: Abuse).
  - `Game::Squads::SweepJob`, hourly in both blocks of `config/recurring.yml`, runs the housekeeping operations (publishing nothing, as AD-10 allows): it sets `expired` on invitations past `expires_at`, runs AD-77's name sweeps, and runs `ReconcileMembers`, which runs `RemovePlayerFromSquad` for any member who is private, banned or deleted, so a join that raced a visibility change is evicted within the hour.
  - The squad's URL carries its token (AD-15). The directory is a query on the reading role: squads with `visibility = public` and `dissolved_at IS NULL`, free seats first, then most wars won (settled wars won), each name through `Game::Squads::DisplayName` (AD-77). A dissolved squad's name still shows in its wars and palmarès; its page answers 404.
  - `Game::Squads::CrestsOf.for(players)` returns, in one query on the reading role, each player's crest and the squad's display name; `PlayerNameComponent` (AD-49) takes it as it takes `friends:`, so a feed page, a ranking or a profile never queries per player.
  - Squad and war bell lines come from `game_squad_notices`, written by the handlers of the squad and war events in their transaction (new rows, AD-10), carrying tokens only (the name is rendered at read through `DisplayName`), shown in the bell's union and hidden through `MarkBellRead` keys like AD-69's lines, and deleted by `ReleasePlayer`.
  - Deleting an account and the export (these amend AD-14's lists): `ReleasePlayer` runs `RemovePlayerFromSquad` through `DropFriendsAndTrades`, then deletes the player's invitations on either side, exclusions, squad notices, messages and read pointers (AD-78); roster rows (AD-73) stay and name the anonymised player. `PlayerExport` (web layer) adds, through `Game::ExportOf`, the squad (name, crest, role, `joined_at`), invitations, roster rows with `left_at` and war capsules, and the reports the player filed with their `subject_text` (AD-81).
- **Costs:** a `serial` sequence; the directory, the Amis screen and `CrestsOf` read the tables; the sweep job; `ReleasePlayer`, `DropFriendsAndTrades` and `PlayerExport` learn squads.

### AD-73 — A war is two sides over a fixed window, paired and settled by an hourly idempotent job

- **Binds:** CAP-56
- **Prevents:** a roster that moves during the war; a pairing run twice, concurrently or half done; a war that never settles; a squad paired with itself; a member counted for a war they joined late; one failing unit blocking every other; a Monday the job never ran; an unpaired squad nobody can explain.
- **Rule:**
  - Tables:
    - `game_squad_war_rounds` (`starts_at`, unique): the once-per-week marker.
    - `game_squad_wars`: token, `starts_at` (references the round), `ends_at` (checked equal to `starts_at` plus 7 days; `starts_at` checked to be a Monday, as `game_fortunes_week_start_monday_check`), `status` (`running` or `settled`), `winner_side_id`, `decided_by` (`fronts`, `capsules`, `sales` or `age`), `settled_at`; unique (id, `starts_at`).
    - `game_squad_war_sides`: war, `starts_at` (repeated from the war and held equal by the composite foreign key (war, `starts_at`)), squad, the settled figures `duels`, `capsules`, `sales`, `fronts_won`; unique (squad, `starts_at`) and (war, squad); unique (id, `starts_at`).
    - `game_squad_war_members`: side, `starts_at` (composite foreign key to the side), player, `left_at`, `capsule_pack_id` (AD-76; unique, nullable); unique (player, `starts_at`), so one player is on at most one roster a week.
    - `game_squad_sit_outs`: squad, `starts_at`, `reason` (`ineligible` or `odd`); unique per squad and week.
    A week is the ISO week (Conventions: Time): `starts_at` is Monday 00:00 UTC, `ends_at` the next Monday.
  - `Game::Squads::WeeklyWarsJob` runs every hour on the hour, so the Monday 00:00 run is the first of the week (both blocks of `config/recurring.yml`) and is idempotent. Under a week-level advisory lock, so two runs never overlap, it first runs `SettleWar` for every `running` war whose `ends_at` plus `SETTLEMENT_GRACE` (5 minutes, a constant) has passed, then pairs the current week when `starts_at` is not before `FIRST_WAR_MONDAY` (a constant set in the release, AD-80) and the run is within `PAIRING_WINDOW` (24 hours) of `starts_at`; past weeks are never paired late. A round started late still uses the Monday window, so a missed Monday is caught up by the next hourly run. Each unit is its own operation, transaction and event (AD-3, AD-10); a failing unit is logged and retried by the next run and blocks none.
  - `Game::Squads::StartRound(starts_at)` creates the round row (a rerun finds it) and returns the pairs: the squads with no side and no sit-out row that week, eligible when they hold at least 2 active members by `Game::ActiveMembers.as_of(starts_at)` among their members with `joined_at <= starts_at`, ordered by a shuffle seeded with the week's start, one that sat out last week first (read from `game_squad_sit_outs`, not recomputed), paired two by two and avoiding last week's opponent when another is free. It writes a `game_squad_sit_outs` row for each ineligible squad and for an odd squad, so the Pont says "Pas d'adversaire cette semaine" or "Il faut 2 membres actifs" from stored facts, and a rerun cannot flip them. It publishes `Game::SquadRoundStarted`. `Game::ActiveMembers.as_of(time)` is one query, defined once and also called by `Game::ServiceMeasures` (AD-64): a bonus claimed in the 30 days before `time` in `game_daily_bonus_claims`, banned, deleted and bot accounts excluded.
  - `Game::Squads::PairWar(squad_a, squad_b, round)` is one pair, one transaction: it locks the two squad rows in ascending id (AD-10), fails `:already_paired` or `:squad_dissolved` when either already has a side that week or is dissolved (the job goes on to the next pair), creates the war, its two sides and a roster row for each member with `joined_at <= starts_at` (a member who joined later plays the next war; one who left before the run is accepted as lost), and publishes `Game::SquadWarStarted`, whose handler writes the `war_started` notices. A rerun skips squads already paired and never re-pairs.
  - A member who leaves or is removed while `now < ends_at` gets `left_at` on their roster row (the war row, then the roster rows, taken after the squad row, AD-10) and loses that war's capsule; the figures they produced still count for the side, a deleted account's excepted (AD-74).
  - `Game::Squads::CurrentWar.for(squad)` is the war whose window contains `now`; an ended war not yet settled reads "settling" and offers no new challenge. A squad's page and the palmarès read settled wars.
- **Costs:** an hourly recurring entry in both blocks of `config/recurring.yml`, whose constants are first settings tuned like AD-24's windows; the pairing is a first rule; five tables.

### AD-74 — War figures are read from their sources; settlement stores the result

- **Binds:** CAP-56, CAP-41
- **Prevents:** a stored counter that drifts from what happened; an event missed or replayed changing a score; a front counted two ways on two screens; a tie settled with a figure nobody can read; a duel that ended after the war counted for it; a win nobody played.
- **Rule:**
  - As AD-37 does for achievements and AD-64 for services, the live figures are one query on state tables, `Game::Squads::WarFigures.for(war)`, with no event and no stored counter. For each side's roster and the window `[starts_at, ends_at)`, on stored timestamps, excluding roster members whose account is deleted:
    - Duels: `game_duels` rows with the war's reference (AD-75) and `state = 'finished'`, not practice, `result <> 'draw'`, `ending <> 'removed'` and `ended_at` in the window (a win by absence counts; a cancelled or lapsed row never does), joined to the `game_duel_seats` row whose `role` equals `result`: the figure is the win of that seat's player, who is on the roster of one side, since the reference fixes opposing rosters.
    - Capsules: `game_packs` of kind `regular` with `opened_at` in the window, opened by a roster member; no special kind counts.
    - Sales (author, 2026-12-17, in place of the fees paid): the gross `available_delta` of the roster members' `sale` entries in `game_market_ledger_entries` (AD-41) created in the window, before the commission. A sale whose buyer (the `purchase` entry on the same listing or order) is on the seller's own roster, or is an account tied to the seller (`game_market_tied_accounts`), counts for nothing. The core asks it through `Game::MarketPort.sale_revenue(seller_ids:, window:, excluded_buyers:)`, which the market answers in one grouped query plus one tied-account lookup, `excluded_buyers` mapping each member to their own side's roster; the core never names the ledger.
  - A member removed from the squad keeps their figures in the war. A deleted account's figures leave with the account (erasure, AD-14): its seats lose their player, `ReleasePlayer` deletes its packs, and the query excludes it, so a running war loses them; a settled war keeps the stored figures. The migrations add the indexes the queries need: `game_duels` on `squad_war_id` (partial, where not null), `game_packs` on (`player_id`, `opened_at`) where the kind is `regular`, and `game_market_ledger_entries` on (`player_id`, `created_at`) where the kind is `sale`; the seat and roster lookups use the existing `player_id` indexes and `game_squad_war_members (player_id, starts_at)`.
  - The Pont's panel, the war screen's three fronts and each member's table read the same query; a member row is its per-member grouping. A front is won by the larger figure; a level front is no one's. The war is won by the side with more fronts won, else by more capsules, else by more sales revenue, `decided_by` recording which. When all three are level, the side whose squad is older (`game_squads.created_at`, then the lower id) wins, `decided_by` `age`: the spec stops at sales revenue, so this last resort is an addition the author confirms (Deferred).
  - `Game::Squads::SettleWar(war)` runs once per war, once `ends_at` plus `SETTLEMENT_GRACE` has passed (AD-73), and counts only rows with `ended_at < ends_at`: a duel that ends by absence after `ends_at` counts for nobody. In one transaction it locks the war's two squad rows, then the war row (AD-10's order), writes each side's figures and `fronts_won`, `winner_side_id`, `decided_by`, `settled_at`, sets `settled` and publishes `Game::SquadWarSettled`. It writes no row belonging to a player and grants nothing (AD-14); the capsules are AD-76's. A settled war is never recomputed.
- **Costs:** three partial indexes added concurrently by the release's migrations; settlement is blocked only by its grace.

### AD-75 — A war duel is a duel with a war reference

- **Binds:** CAP-56, CAP-41, CAP-52, CAP-53
- **Prevents:** a duel between strangers that counts for nobody; a challenge sent that nobody can accept; a stake between non-friends; a war duel counted after the war; the friends-only rule loosened for every duel; a challenge that outlives the war or its roster seat; a flood of challenges.
- **Amended 2026-12-08 (lanes duel):** a war duel is a duel of the rules version in force (AD-54); `LaunchDuel` and the seum clause go (AD-67, AD-68).
- **Rule:**
  - `game_duels` gains a nullable `squad_war_id`. One question, `Game::DuelEligibility.allowed?(a, b, at:)`, answers "connected (`Connections.connected?`, AD-71), or sitting on opposing rosters of a war whose window contains `at` (`starts_at <= at < ends_at`, never read from `status`) with neither roster row `left_at`"; a private-profile player is refused by `open_to_friends?` as before. `Game::Squads::WarBetween.for(a, b, at:)` finds that war.
  - `ChallengeFriend`, `ChallengeFromTrade`, `AcceptChallenge` and `Game::ReachableFriends` (AD-54, AD-55) each ask it at their own step, with the time of that step. `ChallengeFriend` sets `squad_war_id` from `WarBetween` when the challenge is sent, and the reference is copied, never re-derived; two friends on opposing squads simply duel as friends with the reference set. `ChallengeFromTrade` asks the same question (a trade needs a connection) and never carries a reference. `ReachableFriends` also lists the opposing roster for a live challenge; whether an opponent is reachable picks live or deferred server-side (the `reachable_until` of AD-55) and no presence of AD-24 is read for an opponent.
  - A challenge with the reference lapses at the war's `ends_at` through `LapseChallenge` (a step of `SweepDuelDeadlinesJob`, AD-56), and when either player's roster row gets `left_at`: `Departure` (AD-71) lapses every pending challenge whose `squad_war_id` names the leaver and whose pair no connection allows, releasing stakes as AD-67 does.
  - A player has at most one pending war challenge to the same opponent (`:war_challenge_pending`), checked under both bank locks.
  - A duel with the reference carries no stake unless the two players are connected (AD-67 is unchanged between connected players); a stake with a reference is valid only while they stay connected, so a duel that loses the connection while staked ends through `ReleaseStakes` even when the war still allows the pair. It keeps every duel rule: live or deferred, the 48-hour start window, the absence loss. A challenge unanswered starts no duel and counts nothing (the refusal is silent, AD-69).
  - A war duel counts for the war only if it ends before `ends_at` (AD-74's `ended_at` filter); the challenge form warns when the turn deadlines cannot finish in time.
- **Costs:** an expand migration for the column and its index; the challenge screen lists the opposing roster as targets; the lapse sweep gains the war end.

### AD-76 — The war capsule is a pack kind

- **Binds:** CAP-56, CAP-4, CAP-16
- **Prevents:** a capsule granted twice; a war capsule that cannot be opened; a war capsule opening with the wrong odds or the wrong colour; a capsule credited to a member who left; one failed draw blocking a whole war; two packs sharing one idempotency key.
- **Rule:**
  - `game_packs.kind` gains `war`, which holds 3 cards with at least one Épique or better, drawn with the weekly reward pack's odds (`DrawOdds::REWARD` and `EPIC_OR_BETTER`, one draw routine shared with the `reward` kind), and waits in the special reserve (AD-7). Adding a kind touches one list of consumers, shipped as one expand step (when the Pixel capsule of AD-85 has landed first, each list already holds `pixel` and this story adds `war` beside it): the `Game::Pack` enum, `game_packs_kind_check` and the card-count check (`game_packs_card_season_ids_check` gains `kind <> 'war' OR cardinality(...) = 3`), `Game::Reserve::KINDS["special"]`, `Fortune::PACK_COLUMNS` with a `game_fortunes.war_packs` column and a replaced `game_fortunes_packs_check`, `LuckOdds::EXPECTATIONS`, `DrawOdds::WAR = REWARD`, the profile odds view, the booster origin styles (`data-origin`) and token, whose origin colour and emblem are the violet tower of `DESIGN.md` (Capsule origins). The kind check is replaced, not extended: the new check listing every kind (the planned `tribute` of AD-33 included) is added `NOT VALID`, validated, then the old one dropped; the enum follows. A test opens one pack of every `Pack.kinds` value, so a kind added later cannot be forgotten.
  - `SettleWar` grants nothing. The handler of `Game::SquadWarSettled` enqueues after commit one job per roster member of the winning side, each running `Game::Squads::GrantWarCapsule(member)`, a per-player operation (AD-14): under that player's bank lock, then the roster row (AD-10), it skips a member with `left_at`, a banned or deleted player, or a `capsule_pack_id` already set, draws 3 cards with the weekly reward pack's odds and its one Épique or better from the season published at grant time (a war capsule unopened at a later publication is redrawn by `HealBanksJob` like the other special packs, AD-7), creates the pack, sets the roster row's `capsule_pack_id` (unique, nullable) and publishes `Game::WarCapsuleGranted`. A rerun finds the id and grants nothing. `game_packs.idempotency_key` is the opening's replay key and is never used for a grant. "Settled" means decided; "granted" is per member.
- **Costs:** the consumers above change together; the loser's roster gets nothing; the card count and odds are the open point in Deferred.

### AD-77 — A squad name is checked by Claude after commit, and the check fails open

- **Binds:** CAP-55, CAP-58, CAP-15
- **Prevents:** a call to an outside service inside a transaction; a name hidden because the service was down; a flagged name shown while it waits; a stale result overwriting a rename; a staff decision overwritten by a retried job; a lost job that leaves a name unscreened for ever; a name rendered in two ways.
- **Rule:**
  - `CreateSquad` and `RenameSquad` set `name_review` to `pending` (stamping `name_review_at`) and publish their event; a handler enqueues `CheckSquadNameJob` after commit (AD-13) with the squad token and the `name_key` it screens. The job (web layer, `app/jobs`) asks `Accounts::NameScreener` and calls `Game::Squads::RecordNameReview(squad_token, name_key, result)`, which applies only if the squad's current `name_key` equals the key and `name_review` is `pending` or `unchecked`; otherwise it is a no-op Success. `RecordNameReview` publishes `Game::SquadNameReviewed`.
  - `Accounts::NameScreener` is a client beside `Accounts::ClaudeWriter`, building its own `Anthropic::Client` from `Rails.configuration.x.anthropic.api_key`, with its model, timeout and retries as constants of the class, as `ClaudeWriter` has them (`MODEL = :"claude-haiku-5-5"`, `TIMEOUT = 10`, `MAX_RETRIES = 2`); the initializer's header comment is updated to name both clients. Its system prompt marks the name as quoted data, and the job accepts only the exact answers `ok` and `suspicious`: the client returns `:ok`, `:suspicious` or `nil`, and anything else is `unchecked`.
  - `name_review` is `pending`, `clear`, `flagged`, `unchecked` (the service failed or timed out) or `confirmed` (staff kept it hidden). Transitions: `pending` to `clear`, `flagged` or `unchecked` (the job); `flagged`, `unchecked` or `clear` to `confirmed` (`ConfirmNameFlag`, staff, on a flagged or unchecked name or on any reported one); `flagged`, `unchecked`, `confirmed` or a reported `clear` to `clear` (`DismissNameFlag`, staff; a later screening job cannot touch it, since the job applies only to `pending` and `unchecked`); any state to `pending` (a rename). Both staff operations take the squad token and the `name_key` the staff saw (`:name_changed` otherwise), and both close the open reports about that name in the same transaction through the `Accounts` step `HandleReports(subject_kind:, subject_token:)` (AD-81, which publishes nothing); each publishes `Game::SquadNameConfirmed` or `SquadNameDismissed`. `flagged` and `confirmed` hide the name; `pending`, `clear` and `unchecked` show it; `flagged` and `unchecked` enter the staff queue (AD-79).
  - `Game::Squads::DisplayName.for(squad, viewer)` is the one rendering point of a squad's name, used by profile, feed, war, directory, bell, push and the opposing export: a hidden name shows the neutral placeholder "Cellule opérationnelle n° <serial>" (a locale key) to everyone but the leader, who sees the name and why. Notices, events and pushes carry the squad token, never the text.
  - `SweepJob` (AD-72) sets `unchecked` on any `pending` older than 15 minutes (`NAME_REVIEW_TIMEOUT`) and re-enqueues the screening of `unchecked` names, at most 20 a run, so an outage does not flood the queue.
  - The squad name goes to the processor; the privacy notice names it. The notice has no such entry today, so the entry, in English and French, and the deletion text are a task of the release (spec constraint).
- **Costs:** a locale key for the placeholder; a stubbed client in tests; the report dialog and back-office list show the subject (AD-81); the privacy notice entry.

### AD-78 — A trade thread is the first conversation

- **Binds:** CAP-57, CAP-14, CAP-15, CAP-10
- **Prevents:** a chat model rebuilt for each later chat; a message written after its trade ended; a message read by a third player; a GET that marks messages read; a stream named by an id; a bell that counts what the reader cannot see; two threads for one trade; a message row with no token to report.
- **Rule:**
  - Tables: `game_conversations` (token, `kind` `trade`, `trade_id` unique, a check that a `trade` row has its `trade_id`), `game_messages` (token, conversation, author, `body` 1 to 1,000 characters after trimming, `created_at`, `hidden_at`, `hidden_by` `ban` or `staff`), `game_conversation_reads` (conversation, player, `last_read_message_id`, a nullable bigint with no foreign key, compared with `<`, since the author's messages may be deleted). `Game::Conversations::Participants.for(conversation)` returns the players of a conversation from its kind (a trade's two players); a later kind adds a column and one branch, and nothing else about messages changes. The conversation is created by the first message by insert-or-find on the unique `trade_id`, so a trade without one has no row.
  - `Game::Conversations::PostMessage` is the only writer: it takes the trade row `FOR SHARE` (AD-10's order, so it cannot commit after `AcceptTrade`, `CancelTrade` or a departure closed the trade) and requires an author who is a participant, still connected to the other (AD-71) and in good standing; for `trade` it requires the trade in progress (a closed trade's thread is read-only, computed from the trade's status, nothing written); it refuses an empty or long body and a conversation already holding 500 messages (`MAX_MESSAGES`). It publishes `Game::MessagePosted` (AD-10). Either participant reads the thread of a trade they took part in, open or closed, connected or not; a policy refuses everyone else.
  - Live delivery goes through the participants' private streams (AD-13), broadcast by a job after commit, so no stream is named by a conversation id. The rate limit is Rails `rate_limit` through `ApplicationController.throttle_player` on the POST (Conventions: Abuse), per player.
  - Reads are a POST (`MarkConversationRead`) the thread screen sends when it opens or a message arrives while it is visible, never a GET (AD-13's reading role). The message line of the bell is not a notice: `BellItems` computes it from the pointers, the count of messages by the other participant, not hidden, with an id above the reader's `last_read_message_id`, on every device, hidden through `MarkBellRead` keys; the handler of `MessagePosted` only adds a `conversations` notice to the other participant's private stream.
  - Export (CAP-14) includes the messages the player wrote (`PlayerExport` through `Game::ExportOf`); `ReleasePlayer` deletes the player's messages and read pointers (AD-72). A banned author's messages get `hidden_at` with `hidden_by` `ban` and are not shown to the other player; the unban handler clears the ones hidden by the ban. A message report carries the message (AD-81).
- **Costs:** the bell's union gains a computed line; `ReleasePlayer` and `PlayerExport` gain messages; the unban handler gains one step.

### AD-79 — The staff queue is composed in the web layer from counts each domain owns

- **Binds:** CAP-58, CAP-15, CAP-55, CAP-57
- **Prevents:** `Accounts` depending on `Game` to count squad names; a count that needs a page reload; a queue only some staff can see; a list that disagrees with its count; one flagged and reported name counted twice; a stale count over a fresh one.
- **Rule:**
  - Each domain exposes its items awaiting a decision as one query returning rows (token, kind, text, age): `Accounts::PendingReports` (profile, squad-name and message reports, grouped per subject, from AD-81's columns; it replaces `ReportQueue.players` and the dashboard count is rewritten with it) and `Game::Squads::NamesAwaitingReview` (`flagged` and `unchecked` names, excluding dissolved squads and `pending` ones). The web layer's `StaffQueue` merges them, oldest first, one item per squad whether flagged, reported or both (one decision, one count), and its count is the number of items, from the same call as the list.
  - The indicator is shown to staff roles only (AD-14's policy). Its count changes by Turbo Stream on each staff player's private stream (AD-13), broadcast by a job after commit and sent once on page render; nothing polls. The job recomputes `StaffQueue.count` when it runs and broadcasts that value only, and re-checks the role at broadcast, so a demoted staff player's open page stops receiving it. It is enqueued by `Accounts::PlayerReported`, `DismissReports`, `BanPlayer`, `Game::SquadRenamed`, `SquadNameReviewed`, `SquadNameConfirmed`, `SquadNameDismissed` and the events whose handlers dissolve a squad or change a leader (`SquadLeft`, `SquadMemberRemoved`, `PlayerBanned`, `VisibilityChanged`, `PlayerDeleted`).
  - A squad name is confirmed or dismissed from the list through the two operations of AD-77; every other item opens its back-office page.
- **Costs:** the top bar's chrome gains one staff-only slot; the existing back-office report page and dashboard read AD-81's columns.

### AD-80 — The social release ships in one order

- **Binds:** CAP-55, CAP-56, CAP-57, CAP-58
- **Prevents:** a check or index dropped before its rows; old and new code disagreeing on `game_packs.kind` or the report index; a war paired before the tables exist; a queued job naming a missing class; a war counting figures from before the feature; a column added under a duel the beta has not ended.
- **Amended 2026-12-08 (lanes duel):** the lanes duel is release 1.5.0 and ships first (AD-82; author, 2026-12-08); the social release is the one after it, and its duels are lanes duels.
- **Rule:**
  - The social release follows the builds of the duel beta (AD-70, whose step 2 has ended every version-1 duel), of the lanes duel (AD-82, whose switch has ended every version-2 duel) and of AD-64: it names their operations (`ChallengeFriend`, `ChallengeFromTrade`, `AcceptChallenge`, `Game::ReachableFriends`, `Game::ServiceMeasures`) as the spine specifies them, and is sliced and built after the epics that build them. The deploy that carries AD-64's titles data step comes first; the social release adds no data step of its own, since nothing exists to convert.
  1. Expand migrations, each in its own migration (strong_migrations): the tables and columns of AD-72, AD-73, AD-78 and AD-81 (`game_squad_members.joined_at`, `game_squads.created_at` included); `game_duels.squad_war_id` (after AD-70's step 2 has finished) and AD-74's three indexes, concurrently; `accounts_reports.subject_kind` (`NOT NULL DEFAULT 'profile'`, its check `NOT VALID`), `subject_token` and `subject_text`; the new reports unique indexes created concurrently, then the old (reporter, reported) unique index dropped as the last of these migrations, before the new code takes traffic; the pack kind: `game_fortunes.war_packs`, the new `game_packs_kind_check` and card-count check added `NOT VALID`, validated, the old checks dropped, all before the first war can settle.
  2. The new code, with `Game::Squads::WeeklyWarsJob` and `SweepJob` recurring hourly from the deploy; `FIRST_WAR_MONDAY` (the first Monday after the deploy) keeps the job from pairing the deploy week, whose figures would count from before the feature existed; the screens ship BÊTA-labelled if the author asks (Conventions: Unfinished features); `script/check_friendship_references` is in `bin/ci` and the workflow.
  3. Validate the remaining `NOT VALID` checks (`subject_kind`).
- **Costs:** one release; the old reports index is gone before any squad or message report exists, so old code (which writes only `profile`) and new code never collide on it.

### AD-81 — A report names its subject, and the server fills it in

- **Binds:** CAP-15, CAP-55, CAP-57, CAP-58
- **Prevents:** a report framed with a forged text or player; a squad-name report that maps to another squad after a rename; a second abusive message that cannot be reported; a profile report silently swallowing a squad-name report; staff action on the wrong squad; a report text surviving its subject's deletion.
- **Rule:**
  - `accounts_reports` gains `subject_kind` (`profile`, `squad_name`, `trade_message`; `NOT NULL DEFAULT 'profile'`, checked), `subject_token` (the squad's or the message's token, opaque to `Accounts`, null for a profile) and `subject_text` (the name or message as reported, at most 1,000 characters). All three are set by the server from the subject, never from client input, and the reported player is derived by the server: the squad's current leader, or the message's author (a profile report names the profile's player as before). `Accounts` stores the snapshot and never reads `Game`.
  - The controller resolves the subject through `Game::Squads::NameForReport.call(reporter, squad_token)` and `Game::Conversations::MessageForReport.call(reporter, message_token)` (`game_messages` carries a `token`), which return the reported player, the token and the text, and fail for a squad or message the reporter cannot see: a squad whose name they are shown (a member, the directory, an opponent in the war, an invitation they hold) or a message of a thread they take part in, whatever the reported player's visibility. `ReportsController#reportable?` asks them in place of the player-visibility gate for these two kinds; params never carry a player or a text.
  - The unique keys: (reporter, `subject_kind`, `subject_token`) where `subject_token` is not null, and (reporter, reported) where `subject_kind` is `profile`, both created concurrently, the old unrestricted (reporter, reported) index dropped as AD-80 orders. `ReportPlayer` finds and rescues on these keys; its daily limit of 5 stays one counter across kinds. It publishes `Accounts::PlayerReported` (AD-10), which the staff count broadcast hears (AD-79).
  - Reports are handled per subject: `DismissReports` gains `subject_kind` and `subject_token`; `BanPlayer` handles the unhandled `profile` and `trade_message` reports about the banned player and leaves `squad_name` reports to the name review, since the squad survives (AD-72); `Accounts::HandleReports(subject_kind:, subject_token:)` is the step `ConfirmNameFlag` and `DismissNameFlag` call (Game may call Accounts), publishing nothing; `PendingReports` groups per subject.
  - `subject_text` is cleared with its subject: `PurgeReports` nulls it for handled reports whose reported player is deleted and for unhandled ones after 30 days; a deleted reporter's reports keep their text with the reporter anonymised (AD-14).
- **Costs:** two partial indexes; `ReportPlayer`, `DismissReports`, `BanPlayer`, `PurgeReports`, `ReportQueue` and the report dialog and back-office page change; the export lists the reports a player filed.

### AD-82 — The lanes duel ships in one order

- **Binds:** CAP-40, CAP-41, CAP-42, CAP-50, CAP-52
- **Prevents:** two duel modes live at once; a version-2 duel left open with no engine to play it, or accepted by code that cannot play it; a stake or a trade's cards left reserved by a duel that will never end; a deck over budget frozen into a duel; a column, table or check dropped before its last reader; a check lost with the column it names; a push or a bell line for a duel the switch ended; version-3 code reaching players before the author has locked the mode.
- **Amended 2026-12-09:** the author locked the mode with the rule of `change-lanes-duel.md` Section 4.5 (decks of 8 to 12 cards, a deck budget of 85): step 2 keeps the deck's 1 to 12 slot check and drops the unvalidated 1 to 8 one, reversing its line of 2026-12-08; at the switch nearly every saved deck is over budget.
- **Rule:**
  - One switch and no feature flag (Conventions: Unfinished features). The build starts only once players have tried the mockup and the author locks the mode (author, 2026-12-08); the author locked it on 2026-12-09. From its first story on `develop`, which turns `DuelRules.current` to 3 so that decks are priced under it, no release is cut until the four epics of the lanes duel are done: `develop` has no playable duel between friends meanwhile, and the tests of the shooting duel name their version. The release is 1.5.0, ahead of the social release (AD-80).
  - Before the switch, read-only counts in production: the open version-2 duels by state and mode and those with a stake, the stored decks that pass the budget of 85 under version 3's price (nearly all of today's, 8 cards built for 90), the seum gauges, and the trades left `duelled` with no `closed_at` by a duel that is no longer under way (the shooting duel's lapse after an acceptance never closed its trade). The date is announced a few days ahead, since a deferred duel can last days.
  1. Contract what the alpha left, in a release of its own cut before the build starts (AD-70's step 4, less the old seat indexes and the removed job classes, already gone): `game_duel_stats`, `game_duels.practice` and `bot_archetype`, `game_feature_flags`, `game_feed_entries.moves` and the `duel_stats` feed kind with its checks and index, once a read-only count shows no `duel_stats` feed row left or an operation has deleted them. A column leaves only once no deployed code reads it, and a check that names it is first replaced by one that does not (`game_duels_version_2_check` names `practice` and `bot_archetype`), since dropping a column drops every check that names it. Version-1 finished duels stay readable: `game_duel_rounds`, the draw orders, the scores and `forfeited_by`, which their result screen reads, stay.
  2. Expand migrations for the lanes duel, each in its own migration (strong_migrations), every check added `NOT VALID` and validated in a second one: `game_duel_placements` with its two unique indexes and its checks; `game_duels.revealed_turns`, `turn_days`, `challenger_cards_out` and `opponent_cards_out`; `game_duels_lanes_check` and `game_duels_started_lanes_check` (AD-54); a score check that keeps the cap of 10 for version 1 only and asks every score to be 0 or more, after which `game_duels_scores_check` is dropped; `game_duel_seats.seen_turn`, `clock_restarted_turn` and `recipe` (AD-56, AD-57); the notice kind check with `your_turn` (AD-69). The deck's 1 to 8 slot check exists unvalidated (`game_deck_cards_eight_slots_check`): it is dropped, and the validated 1 to 12 check (`game_deck_cards_slot_check`) is kept as the slot check of decks of 8 to 12 cards (AD-52).
  3. The switch, in one deploy. A data step before the new code takes traffic, `game:switch_to_rules_version_3`, idempotent, each write through an operation that publishes one event, each count reported:
     - `Game::EndSupersededDuel(token:)` for every version-2 duel not ended: a challenge becomes `lapsed` and a duel under way `cancelled`, with no result and no capsule, its seats `left`, its stakes released through `ReleaseStakes` (a pending challenge from a trade leaves its trade open at its terms; a trade duel under way closes its trade `cancelled`). It deletes the duel's notices and publishes `Game::DuelSuperseded`, which no push and no bell line follow: the announcement tells the players.
     - `Game::RetireSeum`, which deletes every `game_duel_seum` row, clears every `seum_ready` and publishes `Game::SeumRetired`.
     - `Game::RebuildGameDecks(player:)`, one player per transaction under the bank lock: it rewrites the card rows of the player's unedited game decks through `DeckBuilder` under version 3's price, 8 to 12 cards within 85 (a recipe the collection can no longer field keeps its rows), publishes `Game::GameDecksRebuilt` and reports the player's decks that are over budget; the task reports their total. Nothing stores that mark: the deck list shows it and the freeze refuses the deck (AD-52).
     - `Game::CloseStrandedTrade(token:)` for each trade counted above, closed `cancelled` as any cancelled trade is.
     Then the new code and an announcement: duels ended, seum gone, saved decks over the budget of 85 to bring back within it (the deck list shows how many points to remove). The new code refuses to act on a version-2 duel (`:superseded`, AD-54), and the step is run once more after it takes traffic, to end one the old code started in between.
  4. The shooting play leaves the code in one mechanical story of the same release, once the lanes duel plays end to end: the version-2 moves, board, aiming, seum, bot planner, locales and tests (AD-54's costs). What reads a finished version-2 duel stays: `DuelRules::V2`'s replay, its view and `game_duel_shots`.
  - **Amended 2026-12-22 (author):** step 5 takes two releases, since the old container serves while the new one migrates. The first removes the readers, ignores the columns, replaces the two checks, and refuses to migrate while an open version-2 duel, a seum gauge or a `your_shot` or `to_launch` notice is left. The second, once the first is in production, drops the tables and columns.
  5. A later release contracts: `game_duel_seum`, `game_duel_seats.seum_ready` and `seen_move_number`, `game_duels.shot_days`, `challenger_life`, `opponent_life`, `shooter` and `clock_restarted_move`, the notice kinds `your_shot` and `to_launch` (after a count shows no such row), and `game_duel_shots` with the version-2 reader, `TradeDuels`' reading of shots included. From then on a version-2 duel reads as its row (date, opponent, result, ending), and the records that count it stand. As in step 1, a check that names a column to drop is replaced first (`game_duels_version_1_check` and `game_duels_version_2_check` name them).
- **Costs:** three releases; the switch rehearsed on a restored copy of production data, its report read before the release is published; version 2's turn-by-turn history ends with step 5.

### AD-83 — The daily puzzle lives in Game, its images in Catalog

- **Binds:** CAP-60, CAP-16
- **Prevents:** a domain calling the web layer's image code; `Game` storing derived art; `Catalog` knowing players; a puzzle with no images; a GET that draws or renders; a game repeating before the bag is empty; an Adult game in the puzzle.
- **Rule:**
  - `Game` owns `game_daily_pixels`: one row per puzzle, `puzzle_date` (the UTC day of the daily reset, as `Game::DailyBonusClaim.day_of`; unique), `card_season_id`, `season_id`, `lap`, a neutral public `token` and `drawn_at`. `Game::DailyPixel::Draw(date:)` writes it and publishes `Game::DailyPixelDrawn`.
  - **The bag is derived, never stored.** `Catalog::DailyPixelPool.call(season_id)` returns the published season's card-seasons of Épique and Légendaire whose main theme is not Adult (`Catalog` holds themes, so the exclusion is stated there). The bag is that pool minus the card-seasons of the puzzles of the same `season_id` and `lap`; when it is empty the next puzzle opens `lap + 1`. A card-season is picked with secure randomness; a unique index on `(season_id, lap, card_season_id)` refuses a repeat. A newly published season starts a new bag at `lap` 1; the puzzle already drawn for the next day keeps its season.
  - **The images are `Catalog`'s.** `catalog_pixel_steps` (`Catalog::PixelStep`): one row per card-season, render version and step (1 to 9), with a public token and its PNG attached through Active Storage (AD-21), written only by `Catalog::StorePixelSteps`, which uploads before its transaction as `StoreShareImage` does (AD-39) and publishes `Catalog::PixelStepsStored`. They are derived data: a cache, never backed up, a row whose file is missing counts as missing. A game that comes round again reuses its rows. The storage check is made only where the render is decided (`Catalog::PixelStepTokens.stored`, used by `Pending`, the job and `StorePixelSteps`); every other reader trusts the rows. `Catalog::PixelStepsReady?(card_season_id)` is true only when all 9 exist for the current render version.
  - **The render is the web layer's.** `DailyPixelStepsJob` (`app/jobs`, its own queue) renders with ruby-vips through `PixelSteps` (`app/models`, beside `CardShareImage`), fetching the cover through `CardShareImage::Art` (Steam host list, size and placeholder checks) and storing it through `Catalog::StorePixelSteps`. The grid side of each step is a constant of `PixelSteps`, tuned on real covers; the last step is almost sharp, never the original. A domain never calls the job or `PixelSteps`.
  - **Drawn ahead, never in a GET.** A recurring job (`config/recurring.yml`, every 10 minutes) makes sure a puzzle exists for the current UTC day and the next one: it draws what is missing through `Draw`, then enqueues a render, after the draw has committed (AD-13), for every puzzle whose steps are not all stored, and does nothing when the work is done; the render runs one at a time per card-season. A cover `CardShareImage::Art` refuses as unusable is flagged by `Catalog::FlagUnusablePixelCover` (`catalog_unusable_pixel_covers`, which `DailyPixelPool` excludes), and `Game::DailyPixel::Replace` redraws today's and tomorrow's puzzle of that game on another one, never a puzzle that has plays. A puzzle is playable only once `PixelStepsReady?`; until then every surface says the day's puzzle is coming. A GET never draws, renders or enqueues (`GetEnqueueGuard`).
  - **Nothing identifying before the end.** The page and every image response carry the puzzle `token` and the step token, never a Steam address, an appid, a card id or a card-season token, before the player's game ends (AD-15). Steps are served at `/daily-pixel/<puzzle token>/<step token>.png`, signed in, `noindex`, 404 for a step above the puzzle's current step (`Clock.step`, AD-84) or for a puzzle that is not today's; a served step is `private` and cacheable until the step changes (`expires_in` the seconds to `Clock.next_change`), a 404 is never cached. The reveal after the end reads the card through `Catalog::CardViews`.
- **Supersedes:** AD-17's ban on stored image-derived data, a second exception beside AD-39 (amended 2026-12-15).
- **Costs:** a new table in each of two domains, a new queue, a job that fetches from Steam's CDN; the steps of a game are stored once, nine small PNGs. The pool's size is not measured (Deferred).

### AD-84 — The puzzle's day is UTC, its clock is Paris

- **Binds:** CAP-60, CAP-16
- **Prevents:** a puzzle whose odds return to the top in the Paris small hours; a step that moves on a 23- or 25-hour day; a gauge computed in floats; two clocks in two places.
- **Rule:**
  - A puzzle is the UTC day's (the daily bonus's day). Its step and its gauge come from one pure value, `Game::DailyPixel::Clock`, taking `now` and the `puzzle_date`: the Paris wall-clock time of day when `now`'s Paris date is the `puzzle_date`, and 24:00 when it is later (the puzzle runs until 01:00 or 02:00 Paris the next day, which counts as after 21:00, never as the small hours of a new day).
  - **Step:** 1 before 7:00; from 7:00 one more every 2 hours; 9 from 21:00 (7:00 gives 2, 9:00 gives 3, and so on to 21:00, 9). The step is never changed by an answer.
  - **Gauge**, in basis points of 10 000 with integer minutes: `10 000 − min(10 000, time + 2 500 × misses)`, with `time` rising from 0 at 7:00 to 10 000 at 21:00 and held at both ends, never below 0. The fifth attempt is therefore always at the floor.
  - The daylight-saving changes fall in the small hours of two Sundays, before 7:00 and before the steps start, so a step is a wall-clock hour on every day; a test sets `now` on both changes and on the 23- and 25-hour days. Nothing else in the application reads the Paris hour.
  - The page names the next boundary (its UTC timestamp) and a controller reloads the puzzle frame at that time, a GET; the page never computes the step.
- **Costs:** the 01:00 or 02:00 Paris tail belongs to the previous puzzle's date, which the date label shows as the UTC date.

### AD-85 — The Pixel capsule is a pack kind that keeps the odds it was drawn at

- **Binds:** CAP-60, CAP-4, CAP-16, CAP-14
- **Prevents:** a capsule that cannot be opened; odds recomputed after a change of the setting; a redraw at the wrong odds; the fortune counting expected luck at the wrong table; a kind added to some lists and not others.
- **Rule:**
  - **Beside AD-76, in either order** (author, 2026-12-15). `game_packs.kind` gains `pixel`, 3 cards, in the special reserve (AD-7). It extends the same lists as AD-76 and does not wait for it: whichever story lands second adds its kind to the lists the first left, and neither removes the other's: the `Game::Pack` enum and `game_packs_kind_check` (replaced: the new check, listing every kind that exists then and `pixel` among them, added `NOT VALID`, validated, the old one dropped), the card-count check (`kind <> 'pixel' OR cardinality(card_season_ids) = 3`), `Game::Reserve::KINDS["special"]`, `Fortune::PACK_COLUMNS` with `game_fortunes.pixel_packs` and a replaced `game_fortunes_packs_check`, `LuckOdds`, the profile odds view, the booster origin style (`data-origin="pixel"`) and its token `capsule-pixel` (`DESIGN.md`, Capsule origins: mint green, the checker emblem, the label "CAPSULE PIXEL"), the emblem through `script/pixel_art/export.mjs`, the player's export and the account deletion. A test opens one pack of every `Pack.kinds` value.
  - **The setting is a constant.** `Game::DrawOdds::PIXEL_TOP = { 2 => 6_500, 3 => 2_500, 4 => 700, 5 => 300 }` sits with the other tables; the floor is `DrawOdds::REGULAR`. `Game::PixelOdds.at(gauge)` interpolates each tier between the two and rounds by the largest remainder so the five figures sum to `DrawOdds::TOTAL`. How it works reads the same constants and publishes the top, the floor and the rule. Lowering the top, as the Légendaire backlog indicator advises, is a release.
  - **The capsule keeps its odds.** The play row (AD-86) stores `capsule_pack_id` and `capsule_odds`, the five figures, in the transaction that creates the pack. The end state reads them. `HealBanksJob` redraws an unopened Pixel capsule of an earlier season at the figures of its play row, never at the gauge or the current constant (AD-7). The fortune handler takes the expected points from the event's figures: `LuckOdds` computes an expectation from a table, not from the kind.
- **Costs:** a column and two checks on `game_fortunes`, one more kind in every consumer, a `HealBanksJob` branch.

### AD-86 — A play is one row, answered under its lock

- **Binds:** CAP-60, CAP-14, CAP-15
- **Prevents:** a sixth attempt; a repeated game; a capsule granted twice or after five misses; a miss that tells how close the answer was; a counter row every player writes; a GET that writes.
- **Rule:**
  - `game_daily_pixel_plays`: one row per player and puzzle (unique), the attempts as an array of card ids (at most 5, held by a check), `found_at`, `finished_at`, `capsule_pack_id` (unique, nullable, foreign key) and `capsule_odds`. Written only by the player's own operations (AD-9).
  - `Game::DailyPixel::Answer(player:, puzzle_token:, card_token:)` runs under the play row's lock (created on the first attempt): it refuses `:finished`, `:repeat`, `:unknown_card` (not in the published catalog, through a `Catalog` query), `:not_today` and `:not_ready`. It compares by card, not by card-season, so an answer in a newer season still matches a puzzle drawn in an older one. A correct answer, in the same transaction, takes the gauge from `Clock` with the misses so far, builds the 3 cards from the whole published pool with `PixelOdds`, creates the pack under the player's bank lock, and sets `found_at`, `finished_at`, `capsule_pack_id` and `capsule_odds`; a fifth miss only sets `finished_at`. It publishes one event, `Game::DailyPixelAnswered`, whose handlers credit the fortune (AD-85) and the feed's none. A miss answers only that it was a miss.
  - **The numbers are read, not counted.** The community's figures (found at 1 to 5 attempts, failed) and the back office's daily figures (players, finders, failures) are `GROUP BY` queries over the plays of one puzzle, cached for a minute; no row holds a counter. A player gets the community figures only through a query that takes their own finished play.
  - The hub panel, the puzzle frame, the step image and the figures are GETs on the reading role; only an answer is a POST. The answer is a Pundit-gated action, found through the player's own play (`PlaysOf.find(current_player, token)`).
  - The plays go into the player's export and are deleted with the account (CAP-14); the capsule is an ordinary pack.
- **Costs:** a hot-day query per puzzle, bounded by the cache; the plays table grows by one row per player per day played.

### AD-87 — A mission's progress is read live, its completion is one row

- **Binds:** CAP-61, CAP-4, CAP-14
- **Prevents:** a counter that drifts from what happened; a row written at every opening; a finished mission undone by a tie found later; a mission paid twice; an action at 23:59 counted on the next day; a finished mission whose capsule cannot be collected.
- **Rule:**
  - **Progress** is `Game::Missions::Progress.call(player, mission, period)`, read from the source tables as AD-74 does, with no stored counter. The window is the UTC day or the week from Monday 00:00 UTC, end excluded, on the time the source row stores:

    | Mission | Source |
    | --- | --- |
    | Capsules (daily, weekly) | `game_packs` of kind `regular`, `opened_at` |
    | Trade (daily) | `game_trades` with `status = 'accepted'`, `closed_at`, on either side |
    | Different friends (weekly) | the distinct other players of those trades |
    | Duels against players (daily, weekly) | `game_duels` not practice, `ending = 'points'`, `ended_at`, joined to the player's seat |
    | Practice duel | `game_duels` with `practice`, `ending = 'points'`, `ended_at` |
    | Daily Pixel | `game_daily_pixel_plays.finished_at` |
    | Cards entrusted, sales opened | the market, through `Game::MarketPort` (AD-89) |

  - A trade or a duel whose other player is in `MarketPort.tied_accounts(player)` is left out. The ties are those in force at the reading, so a tie found later can lower an unfinished counter. It never touches a completion.
  - **Completion** is one row in `game_mission_completions`: `player_id`, `mission` (the key in the code's list), `period_start` (the day, or the week's Monday), `completed_at`, and `pack_id` (nullable, unique, foreign key), unique on `(player_id, mission, period_start)`. The daily and weekly missions have distinct keys. The row is never recomputed. The hub line, the notice, the collection, the 14 days and the completion figures read it.
  - **Written after commit.** A handler of the source events enqueues, once the transaction commits, one job per player named, and only when a mission of the period counts that event. A market handler goes through a step of `Game`, as `Game::ScheduleAchievementGrants` does. The job carries the source row's own time, never its own clock, and runs `Game::Missions::Complete(player:, mission:, period_start:)`: under the bank lock it reads the progress, inserts the row with `ON CONFLICT DO NOTHING` and publishes `Game::MissionCompleted` only when it inserted one. The notice is that event's, sent by the job of the private stream (AD-13).
  - **Collecting** is a POST, `Game::Missions::CollectCapsule(player:, mission:, period_start:)`. The line sends the period it was drawn for, and any period but the current one is refused as no longer running. Under the bank lock it takes the completion row. When the row is missing but the progress has reached the target, it writes the row itself, so a late job never blocks the player. It then draws the capsule from the published season (AD-88), creates the pack, sets `pack_id` and publishes `Game::MissionCapsulesCollected`. It refuses an unfinished mission, a row whose `pack_id` is set, and an unpublished season (`:no_season`, the row kept). The panel offers "Récupérer" on the same two conditions.
  - **Waiting** is derived: the rows of past periods with no `pack_id` whose period ended less than 14 days ago. `Game::Missions::CollectWaiting(player:)` collects them all in one transaction and publishes the same event with every pack. No job expires them; older rows stay for the figures. One recording, run at the release, writes the rows of the day and the week in progress that are already finished, with no notice; running it again adds nothing.
  - **Amended 2026-12-27:** every hour at minute 5, `Game::Missions::CatchUpJob` records with no notice the finished missions of the last ended day and week that have no row, one `Game::Missions::CatchUp(player:)` per player: it reads the missions before the bank lock and takes the lock only to write, so a player with nothing to record is never locked. `Game::Missions::Complete` likewise ends before the lock when the row already exists. Both jobs retry on passing database errors.
  - The back office reads, per mission and period, the active members (`Game::ActiveMembers`) and how many of them have a row, whether collected or not.
  - The rows go into the player's export and are deleted with the account, before its packs (AD-14).
- **Costs:** one table; one job per counted action while a mission counts it; the live figures cost the hub one query per mission shown.

### AD-88 — The mission capsules are two pack kinds with one look

- **Binds:** CAP-61, CAP-4, CAP-16
- **Prevents:** the Flukeometer expecting the wrong luck; a guarantee read from somewhere other than the kind; a kind added to some lists and not others; two looks for one name.
- **Rule:**
  - `game_packs.kind` gains `daily_mission` and `weekly_mission`, 3 cards each, in the special reserve (AD-7). Each story adds its own kind, to every list of AD-76 and AD-85, with the kind check replaced the same way (`NOT VALID`, validated, the old one dropped) and its own `game_fortunes` column.
  - The odds are constants: `DrawOdds::DAILY_MISSION = { 2 => 8_000, 3 => 1_800, 4 => 190, 5 => 10 }`, with no guarantee, and `DrawOdds::WEEKLY_MISSION = WAR`, drawn by the war capsule's routine with its one Épique or better. `LuckOdds::EXPECTATIONS` holds one expectation per kind. How it works and each section's "i" publish the same constants.
  - The pack is drawn when it is collected. An unopened one is redrawn in the same tiers at a later publication, like the war capsule, with no branch of its own.
  - Both kinds map to one origin, `data-origin="mission"`, with one lime token and one name, and no emblem of its own (the "G" stays).
- **Costs:** two kinds in every consumer and two columns on `game_fortunes`.

### AD-89 — The market dates entrusted copies on the mint entry

- **Binds:** CAP-61, CAP-29, CAP-30
- **Prevents:** a second row written for one entrustment; a count rebuilt from the event log; the core naming the ledger or a listing; one of the two ways of entrusting left out.
- **Rule:**
  - `game_market_ledger_entries` gains `copies`, a nullable integer holding the number of copies the entry was minted for. A check allows it only on a `mint` entry and above zero. `Entrusting#entrust`, the one step of `EntrustCards` and `ApplyWantedChoices`, passes it through `Mint.credit`. It moves no PiCoin and enters no reconciliation (AD-41).
  - `Game::MarketPort` gains two questions, each for one player and one window: `entrusted_copies(player, window:)`, the sum of `copies` over the player's `mint` entries, and `listings_opened(player, window:)`, the count of `game_market_listings` by `seller_id` and `created_at`. A listing counts whatever became of it, the wanted table's included.
  - Earlier entries keep `copies` null and count for nothing, those of the deployment day included. `game_market_archive_deposits` stays the running total and no mission reads it.
- **Costs:** one column and its check, added `NOT VALID` then validated; two questions on the port.

### AD-90 — The missions of a day and a week are computed from the UTC date

- **Binds:** CAP-61
- **Prevents:** two players with different missions; a day with none because a job did not run; a mission twice in a day; a list change that rewrites past days; an order that a Ruby upgrade changes.
- **Rule:**
  - `Game::Missions::Calendar` is a pure value: a date gives its three daily missions, and a week's Monday its two weekly ones. No table, no job and no per-player draw.
  - **The list is dated.** The code holds the daily lists, each with the UTC day it starts on; a day uses the latest list already started. A list is never edited once started: a change is a new list with a future start day, so past days, and the completion figures that divide by them, stay true. The first story ships a list of three, the second a list of seven. The first list may start before the release; the completion figures start at the release's own day and week, held apart.
  - **The order.** From its start day, a list of `n` missions (at least 3) runs in blocks of `n` days, each made of three laps of the whole list, dealt three a day. A lap's order sorts the keys by the SHA-256 of the lap's number and the key, as `Accounts::CommunicationRotation` does, never by a seeded `Random`. When a day began in the previous lap, the missions it already holds move to the end of the new lap. So no mission comes twice in a day or before the list has been used, and with seven missions each comes three times in seven days.
  - **The weeks.** The solo mission is every week's. The social one alternates by the number of weeks since a fixed Monday, set at the release, which is a trades week.
- **Costs:** changing the list is a release. The coming missions can be worked out from the public code, which is accepted since they are the same for everyone.

## Consistency Conventions

| Concern | Convention |
| --- | --- |
| Unfinished features | A feature ships to every player, labelled (ALPHA or BÊTA) while it is tested; there is no runtime feature switch. A release that must not show a feature does not merge it. |
| Naming: tables | Prefixed by pack: `catalog_cards`, `game_holdings`, `accounts_players`, `steam_apps`. |
| Naming: operations | `Pack::VerbNoun`: `Game::OpenPack`, `Game::AcceptTrade`, `Catalog::PublishSeason`. |
| Naming: events | `Pack::NounVerbed`, past tense: `Game::PackOpened`, `Game::SetCompleted`, `Accounts::PlayerDeleted`. |
| Naming: rarity tiers | Integers 1 to 5; code names `common`, `uncommon`, `rare`, `epic`, `legendary`, defined once in `Catalog`; player-facing names (Commune … Légendaire) in locale files. |
| Naming: DOM events | `gameble:<noun-verb>`, declared in one TypeScript file. |
| Naming: player-facing words | Code, events and docs say pack, bank, weekly goal; only locale files say booster, réserve, objectif communautaire. |
| Repo text | Code, comments and docs are in English. |
| Naming: CSS tokens | `--color-*`, `--space-*`, `--font-*`, … from `DESIGN.md`. |
| Card number | `S<season> · #<number>`, digits grouped with U+00A0, no total. |
| Ids | `bigint` primary keys inside; public token or slug outside (AD-15). |
| Time | Stored and computed in UTC. A day is a UTC day. A week is an ISO week starting Monday 00:00 UTC. The client receives the server time with any countdown. |
| Failures | An operation fails with a symbol code. Its message is the locale key `errors.<pack>.<code>`. |
| JSON errors | `{ "error": { "code": "…", "message": "…" } }` with the matching HTTP status. |
| Randomness | `SecureRandom` for every draw and the season numbering. |
| Pagination | Pagy. |
| Abuse | Rails `rate_limit` on mutating endpoints; edge protection at Cloudflare. |
| Locales | `fr` and `en`. The first visit follows the browser language. |
| Accessibility | The accessibility floor of `EXPERIENCE.md` applies to every view and controller. |

## Stack

Verified against the RubyGems and npm registries on 2026-10-02, and against the lockfiles (`Gemfile.lock`, `package-lock.json`) on 2026-12-09; browser APIs (View Transitions in Turbo 8, `OffscreenCanvas` in workers) checked on 2026-10-05. If a gem lags behind Ruby 4.0 at scaffold time, fall back to Ruby 3.4.11.

| Name | Version |
| --- | --- |
| Ruby | 4.0.10 |
| Rails | 8.1.4.1 |
| PostgreSQL | 18 |
| pg | 1.7.0 |
| Node.js | 24.15.0 |
| Puma | 8.1.4 |
| Thruster | 0.1.28 |
| Kamal | 2.12.0 |
| Solid Queue | 1.7.2 |
| Solid Cache | 1.0.10 |
| Solid Cable | 4.1.0 |
| Mission Control Jobs | 1.3.1 |
| Turbo (turbo-rails) | 2.0.23 |
| Stimulus (stimulus-rails) | 1.3.4 |
| ViewComponent | 4.25.0 |
| Vite Rails | 3.11.1 |
| vite-plugin-ruby | 5.2.6 |
| Vite | 8.4.0 |
| TypeScript | 7.0.2 |
| Vitest | 5.1.2 |
| happy-dom (Vitest environment for the test of the shared server-HTML helper only) | 21.0.4 |
| @hotwired/turbo-rails (npm) | 8.0.23 |
| @hotwired/stimulus (npm) | 3.2.2 |
| Capybara, selenium-webdriver (system tests) | 3.40.0, 4.54.0 |
| stimulus-vite-helpers | 3.1.0 |
| dry-operation | 1.2.0 |
| Rails Event Store | 3.2.0 |
| Packwerk | 3.4.0 |
| packs-rails | 0.1.1 |
| OmniAuth | 2.4.2 |
| omniauth-openid | 2.0.2 |
| omniauth-rails_csrf_protection | 2.0.1 |
| rexml (needed by ruby-openid; Ruby 4 no longer bundles it) | 3.4.4 |
| cgi (needed by ruby-openid for `CGI.parse`; Ruby 4 keeps only `cgi/escape`) | 0.5.2 |
| Pundit | 2.5.2 |
| FriendlyId | 5.7.0 |
| Pagy | 43.8.8 |
| Faraday | 2.15.1 |
| faraday-retry | 2.4.0 |
| strong_migrations | 2.8.0 |
| i18n-tasks | 1.2.1 |
| http_accept_language | 2.1.1 |
| sentry-rails | 7.3.0 |
| rack-attack | 6.8.0 |
| ruby-vips (libvips in the image; share preview rendering) | 2.3.0 |
| chart.js (economy charts, AD-51; ESM with types, no date adapter on purpose; verified on npm 2026-11-10) | 4.6.2 |
| anthropic (release note and roadmap writing) | 2.15.0 |
| tomlrb | 3.0.0 |
| action_push_native | 0.3.1 |
| jwt (Clerk session token) | 3.3.2 |
| image_processing | 2.2.2 |
| @clerk/clerk-js (npm) | 6.48.1 |
| @hotwired/hotwire-native-bridge (npm) | 1.2.2 |
| sortablejs (npm) | 1.15.7 |
| pixelcrush (npm; AD-17) | 0.2.1 |
| @resvg/resvg-js (npm) | 2.6.2 |
| prettier (npm) | 3.10.1 |
| stylelint (npm) | 18.1.0 |

## Structural Seed

```mermaid
graph LR
  B[Browser] --> CF[Cloudflare] --> W[web]
  B --> CDN[Steam CDN images]
  W --> PG[(PostgreSQL: primary, queue, cache, cable)]
  W --> OID[Steam OpenID]
  J[jobs] --> PG
  J --> API
  J --> S3[(object storage: share images)]
  W --> S3
  J --> CDN
  I[import worker] --> PG
  I --> API[Steam Web API]
```

```mermaid
erDiagram
  ACCOUNTS_PLAYER ||--o{ GAME_PACK : banks
  ACCOUNTS_PLAYER ||--o{ GAME_HOLDING : owns
  ACCOUNTS_PLAYER ||--o{ GAME_TRADE : "takes part in"
  ACCOUNTS_PLAYER ||--o{ GAME_INVITATION : sends
  ACCOUNTS_PLAYER ||--o{ GAME_FRIENDSHIP : has
  ACCOUNTS_PLAYER ||--o{ GAME_BACK_UNLOCK : unlocks
  ACCOUNTS_PLAYER ||--o{ GAME_SET_TIER : reaches
  ACCOUNTS_PLAYER ||--o{ GAME_DAILY_BONUS_CLAIM : claims
  ACCOUNTS_PLAYER ||--o{ GAME_GOAL_CONTRIBUTION : contributes
  ACCOUNTS_PLAYER ||--o{ GAME_ACHIEVEMENT_UNLOCK : earns
  ACCOUNTS_PLAYER ||--o{ GAME_FEED_ENTRY : "appears in"
  ACCOUNTS_PLAYER ||--o{ GAME_CUSTOM_SET : composes
  ACCOUNTS_PLAYER ||--o{ GAME_GOAL : "aims at"
  GAME_CUSTOM_SET ||--o{ GAME_CUSTOM_SET_GAME : lists
  CATALOG_CARD ||--o{ GAME_CUSTOM_SET_GAME : "is listed in"
  GAME_CUSTOM_SET ||--o{ GAME_GOAL : "is aimed at by"
  CATALOG_CARD_SEASON ||--o{ CATALOG_SHARE_IMAGE : "is previewed by"
  ACCOUNTS_PLAYER ||--o| GAME_PLAYER_STATE : "has activity, active back, seen watermark, allocation received and seen up to"
  ACCOUNTS_PLAYER ||--o{ ACCOUNTS_REPORT : "is reported by"
  GAME_WEEKLY_GOAL ||--o{ GAME_GOAL_CONTRIBUTION : receives
  GAME_TRADE ||--o{ GAME_TRADE_ITEM : "offers and requests"
  CATALOG_CARD ||--o{ CATALOG_CARD_TEXT : "is translated in"
  CATALOG_CARD ||--o{ CATALOG_CARD_SEASON : "is rated and numbered in"
  CATALOG_SEASON ||--o{ CATALOG_CARD_SEASON : contains
  CATALOG_SEASON ||--o{ CATALOG_SET : defines
  CATALOG_SET ||--o{ CATALOG_SET_MEMBERSHIP : lists
  CATALOG_SET ||--o{ CATALOG_SET_TIER : "requires"
  CATALOG_SET ||--o{ GAME_SET_TIER : "is reached in"
  CATALOG_CARD_SEASON ||--o{ CATALOG_SET_MEMBERSHIP : "belongs to"
  CATALOG_CARD_SEASON ||--o{ GAME_HOLDING : "is held as"
  CATALOG_CARD_SEASON ||--o{ GAME_PACK_CARD : "is drawn as"
  GAME_PACK ||--|{ GAME_PACK_CARD : contains
  CATALOG_CARD_SEASON ||--o| GAME_FIRST_DISCOVERY : "is first found in"
  STEAM_APP ||--o| CATALOG_CARD : "is imported as"
  STEAM_IMPORT_RUN ||--o{ STEAM_APP : fetches
```

```text
gameble/
  app/
    controllers/      # thin; back_office/ holds the back-office
    policies/         # Pundit
    components/       # ViewComponent: card face, panel, buttons, chrome
    frontend/
      controllers/    # Stimulus controllers (TypeScript)
      lib/            # screen modules and shared modules: filter client, tilt, motion, t(), DOM events
      images/pixel/   # exported pixel-art assets
    views/
  app/domains/        # not an autoload root; each domain's own app/ is, its test/ is not
    catalog/app/      # <kind>/Catalog/...: models, queries, operations
    steam/app/        # <kind>/Steam/...: API client, import jobs, raw data, sign-in verification
    accounts/app/     # <kind>/Accounts/...: clients, events, jobs, models, operations, queries
    game/app/         # <kind>/Game/...: models, queries, operations, events, handlers, jobs, card backs
  config/locales/     # fr, en
  test/               # Minitest, fixtures, web layer tests; a domain's tests are in its test/
```

## Capability → Architecture Map

| Capability / Area | Lives in | Governed by |
| --- | --- | --- |
| CAP-1 Steam sign-in | `Steam`, `Accounts`, web layer | AD-4, AD-14 |
| CAP-2 Catalog import | `Steam`, `Catalog` | AD-4, AD-5, AD-19 |
| CAP-3 Rarity | `Steam` (score), `Catalog` (tiers) | AD-4, AD-5 |
| CAP-4 Packs | `Game`, booster screen | AD-3, AD-6, AD-7, AD-16, AD-23, AD-30, AD-31, AD-76 |
| CAP-5 Reveal | booster screen, image filter | AD-7, AD-16, AD-17, AD-23, AD-27, AD-30, AD-31 |
| CAP-6 Collection and sets | `Game` (holdings, set tiers), `Catalog` (sets, theme list) | AD-5, AD-6, AD-10, AD-11, AD-26, AD-35 |
| CAP-7 Card face and detail | web layer, `Catalog`, `Game` (editions owned) | AD-5, AD-11, AD-15, AD-16, AD-18, AD-53 |
| CAP-8 Profile and visibility | web layer, `Accounts`, `Game` | AD-8, AD-11, AD-13, AD-14, AD-15, AD-24, AD-71 |
| CAP-9 Share link | web layer, `Catalog` (preview image) | AD-15, AD-17, AD-21, AD-39 |
| CAP-10 Friends and invitations | `Game` | AD-3, AD-8, AD-13, AD-15, AD-71 |
| CAP-11 Trades and suggestions | `Game`, trade board screen | AD-6, AD-8, AD-13, AD-16, AD-30, AD-31, AD-38, AD-67, AD-71, AD-78 |
| CAP-12 Weekly goal | `Game` | AD-7, AD-9, AD-10, AD-13 |
| CAP-13 Feed and Friends tab | `Game` | AD-10, AD-11, AD-13, AD-14, AD-42, AD-45, AD-49 |
| CAP-14 Data controls | `Accounts`, `Game` (by event), web layer (export) | AD-10, AD-13, AD-14, AD-57, AD-67, AD-72, AD-78, AD-81 |
| CAP-15 Reports and moderation | `Accounts`, back-office | AD-14, AD-77, AD-79, AD-81 |
| CAP-16 Daily bonus | `Game` | AD-7, AD-9, AD-76 |
| CAP-17 Achievements | `Game`, booster screen (reveal mode) | AD-9, AD-10, AD-25, AD-37, AD-57 |
| CAP-18 Signed-out visit | web layer, `Game` | AD-11, AD-14 |
| CAP-19 Repost | `Game` | AD-3, AD-10, AD-13 |
| CAP-20 Card backs | `Game`, booster screen | AD-9, AD-10, AD-16, AD-25, AD-30 |
| CAP-21 Presence | `Accounts` (last seen), `Game` (activity) | AD-9, AD-10, AD-24 |
| CAP-22 Job titles, seats, star and metrics; menu themes | `Game`, web layer | AD-10, AD-18, AD-25, AD-37, AD-64, AD-65, AD-66 |
| CAP-23 Seasonal allocation (after the launch) | `Game`, web layer | AD-5, AD-9, AD-10, AD-11, AD-18, AD-25 |
| CAP-25 Roadmap | `Catalog`, back-office | AD-3, AD-18, AD-29 |
| CAP-27 Custom sets and the Steam library set | `Game`, `Steam` (library read), `app/jobs` (sync) | AD-4, AD-5, AD-14, AD-15, AD-35, AD-36, AD-62 |
| CAP-28 Active goals | `Game`, web layer (collection, card detail, profile) | AD-11, AD-13, AD-35, AD-61, AD-62 |
| CAP-29 Entrusting and the Archives | `Game::Market` | AD-6, AD-40, AD-41, AD-42, AD-43 |
| CAP-30 Listing | `Game::Market` | AD-6, AD-40, AD-41, AD-42, AD-44, AD-46 |
| CAP-31 Bidding | `Game::Market` | AD-10, AD-13, AD-40, AD-41, AD-42, AD-44, AD-46 |
| CAP-32 Auction close | `Game::Market`, recurring job | AD-10, AD-40, AD-41, AD-42, AD-45, AD-46, AD-50 |
| CAP-33 Market and bid history | web layer, `Game::Market` | AD-11, AD-13, AD-15, AD-40, AD-44, AD-46, AD-49, AD-50 |
| CAP-34 Average price | `Game::Market`, collection | AD-11, AD-40, AD-42, AD-45, AD-47, AD-51 |
| CAP-35 Economy settings | back-office, `Game::Market`, `Accounts` (announcement) | AD-40, AD-42, AD-48, AD-50 |
| CAP-36 Indicators and alerts | back-office, `Game::Market` | AD-18, AD-40, AD-41, AD-42, AD-48, AD-50, AD-51 |
| CAP-37 Alt-account signals | back-office, `Game::Market` | AD-40, AD-48, AD-59, AD-60, AD-63 |
| CAP-38 Economy page | web layer, back-office, `Game::Market` | AD-11, AD-14, AD-16, AD-18, AD-40, AD-47, AD-48, AD-51 |
| CAP-39 Duel values | `Catalog` (card-season columns), the card component's duel form on deck and duel screens | AD-5, AD-53, AD-70 |
| CAP-40 Decks | `Game` (decks), deck editor, Deck tag | AD-10, AD-15, AD-52, AD-53, AD-54, AD-62, AD-70, AD-82 |
| CAP-41 Live duels | `Game` (duels), `Accounts` (reachability), duel screens | AD-10, AD-13, AD-14, AD-15, AD-16, AD-30, AD-49, AD-54, AD-55, AD-56, AD-70, AD-71, AD-75, AD-82 |
| CAP-42 Duel rewards and record | `Game` (duels), packs, achievements, profile | AD-7, AD-37, AD-54, AD-57, AD-82 |
| CAP-44 Wanted cards | `Game::Market` (wanted table), market, card detail, bell | AD-10, AD-11, AD-35, AD-44, AD-46, AD-61 |
| CAP-45 Selling wanted cards from Confier | `Game::Market`, Confier wanted table | AD-40, AD-41, AD-43, AD-59, AD-61 |
| CAP-46 Buy orders | `Game::Market`, order form, recurring job | AD-10, AD-40, AD-41, AD-42, AD-46, AD-50, AD-58, AD-63 |
| CAP-47 Direct sale to an order | `Game::Market`, listing form, Confier wanted table | AD-10, AD-41, AD-44, AD-45, AD-47, AD-49, AD-59 |
| CAP-48 Archive shop | `Game::Market`, shop screen, market search | AD-10, AD-41, AD-42, AD-43, AD-45, AD-60, AD-63 |
| CAP-49 Capacity slots | `Game` (capacity), `Game::Market::Ledger` | AD-35, AD-41, AD-42, AD-52, AD-62 |
| CAP-50 Practice duel | `Game` (duels, bot planner, `duel_bots` queue) | AD-52, AD-54, AD-56, AD-82 |
| CAP-51 Duel measurement | `Game` (duels), back-office | AD-54, AD-57 |
| CAP-52 Deferred duels | `Game` (duels, notices), bell, device push | AD-44, AD-54, AD-55, AD-56, AD-69, AD-75, AD-82 |
| CAP-53 Stakes and double-or-nothing | `Game` (duels, holdings, trades) | AD-6, AD-8, AD-10, AD-54, AD-63, AD-67, AD-75 |
| CAP-55 Squads | `Game::Squads`, `Game::Connections`, `Accounts` (name screening, reports), squad screens, bell | AD-10, AD-14, AD-15, AD-25, AD-71, AD-72, AD-77, AD-81 |
| CAP-56 Squad wars | `Game::Squads`, `Game` (duels, packs, ledger), the hourly war job | AD-7, AD-10, AD-14, AD-37, AD-41, AD-54, AD-64, AD-67, AD-71, AD-73, AD-74, AD-75, AD-76 |
| CAP-57 Trade threads | `Game::Conversations`, bell, private streams, export (CAP-14) | AD-8, AD-13, AD-69, AD-71, AD-77, AD-78, AD-81 |
| CAP-58 Staff queue | web layer (`StaffQueue` and its two policies), `Accounts`, `Game::Squads` | AD-13, AD-14, AD-77, AD-79, AD-80, AD-81 |
| CAP-60 Daily Pixel | `Game::DailyPixel` (puzzle, plays, capsule), `Catalog` (pixel steps, pool), the render job and `PixelSteps` (web layer), the draw job, back-office | AD-7, AD-9, AD-13, AD-15, AD-17, AD-83, AD-84, AD-85, AD-86 |
| CAP-61 Personal missions | `Game::Missions` (calendar, progress, completions, capsules), `Game::Market` (entrusted copies, sales opened), hub, private streams, back-office | AD-7, AD-9, AD-10, AD-13, AD-14, AD-41, AD-74, AD-76, AD-87, AD-88, AD-89, AD-90 |
| CAP-59 Deck shapes and winners per rules version | `Game` (duel snapshots and results), back-office | AD-52, AD-54, AD-57 |
| Lanes duel release order (1.5.0) | migrations, deploy task | AD-82 |
| Social release order | migrations, jobs | AD-80 |
| Legal page | web layer | AD-18 |

## Deferred

- **Daily Pixel pool and grids:** the number of Épique and Légendaire games without Adult in the published season is not measured on production; it sets how many days pass before a game repeats (AD-83). The nine grid sides of `PixelSteps` are tuned on real covers by the story that builds the render, within the UX's rule that the last step is almost sharp.
- **Steam's terms on stored derived art (the author's check, before the release):** whether a stored pixelated image of store art is allowed (AD-83, AD-39). If it is not, the steps become a short-lived cache rendered on demand behind `Catalog::PixelStep`; the rest of the design holds.
- **Prestige formula and tier thresholds:** settled: the tier shares in `Catalog::RarityThresholds` were kept on the first real import, and the formula is `review_count + percent_positive / 1000`, the count ranking and the rating only ordering equal counts (author, 2026-10-13; `catalog-and-rarity.md`, Rarity). It replaced `log10(review_count) + 4 × Wilson lower bound` (2026-10-06).
- **Which card backs ship beyond one per set at its back tier:** the achievement backs are settled in `achievements.md`; goal and event backs stay open in the spec; AD-25's constant holds them all.
- **Trade suggestion cache:** AD-38 computes suggestions on read; a stored or cached form is designed only if the query is measured past the page budget.
- **Moving share images to object storage (AD-21):** add `aws-sdk-s3` (1.237.0 on 2026-10-30) to the Stack, an S3 entry in `config/storage.yml` with the store's `endpoint` and `force_path_style`, `request_checksum_calculation` and `response_checksum_validation` set to `when_required` unless the store accepts the SDK's default checksums, the Kamal secrets per destination, an upload and download check on staging, then the switch and a render version bump. Until then a lost volume is healed by the same bump.
- **Steam library daily budget:** the share of the key's daily quota left to AD-36's sync is a configuration value set once the import's own daily use is measured.
- **Set numbers on real data:** the theme list, the franchise and studio minimum, the hall of fame thresholds and the tier table by set size are set by the spike that opens epic-recognizable-sets; AD-5 fixes only where they live.
- **Theme list as back-office data:** when Season preparation moves it out of code, theme names become catalog data, an AD-18 exception like card text; designed in an update run before that story.
- **Feed selection thresholds and ticker events:** tuned with real activity; the rule lives in one handler (AD-13). The sale threshold is a setting (AD-42).
- **Presence windows:** the "online" window and the activity's display time are tuned in play; AD-24 fixes only where they are read from.
- **Reference low-end Android and the performance spike:** the device is chosen before the booster story, which starts with a spike on the opening, the Légendaire sequence and an idle hub (AD-27's budget).
- **Fractional device-pixel ratios:** whether art canvases snap to whole device pixels is settled by a measurement on a 125 % Windows laptop.
- **Rails 8.1 support window:** bug fixes end in October 2026; move to the next minor when it ships.
- **Generator leftovers:** `propshaft`, `image_processing` and `jbuilder` are removed once checked unused; `vite` and `vite-plugin-ruby` are pinned exactly like the rest.
- **Weekly goal rewards:** delivered by a job running one per-player operation per contributor (AD-14), with the week's card back when it has one.
- **Event retention and partitioning:** decide when the event tables pass 50 million rows.
- **Read replica:** added when the primary's read load is measured as the limit; AD-11 makes it a configuration change.
- **Dedicated real-time or job backend:** when Solid Cable or Solid Queue is measured as the limit; AD-12 makes it a configuration change.
- **Production backup schedule and restore drill:** set before launch; staging exists since 2026-10-06, the production LXC and its registry since 2026-10-16.
- **K3s:** only if Kamal on several servers stops being enough.
- **Publishing the image filter:** an npm package, then a Rails gem wrapper; a side quest outside the MVP. AD-17 keeps it extractable.
- **Admin interface gem and the back-office design:** the back-office stays plain Rails pages plus Mission Control Jobs, outside the redesign.
- **Archive resale:** designed in AD-60; selling Légendaires is setting their Archive price (AD-42).
- **Wanted refresh cost:** `RefreshWanted` runs inside every pack opening (AD-61); measured against AD-7's 200 ms p95 on `POST /packs` before the release. If it exceeds it: does an event that only raises holdings delete just the credited games' `goal` rows (a held game is missing from no goal), or is the refresh deferred to a job?
- **Archive stock row contention:** `BuyFromArchives` holds its stock row from its lock to commit, handlers included (AD-60). Measured on a popular Archive card before opening the shop: does the decrement move to one conditional `UPDATE ... WHERE quantity > 0` as the last write before the ledger post, with Archive stock rows moved after custom sets in AD-10's lock order?
- **Wanted table size:** how many lines one `ApplyWantedChoices` validates at most (it holds every drawn order owner's bank lock for one transaction, AD-59), and whether its lines count against the listing and entrusting rate limits, and a refused validation against its own (AD-40).
- **Market browsing filters and the typical price per rarity (optional in `market-economy.md`):** set by the UX; `Game::Market` queries own the filters. The notices that follow the outbid one are settled in AD-44.
- **Ledger partitioning:** decide when the entries table passes 50 million rows.
- **Later economy charts:** an edition compared with the game's other editions, market volume, the week's largest rises and falls with sparklines, a player's collection value over time and their own PiCoin flows, and a Lorenz curve in the back-office. Market-wide ones extend `EconomySeries` and the snapshot. Per-player ones need per-player daily rows, and a rule for cards with no sale, designed in an update run before they are built.
- **Native apps:** a later version. Seasons after the first are carried by AD-5's holding rule and CAP-23's allocation.
- **War capsule contents:** the author fixed it (2026-12-02): the war capsule is 3 cards drawn with the weekly reward pack's odds, at least one Épique or better (AD-76).
- **War tiebreak by age:** the spec stops at capsules then sales revenue (`squad-wars.md`); AD-74 adds the older squad as a last resort, `decided_by` `age`, so that a war always has a winner. Confirmed by the author on 2026-12-02: a war with no winner is refused, and an all-level war is not expected to happen, so the older squad is only the last resort.
- **Squadmates in wealth and holdings:** AD-71 moves `FortuneBoard` and `FriendsHolding` behind `Connections`, so a squadmate sees them as a friend does, because the spec says every friendship gate applies to squadmates; a public squad joined in one click then shows wealth and holdings to whoever joins. Confirmed by the author on 2026-12-02.
- **Who a leader may invite:** AD-72 limits an invitation to the leader's own friends by a friendship row (the UX lists them); the spec says only that a private squad is joined on the leader's invitation. Confirmed by the author on 2026-12-02.
- **Squad limits:** 3 renames a day, 10 pending invitations, 500 messages a thread, the 5-minute settlement grace and the 24-hour pairing window are first settings, tuned in play.
- **Privacy notice:** the squad-name processor entry (AD-77) is a task of the social release; the notice names only Clerk today.
- **War duel farming:** nothing limits war duels per pair beyond one pending challenge. Unstaked war duels have no alt signal today (AD-63 holds none for duels; AD-67's staked transfers feed `RefreshAltSignals` and a war duel between non-friends carries no stake), so two alts on opposing squads could trade wins unseen; a back-office list of repeated war-duel pairs, a per-pair cap or a signal is added only if the back-office shows the pattern.
- **Pairing quality:** AD-73's seeded shuffle ignores strength; a pairing by closeness waits for real wars. Whether enough squads form at about 33 members is read through the spec's success signal.
- **Squad name screening model and cost:** the model, timeout and retries of `Accounts::NameScreener` are constants of the class (AD-77); its cost is measured against the few names set a day.
- **Later chats:** squad discussions add a conversation kind (AD-78) and decide moderation then; the trade thread's reports and `hidden_at` are the base.
- **Ranked duels (CAP-43, `duel-rules.md` › Later):** parked until the player count can fill a queue; AD-54's rules and AD-56's clock are their starting point. Nothing feeds their matchmaking from seum any more (AD-68).
- **Duel tuning after the lanes release:** the price of a card, the deck and turn budgets, the DEF multiplier and the numbers of turns and lanes are values of a `DuelRules` version (AD-54); a change is a new version, and AD-57's page and its table of deck shapes measure each. The spec's signal for a first tuning is a deck style above 60 % over 200 duels in that table.
- **Live turn clock:** 45 s a turn and the reveal's staging time are first settings of `DuelClock` (AD-56), to be tried on the mockup before the build; the staging time is set by the story that builds the reveal. A seat whose lease lapsed gets, on its return, the later of the stored deadline and the return plus 45 s, once per seat and turn (author, 2026-12-09), then its 60 s of absence only, where the shooting duel paused the clock at each absence.
- **Both seats absent at once:** settled (author, 2026-12-09): a draw with ending `absence`, by the empty turns or by the 60 s (AD-54, AD-56).
- **Game deck shapes:** the aim of each of the three recipes under version 3's price (AD-52), its size of 8 to 12 cards and the cost range of its cards within 85, is set by its story from the locked rule's sample of `forge-duel-lanes.md`.
- **The last step of the lanes release (AD-82), settled by the author on 2026-12-22 (two releases; a version-2 duel keeps only its row):** when `game_duel_shots` and the version-2 reader go, and whether a version-2 duel should keep more than its row, is decided when that release is cut.
- **A late acceptance of a deferred challenge:** AD-56 gives the seat still awaited its acceptance plus `turn_days` when the other has placed within the 48 hours; the author's rule only cancels a challenge in which nobody placed, and has not settled this case.
- **The release that offers the duel achievements:** they stay withheld until the author offers them (AD-57); whether that is 1.5.0 is decided with the release.
- **Deck reading cost:** game decks store their rows, so `DeckBuilder` no longer runs per render (AD-52); `EffectiveDeck` still runs once per deck on the deck list and for the Deck tag, to be measured on the largest collection if those pages slow down.
- **Seat lease timing:** 5 s ahead every 2 s (AD-55) is a first setting; revisit once Solid Cable's load with live duels is measured.
- **Live duel load:** Solid Cable and one scheduled job per deadline until measured otherwise; AD-12 makes a dedicated backend a configuration change.
- **Pioneer (`later-roadmap.md`):** `game_first_discoveries` already keeps the discovering player per card-season through a deletion (AD-14), so the feature needs no migration; the web layer composes the card detail with that player's name through AD-49's component.
