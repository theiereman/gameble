# Rubric review: the lanes duel in the architecture spine

- **Date:** 2026-12-08
- **Reviewed:** `architecture-gameble.md` as it stands in the working tree (uncommitted diff against `74529388b`), against `change-lanes-duel/change-lanes-duel.md` (approved 2026-12-08).
- **Scope:** AD-52, AD-54, AD-55, AD-56, AD-57, AD-67, AD-68 (retired), AD-69, AD-70, AD-82 (new); the small edits in AD-10, AD-14, AD-71, AD-75, AD-80; the front matter, the capability map and the Deferred list.
- **Checked against the code:** `app/domains/game/app/`, `db/schema.rb`, `db/migrate/`, `config/queue.yml`, `config/recurring.yml`, and the updated `spec-gameble/duel-rules.md` and `achievements.md`. Nothing was run.

## Verdict

The spine applies the change proposal faithfully and at the right altitude: every Section 4.2 edit is there, the data model answers each gap of Section 2, and the tables, columns, checks, operations, events and failure codes a builder must share are named. It is not ready to slice without six corrections, none of them structural:

| # | Severity | Finding | Where |
|---|---|---|---|
| F1 | High | One duel achievement has lost its data source, and the window and backfill of the counting achievements contradict the spec and AD-37's deploy backfill | AD-57, AD-54 |
| F2 | High | Nothing says when `DuelRules.current` becomes 3 on `develop`, and "no release is cut" contradicts the release of step 1 | AD-54, AD-82 |
| F3 | High | What the view gives for a revealed turn is too thin for the reveal, the journal and the deferred replay to agree; the engine's check of one seat's placement has no name | AD-54 |
| F4 | Medium | The absence rules are stated twice with different wording and leave two cases open | AD-54, AD-56, Deferred |
| F5 | Medium | AD-27 and AD-53 still contradict approved decisions 12, 13 and 21 | AD-27, AD-53, map |
| F6 | Medium | A blanket sentence makes three non-publishing steps publish; the switch's operations name no event and leave the old notice rows | AD-54, AD-82, AD-69 |
| F7 | Low | Convention slips: two edited decisions without an amended line, a stale "1.5", two items of step 1 already gone | AD-14, AD-71, AD-64, AD-82 |
| F8 | Low | Rule values written in three places of the spine and again in the spec | AD-52, AD-54, Deferred |

## 1. Coverage of the change proposal: partial

### Section 4.2, edit by edit

| Edit asked | Verdict | Evidence |
|---|---|---|
| AD-54 amended: version 3, a move is a seat's placement of a turn, pure engine `DuelRules::V3`, nothing rolled, draw order drawn and stored by the server, `DuelView` the only way out and "ready" only, version 2 readable through its own view, `DuelRules.for(version)` the single entry | Pass | AD-54 rule bullets 3 to 6 and 9; costs line names the 60 direct uses of `DuelRules::V2` (61 counted in `app`, `test`, `lib`). |
| A new table for placements, unique on duel, turn and seat; checks bound to `rules_version = 3`; scores not capped at 10; staleness key the turn and the seat | Pass, with one reasoned deviation | `game_duel_placements` is one row per card, unique on (duel, turn, role, position) and on (duel, role, card index); position 1 always exists, so the first key does what the proposal asks. The checks bound to version 3 are the two on `game_duels`; the placement table's own bounds are unconditional ("The table's bounds are version 3's"), which is stated. Scores: AD-82 step 2. Staleness: "`move_number` ... never refuses a placement, whose key is the turn and the seat". |
| AD-52 amended: one cost function per rules version, read by the builder, the bot's deck, the challenge view and the editor; the budget too; order means nothing; budget checked at the freeze | Pass | `Game::DuelRules.for(version).cost(attack, defence)`, `.deck_budget`, `DuelRules.current`; "A slot is the card's place on the editor's sheet and nothing else"; `FrozenDeck.for` fails `:deck_over_budget`. |
| AD-56 amended: one deadline per turn for both seats; at the deadline a placement is whatever is committed; the disconnection rule stands | Pass | AD-56 bullets 1 to 4. |
| AD-57 amended: capsule stands; two feats; back-office and export read placements; deck shapes from the snapshots, no table | Pass, see F1 for the achievements | `Game::DuelDeckShapes.call(rules_version)`; "No table, column or job stores a shape". |
| AD-68 retired; gauges deleted at the switch; `game_duel_seum` leaves in the contract release | Pass | `[RETIRED]` tag, Retired line, `Game::RetireSeum` in AD-82 step 3, the table in step 5. |
| AD-69 amended: "your turn" to each seat until it has placed | Pass | Notice kind `your_turn`, deleted in the placing transaction, given to both seats by the reveal. |
| A new decision for the release order, beside AD-70 | Pass | AD-82, five steps in the order asked. "Marks stored decks over budget" became "reports ... Nothing stores that mark", which still satisfies decision 7. |
| Capability table: CAP-54 leaves, the new capability maps to AD-57 | Pass | CAP-54 is in neither the front matter nor the map; CAP-59 is in both, its row cites AD-52, AD-54, AD-57. |

### Section 6 decisions that touch architecture

| Decision | Verdict | Evidence or gap |
|---|---|---|
| 1 Build start | Pass | AD-82: "The build itself starts only once players have tried the mockup and the author locks the mode"; AD-54 repeats it. |
| 2 One switch | Partial (F2) | No flag is built, but "no release is cut until the lanes duel plays live, deferred and against the bot" is weaker than "until the four epics are done" (epic 60's record, measures and achievements are not "plays"), and it contradicts step 1, "a release of its own". |
| 3 Open shooting duels | Pass | `Game::EndSupersededDuel(token:)`: `lapsed` or `cancelled`, no result, no capsule, seats `left`, `ReleaseStakes`; date announced ahead. Checked against `game_duels_version_2_check` and `game_duels_started_v2_check`: both accept the two end states. |
| 4 The record | Pass | `rules_version >= 2` for wins, losses, draws and head-to-head; the two feats over wins ended `points` under `rules_version >= 3`. |
| 5 The three achievements | Partial (F1) | The three metrics are named; the "ended on points" limit the spec assumes is not, and a fourth achievement is orphaned. |
| 6 Seum deleted | Pass | `Game::RetireSeum`; the announcement line. |
| 7 Decks over 95 | Pass | Kept, marked by `PlayerDecks.listing`, refused by `FrozenDeck.for`; counted in production before the switch. |
| 8 Game decks | Pass | `stars` offensive, `balanced`, `cults` defensive, at 95 from cards costing 9 to 15; `Game::RebuildGameDecks(player:)`. Whether a rebuilt deck keeps its stored name is not said (the decision's title covers names); a line would settle it. |
| 9 Live clock | Pass | 45 s for both seats, reveal at 0 with what is committed, second empty turn in a row, 60 s disconnected. |
| 10 Deferred duel | Partial (F4) | The decision says "a second one loses"; the spine reads it as "in a row" for both modes ("In a deferred duel that is the whole rule"). Probably what is meant, but it is an interpretation and the engine holds one value for both modes. "Cancelled" in the decision is the state `lapsed` in the spine, as the code already does. |
| 11 Opponent's hand | Pass | "both hands face up"; "never gives either draw order, a pile beyond its count". |
| 15 Deck shapes, no table | Pass | AD-57. |
| 17 Release 1.5.0 before squads | Pass, one leftover (F7) | AD-82, AD-80's amended line, the map row. AD-64 still names "the 1.5 deploy" for the titles data step. |
| 18 Contract releases | Pass | Steps 1 and 5; "three releases". |
| 19 Practice bot | Pass | `DuelPlanner` reads `DuelView.for` the bot's seat, "with a look ahead that counts wear". |
| 20 Cost on a face | Pass | The view gives each hand card's cost; the editor's costs are rendered by the server. |
| 21 Drift from the code | Partial (F5) | Stakes through trades, the 30-second shot and the missing operations are corrected. "ATQ and DEF on duel screens only" is not: AD-53 and the CAP-39 map row are untouched. |

Decisions 12 and 13 are not on the list above, but the spine contradicts them (F5).

### "What the data model cannot hold today"

| Gap | Answer in the spine | Verdict |
|---|---|---|
| `game_duel_shots` cannot hold two secret submissions | `game_duel_placements` (`duel_id`, `turn`, `role`, `position`, `card_index`, `lane`, `created_at`), board and wear replayed | Pass |
| `move_number` is both turn guard and staleness key | `game_duels.turn`; unique (duel, turn, role, position); "ready" in the view | Pass |
| `game_duels_scores_check` caps scores at 10 | A new check: cap of 10 for version 1 only, 0 or more for all; the old one dropped after | Pass. The columns are `smallint`, wide enough. |
| The hand is the stored order, and a seat sees its queue | `challenger_draw_order` and `opponent_draw_order` reused, holding snapshot indexes drawn with `SecureRandom`; the view never gives them | Pass. The columns exist (`bigint[]`), and `Duel#draw_order` reads them. |
| A deck is checked only when saved | `FrozenDeck.for` fails `:deck_over_budget`; `PlayerDecks.listing` computes the mark | Pass |
| No feature flag | One switch, `DuelRules.current` | Pass as a decision, see F2 for the missing moment |

## 2. Divergence points for the stories of epics 57 to 60: partial

What each story finds, and what it does not.

**Epic 57**

- 57.1 engine: finds `DuelRules::V3`, `start`, `reveal(state, challenger:, opponent:)`, the values, the order of evaluation. **Missing (F3):** the function that checks one seat's placement against the board before the other seat has placed. `PlaceCards` must refuse `:lane_full`, `:card_not_in_hand`, `:over_turn_budget` on the first placement of a turn, when `reveal` cannot run. Name it (for example `V3.check(state, role, cards)` returning the code) and say the six failure codes are the engine's.
- 57.2 storage: finds every column, key and check by name. Nothing missing.
- 57.3 cost function: finds `cost`, `deck_budget`, `DuelRules.current`. **Missing (F2):** the story that turns `current` to 3. AD-54 says "3 once AD-82's switch has run", but `current` is code, and 57.4 ("within 95"), 57.5 and 57.6 cannot be built or tested while it is 2. Also missing: an accessor name for the turn budgets, which 57.4's first-turn line, the view and the engine all read.
- 57.4 editor, 57.5 freeze check: found. One thin spot: which code `FrozenDeck.for(player)` returns with no chosen deck when every complete deck is over budget (practice calls it that way).
- 57.6 game decks: finds `RebuildGameDecks(player:)`, shared with 60.5's task. Good.

**Epic 58**

- 58.1 placement: finds `PlaceCards(player:, token:, turn:, cards:)`, the three events, the six codes, the repeat rule, `DuelStreamJob`. Thin: the repeat rule and "requires ... a seat with no row for it" are in the same bullet; say the repeat check comes first and also answers after the reveal, or a network retry of the placement that completed the turn gets `:turn_over`.
- 58.2 board, 58.4 reveal, 58.5 journal, 59.2 deferred replay: **Missing (F3).** The view gives "the journal (per revealed turn: the cards each side placed and the points each side scored)". The reveal needs, per lane, what each side dealt and, per card, what it lost and whether it went out; the deferred replay needs the same for every turn after `seen_turn`, which can be more than one when a seat was absent. Without it, 58.4 recomputes strikes and wear in TypeScript, which AD-54 forbids ("that preview decides nothing"), or diffs two views, and 59.2 does something else. Fix the turn entry once: both placements (card index, lane, position), points per lane and side, wear per card, cards out. The reveal, the journal and the replay then read one shape.
- 58.2 also lacks the name of the file through which the engine's cases reach Vitest ("cases exported from the engine's tests"): 57.1 writes it, 58.2 reads it.
- 58.7 clock: finds the times, `RevealOverdueTurn`, `ForfeitByAbsence`, `clock_restarted_turn`. **Missing:** the operation that moves the deadline when an absent seat returns (today `NoteDuelPresence` does it and publishes `Game::DuelPresenceChanged`, which `DuelStream` hears; the spine calls it "a housekeeping write" and names neither the event nor `game_duel_seats.away_noted`). And F4.
- 58.8 bot: found.

**Epic 59:** found (`turn_days`, `LapseChallenge` at 48 hours, `SeeDuelTurns`, `seen_turn`, the notice kinds, `RemindDuelTurn`, `DuelTurnReminded`, the tab count), except the replay shape above.

**Epic 60**

- 60.1 record, 60.3 back-office, 60.4 export: found.
- 60.2 achievements: **Missing (F1).** `achievements.md` keeps "Certified Versatility: win a duel with each of the three decks the game creates". The previous AD-57 read "the recipe stored on the seat"; that sentence is gone, AD-54 now says a seat stores its deck's token only, and no column records that the frozen deck was an unedited game deck of a given recipe. A token read later says what the deck is now, not at the freeze, and a deleted deck says nothing. The code still computes this key from the alpha's `distinct_stats_won`. Either add `game_duel_seats.recipe` (nullable, set at the freeze, in AD-82 step 2) or restate the achievement.
- 60.5 switch: finds the task and its three operations. **Missing (F6):** the event `EndSupersededDuel` publishes and what happens to the duel's notice line.
- 60.6, 60.7, 60.8: found.

## 3. Enforceable rules behind each Prevents: partial

Prevents items with a rule behind them and a way to check it: all of AD-52's, AD-55's, AD-57's, AD-69's and AD-70's; in AD-54 the frozen deck, the double or late placement (two unique keys and the turn check), the client-chosen draw, the game placing a card; in AD-56 the single deadline, the placement that arrived in time, the lost job (the sweep).

Gaps:

- **AD-54, "a rules version named outside its one entry".** The rule exists ("nothing outside `DuelRules` names `V2` or `V3`") with no check. The spine already has the pattern (`script/check_friendship_references`, AD-71). Add a line to `bin/ci`, or the 61 direct names will come back.
- **AD-52, "two formulas for a card's cost" and "a budget written as a number outside the rules".** "No sum of ATQ and DEF and no budget figure is written anywhere else, locale strings included" has no check either; the proposal's own success criterion ("no ... '90' left in the code") is a grep. Same remedy. "Nothing reads `game_deck_cards` raw" is in the same case and predates this change.
- **AD-54, "rules computed in two places".** The rule now lets the screen module add figures for a preview. The guard is real (Vitest on exported cases), but the rule should say what the browser may compute: sums of the view's figures only, never wear, legality or a result. With F3 fixed, nothing else is needed in script.
- **AD-56, both statements of the second empty turn (F4).** AD-54: "a second one in a row ends the duel with ending `absence` against that seat, the turn not being struck". AD-56: "`RevealOverdueTurn` reveals the turn with what is committed. A seat with no placement gets an empty turn, and loses the duel when its previous turn was empty too". One says the turn is not struck, the other reads as revealed then lost. The scores stored, the journal and what the present player sees differ. Keep the rule in AD-54 and let AD-56 only name the operation.
- **AD-82, "version-3 code reaching players before the author has locked the mode" and "two duel modes live at once".** Both rest on "no release is cut until", a rule of process. That is acceptable, but it is contradicted three lines lower by step 1 ("in a release of its own") and by the costs ("three releases"), and it says nothing of a fix that must ship while the build is on `develop`. Reword: step 1's release is cut before any version-3 code lands on `develop`; from then on no release is cut from `develop` until the four epics are done, and a fix ships from a branch cut from the last tag.
- **AD-82, "a queued job naming a removed class".** The rule is in AD-56's costs ("the jobs keep their class names"), not in AD-82. A cross-reference is enough.
- **AD-55, "appear in no ... log line ... that the other seat can read".** No player reads a log; drop "log line" or say what is meant (the placement's parameters filtered from the request log).

## 4. Deferred and `[ASSUMPTION]`: partial

`[ASSUMPTION]` tags in the edited decisions: AD-54 (both seats' second empty turn is a draw), AD-55 (lease of 5 s renewed every 2 s), AD-56 (a returning seat gets 45 s once per seat and turn), AD-67 (the pot is not in the feed; settled stakes feed the alt signals), AD-69 (`DuelCardsPlaced` sends no push), and the one inside AD-68's retired record. The first three are listed under Deferred; AD-69's and AD-67's are findable by the tag only, and cheap to change.

- **"Both seats absent at once" cannot be settled later without cost, and Deferred overstates what AD-54 covers.** The loss at the second empty turn is data of `DuelRules::V3`, and "a published version's values never change": settled after the release, it is rules version 4. It must be settled before 57.1, not left open. And AD-54's default covers two empty turns only. In a live duel with both leases lapsed, AD-56 gives `ForfeitByAbsence` to "it", so the seat whose 60 s end first loses and the other, equally absent, wins a capsule. The engine story and the clock story can each be right and disagree. State in AD-56: when both seats are past their 60 s, the duel ends as AD-54's double absence does.
- **"The board without scrolling" is not open.** Decision 12 is approved (360 × 640) and `duel-rules.md` carries it. The entry defers an amendment of AD-27 that can be made now (F5).
- **"Game deck shapes"** says the aim of each recipe "is set by its story", while AD-52 states the three aims as settled and calls them "data of the rules version". Keep one. If they are data of the version, a later change is a new version, which is heavy for a deck recipe; saying the recipes are constants of `DeckBuilder` outside the rules version would let them be tuned freely.
- **"Live turn clock"** and **"Seat lease timing"**: fine, the times are constants of `DuelClock` and no longer values of a rules version, so they move without a new version. That move is a good one and deserves a sentence in AD-54, which used to list "the times of AD-56" among a version's values.
- The other new entries (tuning, the last step of the release, deck reading cost, live duel load, ranked duels) let nothing diverge.

## 5. Ratifies the codebase where it says so: pass, with two inaccuracies

| Claim | Verdict | Evidence |
|---|---|---|
| AD-52: game decks store their card rows; the editor saves through `SaveDeck`; no `SwapDeckCard`, `MoveDeckCard`, `RenameDeck` | True | `DeckSteps#insert_game_decks` creates eight `DeckCard` rows per recipe; `SaveDeck#call(player:, name:, places:, token: nil)`; the three operations do not exist. `DeckCardMoved`, `DeckCardSwapped` and `DeckRenamed` exist as events and nothing publishes them. The slot check is `slot >= 1 AND slot <= 12`. `:not_yet_ranked` is the code's name. |
| AD-54: no `LaunchDuel`, `WithdrawChallenge` or `accepted` duel; a snapshot holds `card_season_id`, `attack`, `defence`; a seat stores its deck's token | True | No such operation; nothing writes the state `accepted` (`DuelClock::CHALLENGE_STATES` only reads it); `DuelShooting#snapshot`; `game_duel_seats.deck_token`. `ChallengeFriend#call(player:, friend_token:, days: nil, deck_token: nil)` matches the signature given. |
| AD-54 costs: `DuelRules.for` has no caller, `V2` named about 60 times, the two queues share the default worker | True | Only `duel_rules_v2_test.rb` calls `for`; 61 mentions; `config/queue.yml`: `queues: [ duels, duel_bots, default ]`. |
| AD-56: a live shot lasted 30 s; removed players' duels end through `LoseByRemoval` | True | `DuelClock::SHOT = 30.seconds`, `STAGING = 3.seconds`, `ABSENCE = 60.seconds`; `Handlers::PlayerBanned` and `ReleasePlayer` call `LoseByRemoval`. |
| AD-67: a stake comes only from a trade | True | `ChallengeFriend` takes no stake; `AcceptChallenge#stake_trade` moves the trade's reservation and sets the trade `duelled`. |
| AD-70: step 2's game decks were created with their rows by `ReplaceAlphaDecks` | True | `ReplaceAlphaDecks` calls `insert_game_decks`, which returns early unless `DeckBuilder.fieldable?`. |
| AD-82 step 1 (AD-70 step 4): what is left to contract | **Partly stale** | "The old seat indexes" were dropped by `20261202140000_remove_legacy_seated_seat_index` and `20261203020000_drop_all_modes_invited_seat_index`; the schema holds only the three per-mode indexes. "The job classes kept as no-ops" do not exist in `app` any more. The rest (`game_duel_stats`, `practice`, `bot_archetype`, `forfeited_by`, the `duel_stats` feed kind, its check and index) is still there, and `forfeited_by` is read exactly where the spine says (`DuelScreen`, `duels/_result`, `DuelAchievementMetrics`). `game_duels_version_2_check` does name the three columns. |
| AD-55: `NoteDuelPresence` is "a housekeeping write" | **Incomplete** | In the code it also restarts the deadline of a returning seat, sets `away_noted` and publishes `Game::DuelPresenceChanged`. Not wrong for version 3 as designed, but the builder of 58.7 will find the code and the spine disagreeing (point 2). |

One contradiction sits outside the spine and should go back to the spec: `duel-rules.md` (Decks) says of the game decks "It rebuilds them when a challenge starts, until the player edits them" and "A game deck the player has not edited is rebuilt at the next challenge". No code does that, and AD-52 now says the opposite ("rewritten only by the deploy step of a rules version"). The spine is right against the code; the spec was not brought in line.

## 6. The rules that bind everywhere: pass

No sentence of the edited decisions breaks one of them. Evidence per rule:

- Only operations write: every move is an operation; `DuelNotice.follow` writes inside the operation's transaction; the deploy task is "each write through an operation"; presence and reachability go through `NoteDuelPresence` and `Accounts::NoteReachable`; the jobs call `DuelDeadlines.settle`, which picks an operation.
- One event, in the transaction: `PlaceCards` publishes `DuelCardsPlaced`, or `DuelTurnRevealed` "instead", or `DuelFinished`; never two.
- A GET never writes: `seen_turn` is "written by `Game::SeeDuelTurns` from a POST".
- Jobs after commit, broadcasts through a job: `DuelDeadlineJob`, `DuelReminderJob`, `DuelBotJob` are "enqueued after commit"; `DuelStreamJob` renders after commit; pushes go through `AfterCommitBatch`.
- No database id: a card is named to and by the browser as its snapshot index (0 to 7), a lane as 1 to 3, a duel by its token, a stream by `stream_key`. The index does not leak the draw order, which is a shuffle of the indexes.
- Server-rendered HTML, one root controller: the preview is arithmetic in the screen module; no markup is built.
- Expand/contract: every check `NOT VALID` then validated in a second migration; a replaced check is added and validated before the old one is dropped (scores, notice kinds, deck slots); the new unique indexes are on a new table; steps 1 and 5 replace a check before dropping a column it names. Both `game_duels_version_3_check` and `game_duels_started_v3_check` deliberately name no version-2 column, which is the right lesson from step 1.

Three sentences weaken a rule by imprecision rather than by intent (F6):

- AD-54: "Each locks as AD-10 says, checks the state, raises `move_number` and publishes one event", said of a list that ends with "`EndChallengesOf`, ... `LoseByRemoval` and `SeeDuelTurns`". `SeeDuelTurns` is a seen mark (today's `SeeDuelShots` raises nothing and publishes nothing). `EndChallengesOf` and `LoseByRemoval` are steps handlers call, and AD-10 says of those "a step it calls ... publishes none either"; AD-56 itself has `LoseByRemoval` enqueue the broadcasts because no event does. Take the three out of the sentence and say what each does.
- AD-56: "`Game::RemindDuelTurn`, a housekeeping operation that ... publishes `Game::DuelTurnReminded`", while AD-10 says "housekeeping writes ... publish none". The wording predates this change; call it an operation.
- AD-82 step 3: `EndSupersededDuel`, `RetireSeum` and `RebuildGameDecks` name no event. By AD-10 each changes state and publishes one. For `EndSupersededDuel` the choice has effects: the precedent, `EndVersionOneDuel`, publishes `DuelChallengeLapsed` or `DuelChallengeCancelled`, which AD-69's subscriber turns into a device push for every open deferred duel at the switch. Say whether that is wanted beside the announcement. And say what becomes of the duel's `game_duel_notices` line: `your_shot` and `to_launch` rows survive an ended duel today (`EndVersionOneDuel` does not call `DuelNotice.follow`), they would read "your shot" in the bell for a cancelled duel, and step 5 cannot validate a kind check without those two kinds while such rows exist. Have `EndSupersededDuel` delete the duel's notices.

## 7. Conventions of the document: partial

- **AD ids:** 82 decisions, AD-1 to AD-82, none missing, none twice; every `AD-n` cited anywhere in the document is defined. AD-82 was the next free id. Pass.
- **Retired form:** AD-68 follows AD-33: the `[RETIRED]` tag in the heading, a "Retired (author, date)" line, the old Binds, Prevents and Rule kept below, "binds nothing". Pass. Its kept "Binds: CAP-54" is the only CAP-54 left, inside the record.
- **Amended lines:** present on AD-10, AD-52, AD-54, AD-55, AD-56, AD-57, AD-67, AD-69, AD-70, AD-75, AD-80. **Absent on AD-14 and AD-71**, both edited (`EndDuelsOfRemovedPlayer` became `LoseByRemoval` and the seum rows left the deletion list in AD-14; `LaunchDuel`, `CancelChallenge` and `WithdrawChallenge` gave way to `EndChallengesOf`, and `accepted` left the pending states, in AD-71). Neither decision carries any amended line, so this may be their habit, but a reader of AD-71 cannot tell its duel sentences moved on 2026-12-08.
- **Front matter and map:** 55 capabilities in `binds`, the same 55 rows in the map; CAP-54 in neither, CAP-59 in both and mapped to AD-57, which binds it. `updated`, `scope` and `sources` are right. Pass. Small and older: AD-56 binds CAP-42 and AD-57 binds CAP-20, and neither row cites them; the CAP-39 row still says "every card face, card detail" (F5).
- **Cross-references inside the edited decisions:** each was read against its target. AD-52 to AD-54, AD-62, AD-53, AD-6, AD-82, AD-30; AD-54 to AD-55, AD-52, AD-56, AD-57, AD-67, AD-10, AD-13, AD-82; AD-55 to AD-13, AD-67, AD-54, AD-16, AD-56; AD-56 to AD-54, AD-67, AD-69; AD-57 to AD-7, AD-37; AD-69 to AD-44, AD-82; AD-70 to AD-82; AD-71 to AD-54, AD-67; AD-75 to AD-54, AD-67, AD-68; AD-80 to AD-82, AD-70, AD-64; AD-82 to AD-80, AD-70, AD-54, AD-56, AD-69, AD-52. All point at the right decision.
- **Leftover names:** `seum`, `LaunchDuel`, `WithdrawChallenge`, `SwapDeckCard`, `MoveDeckCard`, `Shoot`, `PassTurn`, `PlayBotShot`, `RemindDuelShot`, `DuelShotPlayed`, `your_shot`, `to_launch`, "Plus beau coup" and "life" appear only in AD-68's record, in "brought in line" and amended lines, in AD-54's and AD-56's costs and in AD-82's steps. `EndDuelsOfRemovedPlayer`, `first shooter`, `riposte`, `queue order`, `:no_duel_values` and `.budget` are gone. Pass.
- **Stale outside the scope, caused by this change:** AD-64 still says "a data step of the 1.5 deploy"; AD-80 was reworded to avoid the number, AD-64 was not, and 1.5.0 is now the lanes duel. AD-66's "as it does for the duel stats" is older.

## 8. Altitude and economy: partial

**Story-level detail that will rot**

- The values of version 3 are written out in AD-52 ("ATQ plus 1, 2, 4, 5 or 6 ... at most 95"; "each at the budget of 95 from cards costing 9 to 15"), in AD-54 ("3 lanes, 4 turns, a hand of 4 ... 23, 23, 24 and 24 ... 95") and in `duel-rules.md`, in a document whose own rule is that no budget figure is written outside the rules, and whose Deferred list expects a first tuning. Keep the figures in the spec and let the spine say that `DuelRules::V3` holds them as data.
- AD-54's engine bullet restates the strike and the wear of `duel-rules.md` in other words. What only the spine fixes is worth keeping: lanes counted before any wear of the turn, position 1 before position 2, a card at 0 skipped, a card out at the end of the turn, "the turn not being struck". The rest can cite the spec.
- "`DuelRules::V2` is named directly about 60 times", "the '90' of the views and locale strings", the list of version-2 classes: inventories, but in Costs, where they belong.

**Too thin for its builder:** the turn entry of the view and the engine's check of one placement (F3); the moment `current` turns (F2); the presence event and the operation that restarts a deadline; what `EndSupersededDuel` publishes and deletes (F6); the fourth achievement (F1).

**Rules stated twice with different wording**

- The second empty turn: AD-54 and AD-56 (point 3).
- The secrecy of a placement: AD-54's view bullet and AD-55's fourth bullet. They agree; AD-55 adds "event data, log line or export". Keep the list in one of them.
- The achievements' window, inside AD-57 itself: "Duel achievements read the same duels" (the record's, `rules_version >= 2`) and "each key restated on version-3 duels". `achievements.md` assumes "the counting conditions count duels since the beta, shooting duels included" and "the three restated conditions read lanes duels that ended on points". And "None has been granted, so nothing is backfilled" does not hold once they are granted: `bin/docker-entrypoint` runs `game:backfill_achievements` at every deploy, so the release grants the counting achievements from shooting wins. Say it in three clauses: counting keys over `rules_version >= 2`; the three restated ones over version-3 wins ended `points`; the release's backfill grants from that history, the alpha excluded (F1).
- The recipes' aims: AD-52 and the Deferred entry (point 4).

## Fixes, in the order I would make them

1. **AD-57 (F1):** decide Certified Versatility (a `recipe` on the seat, written at the freeze, or a restated condition); state the two windows and the release backfill; add "ended `points`" to the three restated conditions.
2. **AD-54 and AD-82 (F2):** name the story that sets `DuelRules.current` to 3 on `develop`; reword the release freeze so that step 1's release comes before any version-3 code and a fix has a way out.
3. **AD-54 (F3):** fix the turn entry of the version-3 view (placements, points per lane and side, wear per card, cards out), name the engine's check of one seat's placement and the file of shared cases; say the repeat check of `PlaceCards` comes first.
4. **AD-54 and AD-56 (F4):** one statement of the second empty turn; the case of two disconnected live seats; ask the author to confirm "in a row" for the deferred duel and the double absence before 57.1, since both are values of a published version.
5. **AD-27, AD-53, the CAP-39 row (F5):** one amended line each: the duel board fits the screen from 360 × 640 and has no landscape layout of its own (AD-27 says today "the duel has its own landscape layout" and "The document scrolls"); ATQ and DEF show on duel and deck screens only.
6. **AD-54, AD-82, AD-55 (F6):** take `SeeDuelTurns`, `EndChallengesOf` and `LoseByRemoval` out of the blanket sentence; name the events of the three switch operations and have `EndSupersededDuel` delete the duel's notices; name `DuelPresenceChanged` and the operation that restarts a deadline.
7. **Housekeeping (F7, F8):** amended lines on AD-14 and AD-71; "the 1.5 deploy" in AD-64; drop the old seat indexes and the no-op job classes from AD-82 step 1 and note it in AD-70; a CI check for `V2`/`V3` outside `DuelRules` and for a budget figure outside it; the version's figures in one place; and send the "rebuilt at the next challenge" sentences of `duel-rules.md` back to the spec.
