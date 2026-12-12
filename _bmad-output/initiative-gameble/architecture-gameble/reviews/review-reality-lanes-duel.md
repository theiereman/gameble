# Reality review: the lanes duel in the architecture spine

- **Date:** 2026-12-08
- **Reviewed:** the uncommitted diff of `architecture-gameble.md` that applies `change-lanes-duel/change-lanes-duel.md` (AD-52, AD-54, AD-55, AD-56, AD-57, AD-67, AD-68, AD-69, AD-70, AD-82, and the small edits in AD-10, AD-14, AD-71, AD-75, AD-80, the capability map and the Deferred list).
- **Lens:** does every statement about what exists today hold against the code and `db/schema.rb`, and would an existing reader break or leak under the version-3 design as described. Version-3 classes, tables and columns that do not exist yet are expected and are not findings.
- **Code read at:** `develop` 74529388b. Nothing was run: no test, no migration, no application.

## Verdict

The edited decisions are mostly true to the code: of about ninety checked names (operations, queries, jobs, events, columns, indexes, checks, failure codes), nearly all exist as described, and the lanes mechanics of AD-54 match the mockup's wear mode. Sixteen statements are false, stale or incomplete. One is a defect that exists in production code today and that the new rules carry over (a trade duel that lapses after its acceptance), and one is a gap in the switch (the bell lines of the duels it ends). The others are corrections to lists and costs.

| # | Severity | Decision | Subject |
|---|---|---|---|
| 1 | high | AD-67, AD-56, AD-82 | A trade duel that lapses after acceptance leaves its trade `duelled` and never closed |
| 2 | medium | AD-82, AD-69 | The switch does not say what happens to the notices of the duels it ends |
| 3 | medium | AD-54, AD-56, AD-69, AD-82 | Readers that break or go silent under version 3 and that no decision names |
| 4 | medium | AD-57, AD-54 | Reusing the score columns collides with two achievement metrics; all seven duel metrics are still the alpha's |
| 5 | medium | AD-57 | "Plus beau coup" and the wins at 1 life were never built on the record |
| 6 | medium | AD-82, AD-70 | Step 1 lists two things that no longer exist and omits three that do |
| 7 | medium | AD-52, AD-70, AD-82 | The 1 to 8 slot check already exists, not validated |
| 8 | medium | AD-52 | Three deck operations have no caller, and one of them passes the budget |
| 9 | low | AD-56, Deferred | The return rule "carried over from the shooting duel" is not what the code does |
| 10 | low | AD-54 | `AcceptChallenge` checks neither friendship nor `open_to_friends?` |
| 11 | low | AD-54 | `DuelShooting` cannot simply retire: the kept operations are built on it |
| 12 | low | AD-52 | "Nothing reads `game_deck_cards` raw" is false for the export |
| 13 | low | AD-52 | The list of places that hold the cost formula and the budget is short |
| 14 | low | AD-54, AD-82 | `accepted` has no older rows; stored margins have no reader |
| 15 | low | AD-57, AD-54 | "The seat's `cards_out` column" names a column AD-54 puts on the duel |
| 16 | low | AD-14, AD-67, AD-52 | Smaller inexact statements |

## Findings

### 1. A trade duel that lapses after its acceptance leaves its trade `duelled` and never closed (high)

- **Decision and sentence.** AD-67: "A refusal or a lapse leaves the trade open at its terms". AD-56 (new): "`LapseChallenge` ends a challenge not answered by its deadline, and a deferred duel whose first turn has no placement from either seat at the 48 hours (`lapsed`, no result, no reward, stakes released, AD-67)." AD-82 step 3: "`Game::EndSupersededDuel(token:)` for every version-2 duel not ended".
- **Evidence.** A trade duel is always deferred, and the 48 hours run from the challenge, so an acceptance at hour 47 leaves one hour for the first move.
  - `AcceptChallenge#stake_trade` sets the trade `duelled` when the duel starts (`app/domains/game/app/operations/game/accept_challenge.rb:31`).
  - `DuelClock#action` answers `:lapse` for an active deferred duel with no shot (`app/domains/game/app/models/game/duel_clock.rb:57`), and `DuelSteps#lapse` runs `end_challenge`, which releases the stakes and updates the duel only (`app/domains/game/app/operations/game/duel_steps.rb:29-35`, `:44`). Nothing touches the trade. `ReleaseStakes` sees a trade that is not `open` and releases the offer's reservation too (`release_stakes.rb:17`, `:23`).
  - No handler listens to `DuelChallengeLapsed` in the domain; the only subscribers are `PlayerStream` and `DuelPushNotice` in the web layer.
  - The trade then reads `:in_duel` for both players for ever: `TradesOf.state_of` answers `:in_duel` for a `duelled` trade with no `closed_at` (`app/domains/game/app/queries/game/trades_of.rb:82-83`), `TradeDuels` shows no duel for it because `lapsed` is not in `SHOWN_STATES` (`trade_duels.rb:4`, `:17`), and `Trade.due` only expires `open` trades (`app/domains/game/app/models/game/trade.rb:12-13`).
  - No test covers it: `test/domains/game/trade_duel_test.rb:125` covers the lapse before acceptance only, and `test/domains/game/deferred_duel_test.rb:52` the lapse after acceptance without a trade.
- **Why it matters here.** The sentence in AD-67 is true before the acceptance and false after it. AD-56 keeps the same lapse for version 3, so the lanes duel inherits it. `EndSupersededDuel` ends duels "not ended", so trades already stuck stay stuck after the switch.
- **Correction.** In AD-67, say what a lapse after acceptance does to the trade (closed `cancelled`, as the draw between players who are no longer friends does in `DuelPot#settle_trade`, `duel_pot.rb:27-31`, or reopened at its terms) and name the step that does it. In AD-82, add to the read-only counts before the switch the trades that are `duelled` with no `closed_at` and whose duel is not `active`, and say which step closes them.

### 2. The switch does not say what happens to the notices of the duels it ends (medium)

- **Decision and sentence.** AD-82 step 3: "`Game::EndSupersededDuel(token:)` for every version-2 duel not ended (a challenge becomes `lapsed`, a duel under way `cancelled`, with no result and no capsule, its seats `left`, its stakes released through `ReleaseStakes` ...)". AD-82 step 5 then drops "the notice kinds `your_shot` and `to_launch`".
- **Evidence.**
  - The precedent, `EndVersionOneDuel`, overrides `duel_published` with a version that publishes the event and does not call `DuelNotice.follow` (`app/domains/game/app/operations/game/end_version_one_duel.rb:32-35`). Version 1 had no deferred duel, so it had no notice to clean.
  - Version 2 has them: each deferred duel under way holds a `your_shot` or `reminder` line, each deferred challenge a `received` line (`app/domains/game/app/models/game/duel_notice.rb:35-43`).
  - The bell shows a notice whose kind is neither `finished` nor `lapsed` with no age limit (`app/domains/game/app/queries/game/bell_items.rb:15-18`).
- **Consequence.** An operation written as version 1's was leaves "your shot" lines in the bell for duels that no longer exist, for ever, and the narrowed kind check of step 5 fails its validation on those rows.
- **Correction.** In AD-82 step 3, state that `EndSupersededDuel` goes through `DuelNotice.follow` (a cancelled duel deletes both lines, a lapsed challenge leaves `lapsed` to its sender), and add to step 5 a count of `game_duel_notices` rows of kind `your_shot` or `to_launch` before the check is narrowed.

### 3. Readers that break or go silent under version 3 and that no decision names (medium)

- **Decision and sentence.** AD-54 costs: "`DuelRules::V2` is named directly about 60 times, tests included, and `DuelRules.for` has no caller: every one moves behind `DuelRules.for` or `DuelRules.current`, and `Duel#shooting?` gives way to the version". AD-56 costs name `DuelClock`, `DuelsDue` and `DuelDeadlines.settle`. AD-69 costs name the bell's union and the subscriber's map.
- **Evidence.** The counts are right (50 occurrences in 22 files of `app`, 14 in tests; `DuelRules.for` is called only by `test/domains/game/duel_rules_v2_test.rb:27-29`, whose last line asserts that `for(3)` raises). What the sentence hides is that the change is not a rename:
  - **`shooting?` means "version 2", and its negative means "version 1".** Eleven call sites. Read as they stand, a version-3 duel would: make a ban or an account deletion fail, because `LoseByRemoval` hands an active non-shooting duel to `EndVersionOneDuel`, which fails `:not_open_version_one` (`lose_by_removal.rb:33`), and the ban handler calls `.value!` (`handlers/game/handlers/player_banned.rb:8`) while `ReleasePlayer` steps on it (`release_player.rb:10`); never meet a deadline (`jobs/game/duel_deadlines.rb:5` returns); never be pushed to a seat (`app/jobs/duel_stream_job.rb:6` returns); be read by the version-1 view, which raises on a snapshot with no `stats` (`duel_view.rb:14`, `duel_card.rb:7`); open the version-1 screen (`app/controllers/duels_controller.rb:20-27`). The others: `note_duel_presence.rb:32`, `:38`, `duel_shooting.rb:22`, `:29`, `play_bot_shot.rb:30`, `bell_items.rb:56`. Each site becomes a three-way choice.
  - **Readers of `shooter`, which version 3 leaves null, that no decision names.** `DuelInProgress::BADGE_SQL`, the DUELS tab count (`queries/game/duel_in_progress.rb:23`), would count no deferred version-3 duel; `DeferredDuels.waiting?` (`deferred_duels.rb:16`) would put every one under "waiting for the other"; `TradeDuels.seen` (`trade_duels.rb:27-29`) reads `shooter`, both lives, `shot_days` and counts `DuelShot` rows for the trade screen; `PlayerStream#turn_notices` (`app/models/player_stream.rb:130`); `DuelPushNotice` (`app/models/duel_push_notice.rb:18-19`), where `seats.fetch(nil)` raises.
  - **Lists of versions.** `RecentDuels` takes versions 1 and 2 by name (`recent_duels.rb:10`), so a finished version-3 duel would be missing from the history of the Duels screen; `PendingChallenge` (`pending_challenge.rb:11`), `ExportOf.ongoing_duels` (`export_of.rb:201`) and `DuelsAgenda#live_duel_in_progress` (`app/models/duels_agenda.rb:35`) take version 2 only.
  - **`shot_days`.** Written by `ChallengeFriend#open_challenge` (`challenge_friend.rb:42`) and read by `DuelChallenge#shot_days` (`app/models/duel_challenge.rb:26`) and `TradeDuels`.
  - **An order of cards read by a view.** `DeckStats.of` takes the first three places of a deck as its front row (`app/models/deck_stats.rb:7`), and `app/frontend/lib/deck_stats.ts:36` does the same; AD-52 now says that "no rule, builder, view or duel reads an order of cards" and its costs name only the builder, the bot's deck and the editor's move controls.
- **`TradeDuels` matters twice.** It shows finished version-2 trade duels too (`SHOWN_STATES`), so it is also a reader that AD-82 step 5 must retire before `shot_days`, the lives, `shooter` and `game_duel_shots` leave.
- **Correction.** In AD-54's costs, replace "gives way to the version" by the list above, or say that every `shooting?` site is decided one by one and that `LoseByRemoval`, `DuelDeadlines.settle`, `DuelStreamJob` and `DuelView.for` are covered by a test with a version-3 duel. Name `DuelInProgress.badge`, `DeferredDuels.waiting?` and `TradeDuels` in AD-69 and AD-67, `RecentDuels` in AD-57, `DeckStats` in AD-52, and `TradeDuels` in AD-82 step 5.

### 4. Reusing the score columns collides with two achievement metrics, and all seven duel metrics are still the alpha's (medium)

- **Decision and sentence.** AD-54: "It reuses ... `challenger_score` and `opponent_score` (what each side's lanes have dealt ...)". AD-57: "Duel achievements read the same duels through `AchievementProgress` (AD-37), each key restated on version-3 duels or retired, keys unchanged" and, in its costs, "the achievements' metrics are rewritten on scores".
- **Evidence.** `app/domains/game/app/queries/game/duel_achievement_metrics.rb`:
  - `shutout_duels` counts a win whose own score is 10 and the other 0, for any rules version (`:47`). A lanes duel won 10 to 0 would count.
  - `margin_wins` counts a win with equal scores and no `forfeited_by`, for any rules version (`:48`). Version 2 never writes a score, so every version-2 win already satisfies it; a lanes duel won by absence or removal at equal scores would too.
  - `common_beats_legendary_rounds` and `distinct_stats_won` read `game_duel_rounds` (`:16-22`, `:37-41`, `:50`), which only version 1 fills.
  - `duels_finished`, `duels_won` and `distinct_duel_opponents` have no rules version in their filter (`:4-5`, `:10-14`), so they count alpha duels, where AD-57 says the record counts `rules_version >= 2`.
- **What holds.** None of this reaches a player today: `Achievements::OFFERED` leaves out every duel achievement (`app/domains/game/app/models/game/achievements.rb:102`), it did so already at v1.4.0, and the grant handler has no duel event. "None has been granted" is consistent with every released version.
- **Other readers of the stored scores**, which work under version 3 but should be decided: the bell shows the two scores of a finished live duel that is not version 2 (`bell_items.rb:56`, `app/helpers/bell_helper.rb:44-45`), and the export writes them for every version (`export_of.rb:224`, `app/models/player_export.rb:119`). No index names the score columns, and the only check is `game_duels_scores_check`, which AD-82 replaces. `smallint` holds a lanes score.
- **Draw orders.** No collision: the only check that names them is bound to version 1 (`game_duels_started_v1_check`, `db/schema.rb:719`), there is no index, and the only reader is `Duel#draw_order` (`duel.rb:24`), called by the version-1 rules alone (`duel_rules.rb:87`).
- **Correction.** In AD-57, say that no duel metric has been restated since the alpha, that each restated metric binds its rules version in SQL, and that the duel achievements stay out of `OFFERED` until they are. Replace "rewritten on scores" in the costs by "written": four of the seven read version-1 data.

### 5. "Plus beau coup" and the wins at 1 life were never built on the record (medium)

- **Decision and sentence.** AD-57: "Plus beau coup and the wins at 1 life are no longer shown." Costs: "the profile's two lines and the achievements' metrics are rewritten on scores".
- **Evidence.** `Game::DuelRecord` returns wins, losses and draws, and the head-to-head, nothing else (`app/domains/game/app/queries/game/duel_record.rb:3`, `:14-24`). The public profile shows those three figures (`app/views/public_profiles/_stats.html.erb:24-30`), the Duels screen the same (`app/views/duels/_record.html.erb`). No query reads the lowest chance among a player's hits or a win with 1 life left. The only "Plus beau coup" in the code is the best shot of one duel on its result screen (`app/models/duel_board.rb:61`, `app/views/duels/_result_thread.html.erb:13`, locale key `duels.shooting.result.best`).
- **Correction.** Say that the two feats of the shooting duel were not built, so nothing is removed, and that the two lanes feats are new lines and a new query. The cost is an addition, not a rewrite.

### 6. Step 1 of AD-82 lists two things that no longer exist and omits three that do (medium)

- **Decision and sentence.** AD-82 step 1: "Contract what the alpha left ...: `game_duel_stats`, `game_duels.practice`, `bot_archetype` and `forfeited_by`, the old seat indexes, the `duel_stats` feed kind with its checks and index, and the job classes kept as no-ops. A column leaves only once no deployed code reads it (`forfeited_by` is still read by the version-1 result screen and one achievement metric) ... Version-1 finished duels stay readable: `game_duel_rounds`, their draw orders, scores and margins stay." AD-70, amended: "steps 1 to 3 ran with release 1.4.5".
- **True.** `game_duels_version_2_check` names `practice`, `bot_archetype` and `forfeited_by` (`db/schema.rb:720`), so it must be replaced before any of the three is dropped. `forfeited_by` is read by the version-1 result screen (`app/models/duel_screen.rb:50-54`, `app/views/duels/_result.html.erb:19`) and by `margin_wins` (`duel_achievement_metrics.rb:48`), and by nothing else. No code reads the `practice` column (`Duel#practice?` and the `practice` scope read `mode`, `duel.rb:12`, `:18`) or `bot_archetype`. `game_duel_stats` has no model and no reader. The list matches ticket 9 of `epic-duel-beta-rewards-record-and-release/tickets.toml`.
- **Stale.**
  - "The old seat indexes" are gone: `index_game_duel_seats_on_seated_player_id` and `index_game_duel_seats_on_invited_player_id` were removed by `db/migrate/20261202140000_remove_legacy_seated_seat_index.rb` and `20261203020000_drop_all_modes_invited_seat_index.rb`. The six indexes left on `game_duel_seats` are all in use (`db/schema.rb:567-572`).
  - "The job classes kept as no-ops" do not exist: `PracticeBotJob` and `ComputeDuelStatsJob` were deleted outright in 5b43e1667, and the tree of v1.4.5 holds neither. Step 3 of AD-70 did not run as written in that part.
- **Omitted.**
  - `game_feature_flags` (`db/schema.rb:735-741`): no model and no code reads it since 57da342f8.
  - `game_feed_entries.moves` (`db/schema.rb:762`): no code reads it, and only `game_feed_entries_duel_stats_check` names it (`:776`). `game_feed_entries_set_check` and `game_feed_entries_kind_check` name the `duel_stats` kind as well (`:779`, `:782`).
  - Whether `duel_stats` feed rows were deleted, as step 2 of AD-70 says: no task and no migration in the repository does it (`app/domains/game/lib/tasks/game.rake` has `replace_alpha_decks` and `end_version_one_duels` only), and the feed still filters the kind out when it reads (`queries/game/feed_entries.rb:54`). If rows remain, the narrowed kind check fails.
- **A tension the step leaves open.** It drops `forfeited_by` and keeps version-1 duels readable. The version-1 result screen needs the column to tell a forfeit from a win on margins (`duel_screen.rb:54`): without it a forfeited duel with equal scores reads "decided on margin".
- **Version-1 history, column by column.** `game_duel_rounds` is needed (`Duel#rules`, the export, two metrics). The draw orders are read by `DuelRules#hand` and named by `game_duels_started_v1_check`. The stored scores are read by the bell, the export and two metrics. The stored margins (`challenger_margin`, `opponent_margin`) are read by nothing: the result screen takes its margins from the rounds (`duel_rules.rb:114-117`, `version_one_duel_view.rb:40`). They may stay, but version-1 history does not need them.
- **Correction.** Remove the seat indexes and the no-op job classes from step 1 and from ticket 9. Add `game_feature_flags`, `game_feed_entries.moves`, and a read-only count of `duel_stats` feed rows with the operation that deletes them. Say what the version-1 result screen shows once `forfeited_by` is gone, or keep the column. Amend AD-70's line: the job classes were removed, not kept, and the slot check was not validated (finding 7).

### 7. The 1 to 8 slot check already exists, not validated (medium)

- **Decision and sentence.** AD-52 costs: "the slot check, still 1 to 12 in the schema, becomes 1 to 8 (AD-82)". AD-82 step 2: "every check added `NOT VALID` and validated in a second one: ... the deck slot check 1 to 8 (AD-52)". AD-70, amended: "steps 1 to 3 ran with release 1.4.5", step 3 ending "then the checks validated".
- **Evidence.** `game_deck_cards` carries two checks: `game_deck_cards_slot_check`, 1 to 12, valid (`db/schema.rb:497`), and `game_deck_cards_eight_slots_check`, 1 to 8, added `NOT VALID` by `db/migrate/20261202130001_add_eight_slot_check_to_game_deck_cards.rb` and never validated (`db/schema.rb:500`, the only `validate: false` of the schema).
- **Correction.** AD-82 step 2 validates `game_deck_cards_eight_slots_check` and then drops `game_deck_cards_slot_check`; it adds nothing. AD-52's cost reads "the 1 to 8 check, added but not validated, is validated and the 1 to 12 check dropped". AD-70's line says that this validation is the part of step 3 that did not run.

### 8. Three deck operations have no caller, and one of them passes the budget (medium)

- **Decision and sentence.** AD-52: "The editor's changes are operations under the player's bank lock, each publishing one event: `SaveDeck(name:, places:, token:)` ...; `CreateDeck(recipe: or copy:)`, `AddCardToDeck`, `RemoveCardFromDeck` and `DeleteDeck`." And: "whether it is over budget, which only a change of price can cause, since no save passes the budget". And: "A deck started from a recipe (`CreateDeck`) calls the same builder".
- **Evidence.** The web layer calls `SaveDeck` and `DeleteDeck` only (`app/controllers/decks_controller.rb:32`, `:50`). `CreateDeck`, `AddCardToDeck` and `RemoveCardFromDeck` exist in the domain and nothing in `app/` calls them; a new deck opens an empty editor (`decks_controller.rb:9-15`) and is created by `SaveDeck` with no token. `AddCardToDeck` checks ownership, ATQ, the game and the room, and no budget (`app/domains/game/app/operations/game/add_card_to_deck.rb:15-22`).
- **Consequence.** The sentence "only a change of price can cause" is true only because `AddCardToDeck` is unreachable. Wired as AD-52 presents it, it stores a deck over budget.
- **Correction.** Say that the editor writes through `SaveDeck` and `DeleteDeck`, and either let the three unused operations leave with the shooting play (with `DeckCardAdded`, `DeckCardRemoved` and the three events the decision already names) or give `AddCardToDeck` the budget check. `DeckBuilder` then runs when game decks are created and in the rebuild, and no screen starts a deck from a recipe.

### 9. The return rule "carried over from the shooting duel" is not what the code does (low)

- **Decision and sentence.** AD-56: "If it returns in time, the turn's deadline becomes its return plus 45 s, once per seat and turn (`game_duel_seats.clock_restarted_turn`); after that only the stored deadline counts `[ASSUMPTION]`." Deferred list: "The return rule of a seat whose lease lapsed (45 s more, once per seat and turn) is carried over from the shooting duel".
- **Evidence.** `DuelClock#deadline_on_return` (`app/domains/game/app/models/game/duel_clock.rb:40-44`), called by `NoteDuelPresence#restart_or_resume_shot` (`note_duel_presence.rb:37-47`). On the first return of a move, the deadline becomes the later of the stored deadline and the return plus the shot time. On every later return in the same move, it becomes the return plus the time that was left when the seat went: the clock is paused during each further absence, it does not fall back to the stored deadline. The mark is one column on the duel (`game_duels.clock_restarted_move`, `db/schema.rb:712`), since one seat moves at a time.
- **Correction.** State which of the two rules version 3 takes: the code's (the later of the two on the first return, then a paused clock) or the text's (45 s once, then the stored deadline). They differ for a seat that drops twice in one turn.

### 10. `AcceptChallenge` checks neither friendship nor `open_to_friends?` (low)

- **Decision and sentence.** AD-54: "`ChallengeFriend`, `ChallengeFromTrade` and `AcceptChallenge` check friendship and `open_to_friends?` (AD-13)."
- **Evidence.** `ChallengeFriend#befriended` does (`challenge_friend.rb:23-25`), and `ChallengeFromTrade` calls it (`challenge_from_trade.rb:16`). `AcceptChallenge` checks the state, the invited seat, `move_number`, the deadline, the deck and, for a trade, the tie and the trade's revision (`accept_challenge.rb:10-17`, `duel_challenging.rb:7-12`). The rule holds by another road: unfriending and going private end the open challenges through `EndChallengesOf` (`remove_friend.rb:10`, `handlers/game/handlers/visibility_changed.rb:9`), and a ban through `LoseByRemoval`.
- **Correction.** Say that the two sending operations check it and that a challenge cannot outlive the friendship, since `EndChallengesOf` ends it; or add the check to `AcceptChallenge`.

### 11. `DuelShooting` cannot simply retire: the kept operations are built on it (low)

- **Decision and sentence.** AD-54 costs: "`Shoot`, `PassTurn`, `PassOverdueTurn`, `PlayBotShot`, `SeeDuelShots`, `RemindDuelShot`, `DuelShooting`, `Game::DuelShotPlayed` and the version-2 planner retire in AD-82's order". AD-82 step 4: "one mechanical story".
- **Evidence.** `DuelShooting` (`app/domains/game/app/operations/game/duel_shooting.rb`) holds the finishing step (`conclude`, `:51-63`: capsule, stakes, seats, `DuelFinished`), the snapshot (`:17-19`), and the enqueuing of the deadline, reminder and bot jobs (`:112-131`). It is included by `DuelChallenging` (`duel_challenging.rb:3`), so by `ChallengeFriend`, `ChallengeFromTrade`, `AcceptChallenge` and `RefuseChallenge`, and directly by `LoseByRemoval`, `ForfeitByAbsence` and `StartPracticeDuel`. `DuelsDue` and `DuelDeadlines` read its `BOT_ROLE` (`duels_due.rb:13`, `duel_deadlines.rb:23`).
- **Also missing from the list:** `Game::DuelShotReminded`, `DuelSeumGauges`, `SeumGauges`, `DuelSeum`, and the web layer's `DuelBoard`, `DuelLifeChart`, `duel_shots`, `duel_passes` and `duel_seens` controllers.
- **Correction.** Say that the finishing step, the snapshot and the job enqueuing move out of `DuelShooting` when the version-3 operations are built, and that what retires in step 4 is what is left.

### 12. "Nothing reads `game_deck_cards` raw" is false for the export (low)

- **Decision and sentence.** AD-52: "The deck list, the editor, the Deck tag, the challenge sheets, practice and the freeze read these two; nothing reads `game_deck_cards` raw."
- **Evidence.** `ExportOf.decks` plucks the stored rows by slot (`app/domains/game/app/queries/game/export_of.rb:188-191`), so the export lists an edition the player no longer owns where every screen shows its stand-in or an empty place. `Game::DeckSlots` reads the rows raw too and has no caller (`queries/game/deck_slots.rb`); `DeckCard.of_player` has none either (`models/game/deck_card.rb:7`).
- **Correction.** Add the export as the one reader of the stored rows, or move it to `EffectiveDeck`; let `DeckSlots` and `DeckCard.of_player` leave.

### 13. The list of places that hold the cost formula and the budget is short (low)

- **Decision and sentence.** AD-52 costs: "`DeckBuilder::BUDGET`, the two `Candidate#cost`, the challenge view's sum and the "90" of the views and locale strings give way to the one function".
- **Evidence.** True as far as it goes: `deck_builder.rb:5`, `:15`, `bot_deck.rb:6`, `challenge_view.rb:15`. Also: `BotDeck.pick` reads `DuelRules::V2::BUDGET` directly (`bot_deck.rb:20`); `EffectiveDeck` and `SaveDeck` read `DeckBuilder::BUDGET` (`effective_deck.rb:22`, `save_deck.rb:48`); six sites in four view and helper files read `Game::DeckBuilder::BUDGET` (`app/views/duels/_challenge_sent.html.erb:15`, `_challenge_decks.html.erb:8`, `_deck_row.html.erb:7-8`, `app/helpers/deck_editor_helper.rb:14`, `:19`); the browser sums ATQ and DEF once, for the average card (`app/frontend/lib/deck_stats.ts:59`); the literal 90 is in two locale keys of each file (`config/locales/en.yml:1994`, `:2547`, `config/locales/fr.yml:4957`, `:5825`).
- **Correction.** Name `deck_stats.ts` and the two locale keys, since the first is the one sum the server does not render.

### 14. `accepted` has no older rows, and the stored margins have no reader (low)

- **Decision and sentence.** AD-54: "(`accepted` and `refused` stay in the state check for older rows; no version-3 duel takes them)". AD-82 step 1: "their draw orders, scores and margins stay".
- **Evidence.** No operation writes `accepted`. The one that did (7044bf532, 2026-12-02) was replaced the next day (bc923fd08), and v1.4.5 is the first release that holds either commit, so no released code ever wrote the state. It is still carried by the state check, `game_duels_ended_check`, the predicate of `index_game_duels_on_open_move_deadline_at` (`db/schema.rb:713`, `:716`, `:732`) and eight code sites (`duel_clock.rb:3`, `duels_due.rb:4`, `deferred_duels.rb:3`, `duel_in_progress.rb:22`, `challenge_view.rb:5`, `lose_by_removal.rb:14`, `:31`, and `pending_challenge.rb:3` through `CHALLENGE_STATES`). The margins: finding 6.
- **Correction.** Say that `refused` stays for version-1 rows and that `accepted` stays only because nothing removes it, or add it to a contraction.

### 15. "The seat's `cards_out` column" names a column AD-54 puts on the duel (low)

- **Decision and sentence.** AD-57: "a win with none of the player's cards out reads the seat's `cards_out` column". AD-54: "`challenger_cards_out` and `opponent_cards_out` (smallint, not null, default 0)" on `game_duels`.
- **Evidence.** `game_duel_seats` has no such column today and AD-54 adds none to it (`db/schema.rb:553-578`).
- **Correction.** "reads the `cards_out` column of the player's side on the duel".

### 16. Smaller inexact statements (low)

- **AD-14**, the sentence edited for `LoseByRemoval`: "an open challenge to or from them ends through `LapseChallenge`". Going private runs `EndChallengesOf` (`handlers/game/handlers/visibility_changed.rb:9`), which ends each challenge as a lapse does; `LapseChallenge` is the deadline's operation.
- **AD-67**: "Settled stakes feed `RefreshAltSignals` as one-way transfers `[ASSUMPTION]`". No alt signal reads a stake or a duel (`app/domains/game/app/queries/game/market/alt_signals/` holds seven signals, none on duels). The decision says it was brought in line with the code; this clause is still unbuilt.
- **AD-67**: "Every end before the start (cancel, ..., a tie, a deletion) runs one step, `ReleaseStakes`". Nothing ends a challenge when two accounts become tied: `AcceptChallenge` fails `:stake_unavailable` and the challenge lapses at its deadline, which is when the stakes are released.
- **AD-52**: "`Game::CreateGameDecks` creates the three once per player, in a `CreateGameDecksJob` that the `GameDecks` handler enqueues after an event that raises holdings". The `PlayerRegistered` handler also calls it directly (`handlers/game/handlers/player_registered.rb:9`), and the five events of the handler do not include a duel's pot (`handlers/game/handlers/game_decks.rb:5-11`).
- **AD-54**: "Each locks as AD-10 says, checks the state, raises `move_number` and publishes one event". A silent refusal raises no `move_number` (`refuse_challenge.rb:19-22`), as AD-55 says two decisions later; `EndTradeChallenge` is missing from the list of moves and is named in AD-67.

## Mechanics of AD-54 against the mockup (wear mode)

Read from the `text/x-dc` class of `forge-duel-lanes/mockup/Main.dc.html`. No difference in the rules.

| Rule in AD-54 | Mockup | Result |
|---|---|---|
| 3 lanes, 4 turns, hand of 4, deck of 8, DEF doubled | `TURNS = 4`, `WEAR_MUL = 2`, `DECK_SIZE = 8` (lines 358-363); `def: def * mul` in `catalogue()` | same |
| Turn budgets 23, 23, 24, 24; deck 95; price 1, 2, 4, 5, 6 | `rules()` line 447; `cost: atq + price[def - 1]` | same |
| At most 2 cards a turn, 3 a side in a lane, within the budget | `place()` lines 823-833: `mineCount(lane) >= 3`, `pend.length >= need()`, `affordable(id)` | same |
| A card joins its lane behind the cards there, position 1 before position 2 | `commit()` pushes `pend` in order (line 606) | same |
| Lanes counted on the board as revealed, before any wear of the turn | `commit()` calls `strike(board(false))`, then `wearOf(r)`; `applyWear` runs later | same |
| A side scores max(0, its ATQ less the facing DEF), over cards still in | `strike()` lines 574-575; `board()` sums live cards with `defOf` | same |
| Its cards lose min(the facing ATQ, their DEF) | `blockedM`, `blockedT` (line 576) | same |
| Shared one point at a time from the card nearest the centre, a card at 0 skipped | `spread()` lines 544-548, a round robin from index 0; index 0 is the first placed and the nearest the centre (`pos()`, lines 648-649) | same |
| A card at 0 DEF leaves its lane and frees its place | `record()` filters each lane to its live cards (line 622); the lane cap counts what is left | same |
| The hand is the first 4 cards of the order not yet placed, refilled after each reveal | `newGame()` deals `deck.slice(0, 4)`, `deal()` refills from the queue (lines 627-634) | same result |
| After turn 4 the higher score wins, equal scores are a draw | `record()` line 618: `win: lead > 0 ? true : lead < 0 ? false : null`, "aux points" | same |
| The bot plans on the board before the turn | `botPlan()` uses `board(false)` and its own hand (lines 582-602) | same; its look ahead does not count wear yet, as decision 19 says |

One nuance. In the mockup a turn may be revealed empty when no card of the hand fits the budget (`ready()`, lines 535-539). AD-54 lets a player never submit an empty turn. With ATQ at most 10 and DEF at most 5 (`db/schema.rb:224-225`) a card costs at most 16, under every turn budget, so the mockup's case cannot occur under version 3's values and a legal placement always exists. It would occur under a later version whose dearest card costs more than a turn's budget: `PlaceCards` would then have no legal move to accept and the seat would take an empty turn it did not choose. Worth one sentence in AD-54, since a tuning is a new version.

## Verified true

Checked against the code and the schema and found as described:

- **Operations.** `SaveDeck` (signature and the five failure codes `:over_budget`, `:game_already_in_deck`, `:card_not_owned`, `:not_yet_ranked`, `:too_many_decks`), `CreateDeck`, `DeleteDeck`, `CreateGameDecks`, `ReplaceAlphaDecks`, `ChallengeFriend(friend_token:, days:, deck_token:)` with no stake, `ChallengeFromTrade` (`:open_request`, `:duel_played`, `:stake_unavailable`), `AcceptChallenge` (`:trade_changed`, `:stake_unavailable`, the trade row locked before the duel, the trade set `duelled`), `CancelChallenge`, `RefuseChallenge` (seat `left`, or the trade handed back as `cancelled`), `LapseChallenge`, `EndChallengesOf`, `EndTradeChallenge`, `LoseByRemoval` (run by the ban handler and by `ReleasePlayer`), `ForfeitByAbsence`, `StartPracticeDuel`, `NoteDuelPresence`, `SeeDuelShots`, `RemindDuelShot`, `ReleaseStakes`, `EndVersionOneDuel`; `:in_duel` from `AcceptTrade` and `CounterTrade`.
- **Absent, as the decisions say.** `LaunchDuel`, `WithdrawChallenge`, `SwapDeckCard`, `MoveDeckCard`, `RenameDeck`, `EndDuelsOfRemovedPlayer`, `ForfeitDuel`; no publisher of `DeckCardMoved`, `DeckCardSwapped` or `DeckRenamed`; no writer of the `accepted` state; no stake outside `ChallengeFromTrade`; no feature flag read by the code.
- **Models and queries.** `FrozenDeck.for(player, deck_token:)` failing `:deck_incomplete`, `EffectiveDeck.for(deck, candidates)`, `DeckBuilder` and `DeckBuilder.fieldable?`, `BotDeck`, `PlayerDecks.listing`, `DeckTags`, `DecksHolding`, `DuelsDue`, `DuelRecord` (`rules_version >= 2`, practice left out), `DuelBalance` (per version, practice apart, staked share, capsules per pair), `DuelNotice.follow`, `DuelView.for`, `DuelPlanner`, `PracticeBot`, `Duel#draw_order`, `DuelRules.for`.
- **Snapshots and decks.** A snapshot holds `card_season_id`, `attack` and `defence` (`duel_shooting.rb:17-19`); a seat stores its deck's token; game decks store their eight card rows (`deck_steps.rb:94-98`); the first write to a game deck sets `edited_at`.
- **Jobs and configuration.** `CreateGameDecksJob` and the `GameDecks` handler, `DuelBotJob` on `duel_bots`, `DuelDeadlineJob`, `DuelReminderJob` and `DuelStreamJob` on `duels`, `DuelDeadlines.settle`, `SweepDuelDeadlinesJob` every 10 s in both blocks of `config/recurring.yml`, the two queues on the default worker in `config/queue.yml`, `DuelSeatChannel` with a heartbeat of 2 s and a lease of 5 s.
- **Clock.** 60 s to accept, 48 hours for a deferred start, 30 s a live shot and 3 s of staging, 60 s of absence, 2 hours for the reminder, 2 s of job delay, the bot 1 s after its turn opens.
- **Schema.** `game_duels_scores_check` caps each score and their sum at 10 for every version; `game_duels_version_1_check` names the lives, `shooter`, `ending` and `shot_days`; `game_duels_version_2_check` names those and `practice`, `bot_archetype`, `forfeited_by`; `clock_restarted_move`, `seum_ready` and `seen_move_number` are named by no check; `game_player_states.game_decks_created_at`; `game_duel_stakes.reserved_at`; the unique index on player and `duel_day`; `game_duel_notices_kind_v2_check` with the six kinds; ATQ 1 to 10 and DEF 1 to 5.
- **Capsule and settlement.** No capsule for practice, a draw or a removal, one a UTC day (`duel_capsule.rb:9-17`); a draw releases both sides or reopens the trade while the two are friends (`duel_pot.rb:15-16`, `:27-28`); `DuelFinished` is among the wanted-refresh events.
- **Counts.** `DuelRules::V2` named 64 times, tests included; v1.4.5 tagged on 2026-12-04; ticket 9 of the duel beta epic lists what AD-82 step 1 lists.
