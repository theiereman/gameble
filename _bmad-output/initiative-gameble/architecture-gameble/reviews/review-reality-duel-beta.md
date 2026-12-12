# Reality review: duel beta (AD-52 to AD-57 rewritten, AD-67 to AD-69 added)

- **Date:** 2026-12-02
- **Subject:** `architecture-gameble.md`, uncommitted diff on `develop` (64be56a2; code identical to `origin/develop`)
- **Lens:** was every class, table, column, job, queue, operation, query, concern and event the new ADs name as existing or reused checked against the code and `db/schema.rb`, and does it work the way the AD assumes? Are the implied migrations named? What does it risk for production data?

## Verdict

**Revise before ticketing.** Almost every name the ADs reuse exists and does what they say (list below). What is missing is the migrations and reader changes that the existing schema forces. It has five gaps that would break a build or production data if built as written:

1. the alpha deck data step is ordered so it would leave copies reserved for good;
2. the `game_duels` and `game_duel_seats` constraints and indexes cannot hold a version-2 or deferred duel;
3. the presence lease would auto-play deferred shots;
4. alpha duels still open at the deploy are left in limbo;
5. a deleted or banned player's stakes have no path.

None of these needs a design change. Each needs one rule or one named migration.

Counts: **1 critical, 6 high, 10 medium, 8 low.**

## Confirmed as the ADs assume

| Name in the ADs | Evidence |
| --- | --- |
| `Game::BankLock` (advisory, per player) | `app/domains/game/app/models/game/bank_lock.rb:6`; duels take it through `TradeLocks.players` in `duel_steps.rb:30` (good-standing players only, so "a removed player's skipped" holds) |
| AD-6 `reserved` on holdings, `quantity >= reserved >= 0` | `db/schema.rb:786-797` (`game_holdings_quantity_check`) |
| AD-8 reservation and acceptance | `trade_steps.rb:96-108` (`shift_reserved`), `accept_trade.rb:27-28` with `MoveHoldings#move(released:)` (`move_holdings.rb:6`) |
| `Game::ReservedCopies` with an in-deck share | `queries/game/reserved_copies.rb:3,5` (`in_deck`, `on_sale`, residual `in_trade`) |
| `Game::DecksHolding` | `queries/game/decks_holding.rb:2` (names only; "last copy of that game" is new) |
| `Game::Capacity.limit(player, :deck)` | `queries/game/capacity.rb:3-8` (free 3, ceiling 5; matches the three game decks in the three free slots) |
| `Game::PracticeBot`, one private player per human | `models/game/practice_bot.rb:8`, `accounts_players.bot_of_id` unique (`schema.rb:116`) |
| `Accounts::NoteReachable`, 45 s lease, `PlayerStreamChannel` every 30 s with `periodically` | `accounts/.../note_reachable.rb:3`, `app/channels/player_stream_channel.rb:2-4` |
| `Game::ReachableFriends` | `queries/game/reachable_friends.rb:5` |
| Seat stream by opaque key and locale, presence lease 20 s / 10 s | `app/channels/duel_seat_channel.rb:2,19`, `operations/game/note_duel_presence.rb:3` |
| `Game::DuelDeadlineJob(token, move_number)` and `Game::SweepDuelDeadlinesJob` on `duels` | `jobs/game/duel_deadline_job.rb:3-5`, `jobs/game/sweep_duel_deadlines_job.rb:3`; every 10 s in both blocks, `config/recurring.yml:84-87,137,157` |
| Jobs enqueued after commit | `config/initializers/active_job.rb:6-8` sets `enqueue_after_transaction_commit` on `ActiveJob::Base` (Rails 8.1.4.1), so pack jobs that inherit it directly follow it |
| `AfterCommitBatch` and the market push subscriber | `app/models/after_commit_batch.rb:1`, `app/models/market_push_notice.rb:10`, subscribed at `config/initializers/event_store.rb:62`, job `app/jobs/market_push_notice_job.rb` |
| `game_market_tied_accounts` and a reader | `schema.rb:1100`, `queries/game/market/tied_accounts.rb:4` |
| `GrantAchievementsJob` follows events through one map | `handlers/game/handlers/achievements.rb:4,30`; `DuelFinished` carries `challenger_id`/`opponent_id` (`duel_steps.rb:136`) |
| `duel` pack kind, 3 cards, `duel_day`, one per day | `schema.rb:1132-1157` (`index_game_packs_one_duel_pack_per_day`, `game_packs_duel_day_check`), `Pack::DUEL_SIZE`, `DrawOdds::DUEL = BONUS`, `Fortune` `duel_packs` |
| `game_duels.capsule` values | `schema.rb:633-634` (`granted`, `automatic_move`, `already_won_today`) |
| `catalog_card_seasons.review_count` (nullable, ≥ 1) and `rating` = Steam % positive (0 to 100, numeric(5,2), not null) | `schema.rb:205-224`; `steam/.../card_mapping.rb:30-31` maps `rating: review_percent_positive` |
| `Catalog::PublishSeason` runs in one transaction and has the season's rows with `rating` and `review_count` | `catalog/.../publish_season.rb:27-42`, `catalog/.../season_rows.rb:3-14` |
| `game_duels.rules_version`, `move_number`, `move_deadline_at`, `token`; seats with role, status, `stream_key`, `present_until`, `deck_token` | `schema.rb:533-552,599-645` |
| `Game::DuelView.for(duel, seat)`, `DuelRules::VERSION` | `models/game/duel_view.rb:6`, `models/game/duel_rules.rb:3` |

The ADs name these as new and they do not exist yet, as expected: `DeckBuilder`, `RebuildGameDecks`, `EffectiveDeck`, `DuelPlanner`, `DuelReminderJob`, `RequestedStakes`, `ChallengeFromTrade`, `DuelDeciles`, `LaunchDuel`, `WithdrawChallenge`, `Shoot`, `PlayAutomaticShot`, `PlayBotShot`, `game_duel_shots`, `game_duel_stakes`, `game_duel_seum`, `game_duel_notices`.

## Critical

### C1. The alpha deck data step, in the order written, leaves every deck copy reserved forever

- **Location:** AD-52, Costs.
- **Evidence:** The deck share of `reserved` is stored nowhere. It can only be derived from the deck rows: `reserved_copies.rb:5-6,37-38` joins `DeckCard.of_player` and counts 1 per decked edition. The Costs line reads "deletes every alpha deck and its cards, lowers each holding's `reserved` by its deck share". If the deletion runs first (`game_deck_cards` cascades from `game_decks`, `schema.rb:1396`), there is nothing left to compute the share from. Every copy that was in a deck stays reserved: it cannot be traded, sold or entrusted, and nothing ever releases it. If the decrement runs without a guard on a holding whose invariant has drifted, `game_holdings_quantity_check` (`reserved >= 0`) aborts the migration and the deploy.
- **Fix:** State the step as one transaction, in this order. Lower `reserved` by 1 for each distinct (player, card-season) in `game_deck_cards ⋈ game_decks`. Use `reserved = reserved - 1 WHERE reserved >= 1` and report the rows it skips. Then delete the decks. Before the deploy, run a read-only check in production: count the decked editions whose holding has `reserved < 1`. Ship the step in the same release as the reader changes of H5, and stop old-code deck operations from running between migration and restart (for example, run it in the entrypoint task after `db:prepare`, as `game:compute_first_duel_stats` does today, `bin/docker-entrypoint:5`).

## High

### H1. The `game_duels` checks and index reject a version-2 duel and know no `accepted` state

- **Location:** AD-54 Rule and Costs ("expand: nullable for version 1, checks per version; states gain `accepted`"); AD-56; AD-67.
- **Evidence:** All in `db/schema.rb`, plus the code that encodes the same assumptions.
  - `game_duels_started_check` (`:624`) requires `first_caller`, `challenger_draw_order` and `opponent_draw_order` to be non-null for every `active` or `finished` duel. A version-2 duel has `first_shooter` and no draw orders.
  - `game_duels_ended_check` (`:625`) ties `ended_at IS NULL` to `challenged` or `active` only, so an `accepted` duel must carry an `ended_at`.
  - The partial index `index_game_duels_on_move_deadline_at` (`:621`), `DuelsDue::OPEN` (`queries/game/duels_due.rb:3`) and `DuelClock#open?` (`models/game/duel_clock.rb:15`) all list only `challenged` and `active`, so a staked launch deadline is never swept.
  - `DuelDeadlines.settle` (`jobs/game/duel_deadlines.rb:10`) maps every non-`challenged` state to the automatic move.
  - The AD names `mode` (`live`, `deferred`, `practice`), but the table has `practice boolean` (`:620`) with 14 Ruby files reading it, and `bot_archetype` with its check (`:626`), which version 2 no longer uses.
- **Fix:** Add to AD-54's Costs:
  - rewrite `game_duels_started_check` per `rules_version`;
  - add `accepted` to `game_duels_ended_check`, to the deadline partial index (a concurrent index in its own migration) and to the open-state readers;
  - name the `mode` backfill from `practice` (expand: add `mode`, backfill, check; contract: drop `practice` after its readers), or keep `practice` and add only `deferred`;
  - decide `bot_archetype`'s fate;
  - say which operation a lapsed `accepted` deadline runs (`LapseChallenge` releasing both sides, or `WithdrawChallenge`).

### H2. The one-seat-per-player indexes are global, and "live seats only" needs a column the seat does not have

- **Location:** AD-55, last bullet ("a partial unique index on live seats; deferred seats are not limited").
- **Evidence:** `index_game_duel_seats_on_seated_player_id` and `..._on_invited_player_id` (`schema.rb:543,545`) are unique on `player_id` for every `seated` or `invited` seat. A partial index cannot filter on `game_duels.mode`, so the AD's index needs a mode column (or a `live` flag) on `game_duel_seats`. The code assumes one seat per player in many places: `DuelSteps#seated?`, `#busy?`, `#idle` and `#free` (`duel_steps.rb:62-70`), `HeldSeats` (`queries/game/held_seats.rb:8`, which indexes by status and keeps one seat), `DuelInProgress`, and `ReachableFriends`' `in_duel` (`reachable_friends.rb:9`). As things stand, a second deferred duel fails on the index, and one deferred duel blocks every live challenge.
- **Fix:** Name the migration in AD-55's Costs: a seat column copied from the duel's mode, then replacement partial indexes `WHERE status = 'seated' AND live` (concurrently, in their own migrations). Name the readers that must filter to live seats.

### H3. The presence lease would play deferred shots automatically a minute after the player leaves the screen

- **Location:** AD-55 ("A deferred duel keeps no lease"); AD-56.
- **Evidence:** `DuelSeatChannel` calls `NoteDuelPresence` for any `seated` seat (`duel_seat_channel.rb:24`, `note_duel_presence.rb:11-13`), whatever the duel's mode. `DuelClock#deadline` takes the earlier of `move_deadline_at` and `present_until + 60 s` (`duel_clock.rb:24-27`). `DuelsDue` selects any open duel with a seat whose lease has lapsed (`duels_due.rb:4-6`). A player who opens a deferred duel and closes the tab is therefore "absent". The sweep plays their shot about 60 s later instead of after `shot_days`.
- **Fix:** Add a rule: presence is noted and read only for live seats. `NoteDuelPresence` skips non-live seats, and `DuelClock` and `DuelsDue` ignore `present_until` when the duel is not live. Add a test: a deferred seat that subscribes and then leaves keeps its `shot_days` deadline.

### H4. Alpha duels still open at the deploy have no defined end

- **Location:** AD-54 ("version 1 duels ... stay, read-only"), AD-52 Costs (alpha decks deleted).
- **Evidence:** Version-1 duels in `challenged` or `active` hold `seated`/`invited` seats (unique indexes, H2), deadlines, and pending `DuelDeadlineJob`s. The jobs, `PlayAutomaticMove` and `AnswerRound` would then run against an engine the AD keeps "for version-1 history views only". A `challenged` alpha duel's `AcceptChallenge` reads `seats[:challenger].deck_token` (`accept_challenge.rb:19`), a deck the data step deletes, and would lapse at best. The sweep runs every 10 s and would report errors for each such duel until it ends.
- **Fix:** Add a data step, before the deck deletion: every version-1 duel not ended becomes `lapsed` (challenged) or `cancelled` (active), with no result, no capsule and its seats `left`. Or drain it before the deploy (announce, then wait for open alpha duels to finish). State that the version-2 clock code ignores `rules_version = 1` rows.

### H5. The deck block is read in seven more places than `ReservedCopies`

- **Location:** AD-52 Rule ("AD-6's `reserved` never counts deck membership") and Costs (only "drops `Game::ReservedCopies`' in-deck share").
- **Evidence:** Each of these keeps subtracting a copy for a deck once `reserved` no longer holds it:
  - `TradeSteps#requestable` (`trade_steps.rb:31-34`) still subtracts 1 per decked edition from what a friend may request;
  - `HeldCopies::Row#offerable` and `in_deck` (`queries/game/held_copies.rb:3-8`);
  - `TradesHelper#reserved_elsewhere` (`app/helpers/trades_helper.rb:18`, `reserved - 1` when decked, which goes negative once `reserved` is lowered);
  - `CardDetailsHelper` (`:81`, the "in a deck" reason);
  - `Game::DeckedEditions` and `DeckEditor#decked_elsewhere` (`app/models/deck_editor.rb:46,81`);
  - `DeckSteps#reserve_copy`, `#release_copies` and `#free_copy` (`deck_steps.rb:50-71`), and `RemoveFromDecks` with its controller.
- **Fix:** List them in AD-52's Costs as readers to remove in the same release as the data step. Add an AD-52 test: a decked edition's last copy can be requested in a trade and sold to an order, and `reserved` is unchanged by deck edits.

### H6. A deleted or banned player's stakes and duels have no path

- **Location:** AD-56 ("A banned or deleted player's seat is played automatically to the end, at once"), AD-67, AD-68.
- **Evidence:**
  - **Deletion:** `Handlers::PlayerDeleted` → `ReleasePlayer` (`operations/game/release_player.rb:6-35`), which deletes the player's `Holding` and `Deck` rows in one transaction. `ReleaseDuelSeats` (`release_duel_seats.rb`) only lapses a received challenge and nulls `left` seats. Nothing plays an active duel to its end. If one were played after the holdings are gone, settling the stake would move copies from rows that no longer exist, or credit a winner with nothing.
  - **Ban:** `Handlers::PlayerBanned` only runs `DropFriendsAndTrades` (`handlers/game/handlers/player_banned.rb:5`). A staked `challenged` or `accepted` duel keeps both sides reserved until its deadline, and a deferred duel's deadline can be 48 h away.
  - `DuelDeadlines.settle` needs `Accounts::PlayerById` of the mover (`duel_deadlines.rb:8`), and `game_duel_seum` rows are not in `ReleasePlayer`'s list (accounts are soft-deleted, `accounts_players.deleted_at`, so no FK cascade helps).
- **Fix:** Add one rule shared by AD-56 and AD-67. `ReleasePlayer` and the ban handler first end every open duel of the player under the duel lock: pending challenges lapse and release both stakes, and active duels play to the end with settlement. They do this before `Holding.delete_all`. Add `game_duel_seum` and `game_duel_notices` deletion to `ReleasePlayer` (AD-46's list). Decide whether a ban settles stakes or voids them (a ban for cheating should probably void).

## Medium

### M1. Double-or-nothing does not fit the trade model

- **Location:** AD-67, `ChallengeFromTrade`.
- **Evidence:**
  - A trade line has a quantity of 1 to 999 (`TradeItem::MAX_QUANTITY = 999`, `models/game/trade_item.rb:7`, `trade_steps.rb:17`). A stake row is "quantity 1 ... unique on duel and card-season and side", so a 3-copy trade line cannot be copied.
  - A trade has a `revision` that `CounterTrade` changes (`trade_steps.rb:66`), so the stake can go stale while the challenge is pending.
  - "Closes the trade" has no status: `game_trades_status_check` allows only `open`, `cancelled`, `declined`, `accepted` and `expired` (`schema.rb:1271`), and `TradeUpdates` and the bell read those statuses.
  - While the challenge is pending, the recipient's own `AcceptTrade` fails `:requested_cards_unavailable`, because the stake now reserves its request side (`trade_steps.rb:85-88`).
- **Fix:** Either give stake rows a quantity (and lift the 4-row cap to match `MAX_CARDS_PER_SIDE = 4` lines), or refuse a trade with any quantity above 1 (`:open_request` or a new code). Store the trade's revision on the duel and have `AcceptChallenge` fail `:trade_changed` if it moved. Name the closing status (a new `duelled`, with its check and readers) or reuse `cancelled`. Say whether `AcceptTrade` stays possible while a double-or-nothing challenge is pending.

### M2. "As AD-8's acceptance moves cards" leaves out what acceptance does around the move

- **Location:** AD-67, settlement bullet.
- **Evidence:** `AcceptTrade` also runs `ReceiveSeasonAllocation` for both players and `ShowcaseEntry.remove_unheld`, records set tiers (`SetTier.record`), and publishes `TradeAccepted`, which feeds achievements and the trade feed entry (`accept_trade.rb:25-37`). Settling a stake without `remove_unheld` leaves a showcase showing a card the player no longer holds. Without the tier step, a set completed by a won pot is never recorded.
- **Fix:** List the steps the finishing operation runs on a staked duel: the move via `MoveHoldings`, showcase pruning, set tiers, and the wanted refresh (AD-61) for both players. Say whether the pot feeds the feed.

### M3. Refusing a stake between tied accounts shows the tie to the player

- **Location:** AD-67, last bullet, against AD-63 ("never shown or named to a player").
- **Evidence:** `game_market_tied_accounts` is rewritten by `RefreshAltSignals` from heuristic signals (`schema.rb:1100-1108`, AD-63). A `:tied_accounts` failure with its own message, or a hidden DUEL button, tells both players that staff flagged them.
- **Fix:** Amend AD-63 to name this reader, and decide the wording: a neutral refusal such as "stake unavailable" that does not mention the tie, or an accepted leak recorded as an author decision.

### M4. AD-69's bell and push mechanism does not match AD-44's

- **Location:** AD-69.
- **Evidence:**
  - Market notices have no "seen" state (`game_market_notices`, `schema.rb:967-983`). A bell line is hidden by keys the client POSTs to `MarkBellRead`, stored in `game_bell_reads` (`operations/game/mark_bell_read.rb`, `queries/game/bell_read_keys.rb`), and a GET may not write. So "reading it in the bell marks it seen" describes no existing mechanism.
  - The bell already has duel lines, `DuelLine` (resume or finished, from seats, reading `challenger_score`/`opponent_score` of version 1; `queries/game/bell_items.rb:12,44-65`). The AD does not say whether `game_duel_notices` replaces them.
  - The 2-hour reminder is written by `DuelReminderJob`. The push path starts from an event the subscriber hears (`event_store.rb:62`), so the reminder needs an operation and event that the AD does not name.
- **Fix:** Say that duel notice lines are hidden through `MarkBellRead` keys like every bell line. Say that `game_duel_notices` replaces `DuelLine` for deferred duels and what happens to live resume lines. Name the reminder's operation and event (for example `Game::RemindDuelShot` → `DuelShotReminded`).

### M5. Removing `game_duel_stats` reaches more than the Costs list, including the boot command

- **Location:** AD-53, Costs.
- **Evidence:**
  - `bin/docker-entrypoint:5` runs `game:compute_first_duel_stats` (`app/domains/game/lib/tasks/game.rake:47-52`) on every server start. Removing `DuelStat` without that task fails the boot (`test/config/docker_entrypoint_test.rb` covers it).
  - `Handlers::SeasonPublished` enqueues `ComputeDuelStatsJob` (`handlers/game/handlers/season_published.rb:8`).
  - `Achievements` reads `DuelStat::STATS` (`models/game/achievements.rb:97`).
  - Other readers: `PracticeBot.catalog`, `DeckArchetypes`, `DuelSnapshot`/`DuelProfiles`, `DeckSteps#ranked`, `DeckCoverage`, `CardsController`'s duel profile, `FeedEntries`/`FeedItems`/`feed_helper`, and `db/seeds.rb`. About 40 app and test files in all.
  - The version-1 history the AD keeps (`DuelRules::Alpha`) rebuilds cards through `DuelCard.from_snapshot` and `DuelStat::STATS`/`DIRECTIONS` (`models/game/duel_stat.rb:5-7`), which live in the model being dropped.
  - Existing `duel_stats` feed entries (`player_id` null, `moves` set) must be deleted, with their reactions and reaction notices, before `game_feed_entries_duel_stats_check`, `..._set_check`, `..._kind_check` and `index_game_feed_entries_one_duel_stats_per_week` (`schema.rb:672,677-680`) are tightened.
- **Fix:** Add to Costs:
  - the entrypoint task and its test;
  - the `SeasonPublished` subscriber;
  - moving the version-1 stat names into `DuelRules::Alpha` before the drop;
  - the data deletion of `duel_stats` feed rows;
  - the feed check and index changes as a contract migration.

### M6. The duel achievements are defined on version-1 concepts

- **Location:** AD-57, first bullet ("duel achievements read version-2 duels and shots only").
- **Evidence:** `Achievements::DUEL_METRICS` includes `common_beats_legendary_rounds`, `shutout_duels`, `margin_wins` and `distinct_stats_won` (`models/game/achievements.rb:3,94-97`). `DuelAchievementMetrics` reads `game_duel_rounds`, scores and margins (`queries/game/duel_achievement_metrics.rb:6-24`). None of these exists in version 2. `OFFERED` rejects every duel achievement (`achievements.rb:102`).
- **Fix:** Name the version-2 metric for each kept key (or retire the keys), the query that computes them from `game_duel_shots`, and the removal of the `OFFERED` filter. Add `DuelFinished => [:challenger_id, :opponent_id]` to `Handlers::Achievements::EVENTS`.

### M7. `UndoDeckChange(deck, change_token)` has no storage

- **Location:** AD-52, editor bullet.
- **Evidence:** No table or column holds deck changes, and `game_decks` gains only `recipe` and `edited_at` in the Costs.
- **Fix:** Name the store: a `game_deck_changes` row per change (token, deck, kind, before and after), kept N deep or for a TTL. Or define undo as a client-held inverse sent as a normal `SwapDeckCard`/`MoveDeckCard`, and drop the operation.

### M8. New columns the rules use but the Costs do not name

- **Location:** AD-54, AD-67, AD-68.
- **Evidence:**
  - `refused_at`: AD-67 does not say whether it goes on the seat or the duel.
  - `seum_ready` on `game_duel_seats`: AD-68's Costs say "none beyond the table".
  - The shot's "exact chance (a rational)": Postgres has no rational type, and `numeric` rounds.
  - "target index or exposed" has no encoding.
- **Fix:** List them in Costs and state the chance as two integer columns (numerator and denominator), compared with `SecureRandom.random_number(denominator) < numerator + seum bonus`.

### M9. The seum gauge can be spent twice across simultaneous deferred duels

- **Location:** AD-68 with AD-55 (deferred seats unlimited).
- **Evidence:** "A duel copies each seat's full gauge ... at the start (`seum_ready`)." Two deferred duels against the same friend can both start with `seum_ready`. Spending it in one sets the stored gauge to 0, but the other seat's copy stays true. The AD's own "Prevents" lists "seum counted twice".
- **Fix:** Make `Shoot(seum: true)` lock and check the `game_duel_seum` row (notches = 3) under the duel's bank locks. Or clear `seum_ready` on the player's other open duels against that friend in the same transaction. Add the seum row to AD-10's lock order.

### M10. The `duels` queue has no worker of its own, and the bot planner would share it

- **Location:** AD-56 Costs ("a `duels` queue worker as before"); AD-54 (`PlayBotShot` on `duels`).
- **Evidence:** `config/queue.yml:4-12`: "duels shares the default worker, ahead of it" (3 threads for `duels` and `default`). `DuelPlanner` plays 32 endings for every option (up to 4 hand cards × 4 targets, with a full replay each) in Ruby, under the GVL, on those same threads. Deadline jobs, stream renders and the market's default jobs wait behind it.
- **Fix:** Correct "as before" to "shares the default worker". Either bound the planner's cost (a time budget, or fewer playouts) or give the bot its own queue (`duel_bots`) on a 1-thread worker, which also means adding it to `config/queue.yml` because Solid Queue cannot exclude a queue.

## Low

### L1. The season data step covers only season 1

- **Location:** AD-53 Costs ("computes season 1's values").
- **Evidence:** If a later season is published before the beta deploys, its editions get no ATQ or DEF.
- **Fix:** Say "every published season".

### L2. Practice still has a clock in code

- **Location:** AD-56 ("Practice: none").
- **Evidence:** `DuelSteps#schedule` gives practice `DuelClock::PRACTICE` (30 min) and enqueues a `DuelDeadlineJob` (`duel_steps.rb:96-101`).
- **Fix:** Name the change.

### L3. The 1-to-8 slot check must come after the deletion

- **Location:** AD-52.
- **Evidence:** Rows with slots 9 to 12 exist until the deletion, so a validated check added first fails.
- **Fix:** Add it `NOT VALID`, then validate it in a second migration after the deletion.

### L4. "Tribute" editions do not exist in the code yet

- **Location:** AD-53 ("a tribute ... edition has none").
- **Evidence:** No tribute concept exists in the code; the exotic-cards epic is parked.
- **Fix:** Say that today the rule is "no `review_count`".

### L5. Lock order for double-or-nothing and the new rows

- **Location:** AD-10 lock order and AD-67's double-or-nothing.
- **Evidence:** `AcceptChallenge` takes the duel row first (`accept_challenge.rb:13`), but AD-10 puts trade rows before the duel row.
- **Fix:** Say that the double-or-nothing accept locks the trade before the duel. Place `game_duel_seum` and `game_duel_notices` in the order.

### L6. `refused` becomes a version-1-only state

- **Location:** AD-54 state list; AD-67's silent refusal.
- **Evidence:** The silent refusal never writes `refused`, yet the state stays in the list.
- **Fix:** Note that it is version 1 only.

### L7. `LastUsedDeck` will return deleted decks

- **Location:** `queries/game/last_used_deck.rb:4`.
- **Evidence:** It reads `seat.deck_token`, which after the data step names deleted alpha decks.
- **Fix:** Callers must treat a missing deck as none, or game decks replace "last used" (`DuelSheet`, `_deck_radios`).

### L8. `RebuildGameDecks` on first render needs a stated trigger

- **Location:** AD-52 ("the deck list's first render after the beta deploy (through a POST, AD-11)").
- **Evidence:** A GET cannot write, and no screen does a connect-time POST today.
- **Fix:** Name the trigger (a Stimulus `connect` POST guarded by "no game deck yet"), or run the rebuild in the deploy data step for every player with no deck.

## Framework behaviour not confirmed locally

- **Action Cable `periodically` under Solid Cable 4.1.0 for the new 10 s and 30 s leases.** The behaviour already ships (`player_stream_channel.rb`, `duel_seat_channel.rb`), so it is assumed to hold. Not measured at the deferred-duel volume.
- **Solid Queue 1.7.2 holding scheduled jobs up to 48 h ahead (`DuelDeadlineJob`, `DuelReminderJob`)** across deploys and the hourly `clear_solid_queue_finished_jobs`. Scheduled jobs are not finished jobs, so they should survive; the sweep backs them up anyway.
- **No gem or framework feature exists for a rational column.** See M8.
