# Adversary review: the duel beta (AD-52 to AD-57 rewritten, AD-67 to AD-69 added)

Spine reviewed: `architecture-gameble.md` (updated 2026-12-02), working-tree delta against HEAD: AD-52 to AD-57 rewritten for rules version 2, AD-67 (stakes), AD-68 (seum) and AD-69 (deferred notices) added, AD-10's lock order gains stakes, AD-45's no-release test names a stake, the capability map and Deferred updated.

Read for context: `spec-gameble/duel-rules.md` (whole), AD-1 to AD-15, AD-33, AD-43 to AD-46, AD-62, AD-63, the delta in `ux-gameble/EXPERIENCE.md` and `DESIGN.md` (Défier un ami, Challenge received, Challenge accepted, Stake, Double-or-nothing, Seum gauge, Deck tag, Incomplete deck, Duel result), and `db/schema.rb`'s current `game_duel_seats` (the alpha's partial unique indexes on `status` alone).

Method: for each pair of units one level down (two stories, two developers, an operation and a screen), build each to the letter of every AD and look for where they disagree, where state is mutated by two paths, where a timer and a player both act, and where a hidden fact or a staff fact reaches a player. Each finding names the two units, how they diverge, and the rule that closes the hole.

Severity: **critical** a literal build loses or duplicates cards, or lets a player win a staked duel by a cheat, on a path a normal player can reach; **high** a literal build leaks a hidden fact, strands a reservation, plays a duel under the wrong rules, or two builders write the same state by incompatible rules; **medium** two builders would settle it differently at bounded cost, or a visible inconsistency; **low** a wording gap two builders would probably settle alike.

**Verdict: not ready to slice into stories. The shapes are right (frozen snapshots, a pure `DuelRules` with a replay, one `DuelView` per seat, server rolls, move numbers, stakes as reservations, seum as a counter), but three holes lose or duplicate cards on reachable paths: decks are frozen "at the start" while both players have already been shown them (a bait-and-switch or a counter-edit after seeing the other deck), a deleted player's staked copies are deleted before the duel that wins or loses them finishes, and double-or-nothing releases a trade's reservation without checking the trade still holds it (a reserved count freed twice frees a listed copy). Twelve high findings follow, chiefly: the launch timeout strands the friend's stake, seum is spendable once per parallel duel, the first deferred deadline has two readings, version 2 duels have no rules after version 3 ships, alpha duels active at the deploy have no path, the live-seat index cannot be written as stated, the stake move skips every side effect of a card receipt, stakes launder cards between alts unseen, the refusal leaks through the seat stream, and the hidden queue leaks through the export and the cost sort. Close the critical and high findings with the rules below, then slice.**

---

## What was attacked and holds

- **A client-chosen roll.** `Shoot` takes no roll; `SecureRandom` on the server, compared with the exact rational plus seum, stored on the shot (AD-54). Holds.
- **A shot replayed out of turn.** `move_number`, the seat and whose turn it is are checked under the duel lock; a replay of an older move is refused (but see M3 for the retry of a move that succeeded).
- **A staked copy traded or sold during the duel.** Both sides are `reserved` (AD-6) from send and from accept; every trade, sale, listing, entrustment and Archive path needs free copies, and AD-45's test sells a free copy beside a stake and finds `reserved` unchanged. Holds once both sides are reserved (see C1, C3, H1 for the windows where they are not).
- **The deadline job and a real shot both acting.** The job and the sweep act only when, under the duel lock, `move_number` matches and the effective deadline has passed; a shot that commits first makes the job a no-op. Holds (see M4 for the window between the deadline and the job).
- **A trade or deck edit changing a duel in progress.** The duel reads only its snapshots after the start. Holds after the start; see C1 for before it.
- **Capsule twice a day.** The finishing operation holds both bank locks, so the check of the day's duel pack and its insert are serialised per winner; the unique index backstops. Holds.

---

## Critical

### C1. Decks are frozen at the start, but each side was already shown to the other

- **Units:** `LaunchDuel` / `AcceptChallenge` (the operations that copy snapshots "at the start", AD-54) and the Challenge received and Challenge accepted screens (`DuelView` in `challenged` and `accepted` "gives the other deck's 8 cards sorted by cost").
- **Divergence:** AD-54 copies both snapshots at the start; for a staked duel that is `LaunchDuel`, up to 48 hours after the challenge. In `challenged` and `accepted` there is no snapshot yet, so the view must read the live deck (through `EffectiveDeck`, or raw, AD-52; and against AD-52's "a deck is seen only by its owner"). A builder of the screen shows the friend the challenger's live deck; a builder of `LaunchDuel` copies whatever the deck holds at launch. Between the two, (a) the challenger shows a weak deck, the friend accepts a lopsided pot, the challenger swaps strong cards in and launches; (b) in `accepted` the challenger sees the friend's 8 cards, then edits their own deck to counter them and launches; (c) the friend shows a weak deck at accept and edits it before the challenger launches. AD-52's "a deck edit never changes a challenge … already under way" contradicts AD-54's "copied at the start" and neither says which wins. Seum has the same gap: the gauges are shown at challenge and frozen at the start.
- **Rule that closes it:** each side's snapshot is written by the operation that commits that side: `ChallengeFriend` and `ChallengeFromTrade` write the challenger's (after `EffectiveDeck`, AD-52), `AcceptChallenge` writes the friend's. Each snapshot row also freezes that seat's seum readiness. `LaunchDuel` (staked) or `AcceptChallenge` (unstaked) only draws the first shooter and sets the first deadline. `DuelView` in `challenged` and `accepted` reads the other seat's snapshot only, never a deck. A deck edit after a seat's snapshot changes nothing for that duel, tested by editing between accept and launch.

### C2. A deleted player's staked copies are deleted before the duel that settles them

- **Units:** `Game::ReleasePlayer` / the `Accounts::PlayerDeleted` handler (AD-14, AD-46: holdings deleted synchronously, "releasing a reservation is a no-op on a missing row") and the finishing operation of a staked duel (AD-67: "moves the loser's side to the winner"), which `duel-rules.md` says still runs for a deleted player ("a stake goes to the winner as in any duel").
- **Divergence:** a player about to lose a staked deferred duel deletes their account. Their holdings, the staked copies included, are gone; the duel then finishes by automatic play. Builder A's move of the loser's side raises on the missing row and the finishing shot never commits (the duel is stuck and the opponent's own side stays reserved forever); builder B's move is a no-op (the winner receives nothing). If the deleted seat wins, the winner's side is moved into a holding of an anonymised account and leaves the game. A rage-delete denies every pot. The same applies to a staked challenge in `accepted`.
- **Rule that closes it:** `ReleasePlayer` keeps, on each holding, exactly the copies at stake in a duel not finished (its at-stake share of `reserved`), deleting the rest; the finish moves them as any stake. When a deleted seat wins, the pot is settled as a draw for the opponent's side (released) and the deleted side's kept copies are destroyed `[needs the author: the spec says only "a stake goes to the winner"]`. A challenge in `challenged` or `accepted` whose player is deleted lapses at once and releases both sides (see M10 for "at once"). A test deletes a staked loser mid-duel and finds the pot in the winner's collection.

### C3. Double-or-nothing releases a trade reservation the trade may no longer hold

- **Units:** `ChallengeFromTrade` / `AcceptChallenge` for a double-or-nothing (AD-67: "accepting that challenge closes the trade … releasing its offer reservation before the stake reserves") and the trade operations of AD-8 (`CounterTrade`, `CancelTrade`, `AcceptTrade`, the expiry job), none of which knows a duel hangs on the trade.
- **Divergence:** the trade "stays open" while the challenge waits (up to 48 hours deferred). In that window: the receiver counter-proposes (the old offer is released, the receiver's counter-offer is reserved, and the receiver's copies are now reserved twice, once by the stake and once by the counter); the proposer cancels; the trade expires (7 days, AD-8); or the receiver, with a second copy, accepts the trade and the cards move. Then the proposer accepts the duel and AD-67 "releases its offer reservation" again. `reserved` is one count per holding (AD-6), so a second release frees a copy some other reservation holds (a listing's `reserved + 1`, another trade's offer): that copy becomes free, can be traded or sold, and the listing later settles a copy that is gone, or the check `quantity >= reserved` aborts the accept. Also, both the trade and the duel settle: exactly what AD-67's Prevents names, with no rule enforcing it.
- **Rule that closes it:** the duel stores the trade and the proposal it was built from (`trade_id`, the proposal's expiry or number). While that challenge is open, the trade is locked to its terms: `AcceptTrade` and `CounterTrade` refuse (`:in_duel`), cancelling or expiring the trade cancels the challenge and releases its stake. `AcceptChallenge` locks the trade row (AD-10 order: trade rows before the duel row), refuses with `:trade_changed` and cancels the challenge unless the trade is open at the stored proposal, and only then releases exactly the offer that proposal reserved. A test counters, cancels and expires the trade under a pending double-or-nothing and finds every holding's `reserved` equal to the sum of its live reservations.

---

## High

### H1. The staked launch timeout strands the friend's stake

- **Units:** `LapseChallenge` as AD-67 defines it ("ends it and releases the challenger's side") and the deadline job of a live `accepted` duel (30 s to launch, AD-56; "no answer withdraws the challenge", EXPERIENCE).
- **Divergence:** AD-56 lets only the deadline jobs run `PlayAutomaticShot` or `LapseChallenge`; AD-67 gives `WithdrawChallenge` the release of both sides. A builder of the job runs `LapseChallenge` on an `accepted` duel, which releases the challenger's side only; the friend's side, reserved at accept, stays reserved with no duel to finish it. Same at the 48-hour lapse of a deferred `accepted` challenge.
- **Rule:** every end of a challenge before the start (`CancelChallenge`, `WithdrawChallenge`, `LapseChallenge`, `:stake_unavailable`, a removed player) releases every stake row reserved so far, both sides, through one step; a test lapses each state (`challenged`, `accepted`) and finds no stake reservation left.

### H2. Seum spends once per parallel duel, and a spend erases a notch earned meanwhile

- **Units:** the duel start (AD-68: "copies each seat's full gauge to the seat", `seum_ready`) and `Shoot(seum: true)` ("setting the stored gauge to 0"), with deferred duels unlimited between the same two friends.
- **Divergence:** A holds 3 notches against B and has two deferred duels with B. Both starts copy `seum_ready`; A spends it in both, +20 twice from one gauge, while `duel-rules.md` says the gauge is "spent whole on one shot". And if A loses a third, staked duel to B in between (notch 1), a later spend sets the stored gauge to 0 and erases that notch. In a single finish, a spend on the last shot (sets 0) and the finish's raise (+1) give 1 or 3 depending on which the builder writes first.
- **Rule:** a full gauge is taken, not copied: the start moves the 3 notches from `game_duel_seum` onto the seat under both bank locks (stored notches 0), so only one duel holds it; an unspent gauge returns at the finish. The finish applies, in this order: return the unspent gauge, then the result (loser +1 capped at 3, winner emptied). The gauge shown in Défier and Challenge received counts the notches held by unfinished seats.

### H3. The first deferred deadline has two readings

- **Units:** the deadline job on a deferred duel that is `active` with zero shots (AD-56: 48 hours "from the challenge to its first shot (accept, launch and first shot included)") and the rule "unless … the first shot is made within 48 hours, the challenge is cancelled with no result or reward" (`duel-rules.md`).
- **Divergence:** builder A sees an `active` duel past a shot deadline and runs `PlayAutomaticShot` (an absent player then loses a staked duel without ever shooting); builder B sees no shot and runs `LapseChallenge`, a transition AD-54's lifecycle does not list from `active`. For a double-or-nothing, B also has to reopen a trade AD-67 already closed.
- **Rule:** a deferred duel with no shot past its first deadline is lapsed (`active` → `lapsed`, no result, both stakes released, seum gauges returned, a double-or-nothing trade restored, see M2); `PlayAutomaticShot` applies from the second shot only. The lifecycle lists that transition.

### H4. A version-2 duel has no rules once version 3 ships, and reads disagree on which version counts

- **Units:** `DuelRules` (one object "version 2"; only the alpha is kept, as `DuelRules::Alpha`) and the readers: `DuelRules.state(duel, shots)` for a deferred duel spanning a deploy, the records and head-to-head ("current `rules_version`", AD-57), the achievements ("version-2 duels and shots only", AD-57), `ServiceMeasures` ("duels finished without practice", AD-64, no version).
- **Divergence:** Deferred's tuning bullet raises the version with any value change. A deferred duel lasts days; after the deploy its replay runs version-3 constants (lives, chance) and disagrees with its stored lives and shots. Achievements hard-code 2 and stop counting at version 3, while the record resets to 0 at each tuning (the spec's "under the rules in force"); the strategy service counts alpha and every version. A budget change leaves stored decks over the new budget, which `EffectiveDeck` never rechecks.
- **Rule:** `DuelRules.for(version)` returns the rules a duel was started under; every version with a duel not finished stays loadable, and replays, automatic shots and views go through it. Achievements, the capsule and `ServiceMeasures` read `rules_version >= 2` (the beta family) `[ASSUMPTION]`; records and head-to-head read the version family the author names `[needs the author: does a tuning reset the record?]`. `EffectiveDeck` marks a deck over the current budget incomplete.

### H5. Alpha duels in flight at the deploy have no path

- **Units:** the beta deploy's data step (AD-52: deletes alpha decks, lowers `reserved`; AD-54: `game_duel_rounds` kept read-only) and the new deadline machinery (`DuelDeadlineJob` now runs `PlayAutomaticShot`; `CallRound`, `AnswerRound`, `PlayAutomaticMove` are gone).
- **Divergence:** a version-1 duel `active` or `challenged` at the deploy has a queued `DuelDeadlineJob` with the alpha's arguments and seats `seated` or `invited` under the alpha's partial indexes. The new job replays it with version-2 rules on null columns (crash, retry loop) or plays a version-2 shot into it; its seats keep both players "in a duel" so the new `ChallengeFriend` refuses them; its practice duel waits 30 minutes per move on a bot whose code is gone.
- **Rule:** the deploy step, before the new code takes traffic, ends every version-1 duel not finished (`challenged` → `lapsed`; `active` → `cancelled` with no result, rounds kept), sets its seats `left`, and the new deadline job and sweep skip any `rules_version` other than the ones `DuelRules.for` runs. The alpha deck delete and the `reserved` decrement run in the same step, under each player's bank lock, after the new code (which no longer counts deck shares) is the only writer.

### H6. The one-live-seat index cannot be written as stated, and practice is undefined

- **Units:** the migration for AD-55 ("a partial unique index on live seats") and `ChallengeFriend`, `AcceptChallenge`, `StartPracticeDuel`.
- **Divergence:** `mode` lives on `game_duels`; a partial index on `game_duel_seats` cannot see it. Builder A leaves the alpha's indexes (`status = 'seated'`), so a player in one deferred duel can never play another or a live one; builder B checks in Ruby, which races. Whether a practice seat is a live seat is unsaid: counted, an abandoned practice (no clock, never ends) blocks live duels forever; not counted, a player duels live and practises at once.
- **Rule:** `game_duel_seats` gains `live` (boolean, set from the duel's mode at insert, a check ties it to the mode via the inserting operation and a test), and the two partial unique indexes become `(player_id) WHERE live AND status = 'seated'` and `... 'invited'`, built concurrently, the alpha's dropped after. Practice seats are not live; `StartPracticeDuel` ends the player's previous unfinished practice duel (`cancelled`, no result).

### H7. The stake move skips every side effect of a card receipt

- **Units:** the finishing operation of a staked duel ("moves … as AD-8's acceptance moves cards", AD-67) and the rules that bind every copy receipt: AD-10 (published season read once, allocation received first, tier pass with `reached_by`), AD-45 (`MoveHoldings#move` naming what it releases, showcase removal), AD-61 (wanted refresh per event, an enumerated list without `DuelFinished`), AD-45's event table (`GoalsReached`, `Achievements`, never `WeeklyContribution`).
- **Divergence:** builder A routes the pot through `MoveHoldings#move` with the receipt; builder B updates two holdings. Either way `DuelFinished` is heard by no wanted refresh, no `GoalsReached`, no showcase rule, and `reached_by` has no value for a stake, so a set completed by a pot is either celebrated or not depending on the builder.
- **Rule:** the pot moves through `MoveHoldings#move`, releasing the stake reservation only, after receiving both players' pending allocations; set tiers record `reached_by: "stake"` (the tier check gains it, expand then validate) `[ASSUMPTION: or "trade"]`. AD-45's table gains `DuelFinished` (staked, not a draw): `GoalsReached`, `Achievements`, wanted refresh of both players; never the feed's sale, `WeeklyContribution` or the edition price. AD-61's list gains it.

### H8. Stakes are a transfer channel the tie signals never see

- **Units:** AD-63's `RefreshAltSignals` (ties from one-way trades and market sales) and AD-67 (`:tied_accounts` checked only in `ChallengeFriend` and `ChallengeFromTrade`; "any pot both players accept is allowed, however lopsided").
- **Divergence:** an alt stakes 4 Legendaries against 1 Common and loses (or never plays: deferred, the game plays its shots). The pair is never tied, because no signal reads stakes; a pair tied after the challenge is still accepted and launched, since `AcceptChallenge` and `LaunchDuel` do not recheck. And the screens "hide the stake and DUEL for such a pair": the button's absence is itself the staff fact, against AD-63's "never shown or named to a player".
- **Rule:** stake flows join the one-way-transfer signal (a staked duel lost with a pot value gap over the signal's threshold, from `EditionPrice`), and a pot lost by a seat whose shots were all automatic is its own signal. `AcceptChallenge` and `LaunchDuel` recheck the tie (`:stake_unavailable`, the generic refusal, never `:tied_accounts` to the client). The stake control for a tied pair is shown and refuses with the same line as an unavailable copy, so no screen differs by tie.

### H9. The silent refusal leaks through the seat stream, the move number and availability

- **Units:** `RefuseChallenge` (AD-67: sets the friend's seat `left`, stores `refused_at`, the duel stays `challenged`) and AD-54/AD-55 (every operation "raises `move_number` and publishes one event"; after commit a job renders `DuelView.for` each seat and pushes it; the friend list shows "Duel en cours" from seats).
- **Divergence:** a literal `RefuseChallenge` raises `move_number` and publishes an event; the seat broadcast job pushes a fresh view to the challenger's seat stream at the moment of refusal, with a higher `move_number` (the refusal, timed). The raised `move_number` also turns the pending `DuelDeadlineJob` into a no-op, so the challenge lapses only by the sweep. The friend's invited seat is now `left`, so the friend no longer shows "Duel en cours" in the challenger's EN LIGNE list and a live challenge from the challenger's other device or a re-opened sheet goes through. AD-54 still lists a `refused` state that AD-67 never writes.
- **Rule:** `RefuseChallenge` raises no `move_number`, changes no deadline, and its event is heard only by the friend's private stream and notices; the seat broadcast job skips the challenger's seat for it. The duel's final state after a refusal is `lapsed`, written by `LapseChallenge` at the original deadline; `refused` is dropped from the lifecycle (or kept for version 1 only). The challenger's sheet derives the friend's availability from the challenger's own open challenge to them, never from the friend's seat.

### H10. The export hands a player the opponent's hidden queue mid-duel

- **Units:** the data export (AD-14, AD-57: "lists the player's decks, duels, shots and stakes") and `DuelView`'s rule ("never holds a queue order of the other seat"), which binds pages and broadcasts only.
- **Divergence:** a deferred duel lasts days; the export is a self-serve download. A builder of the export serialises the player's duels, whose row holds both snapshots in queue order. The player requests an export mid-duel and reads the hidden queue. The same row reaches any other surface that renders a duel without `DuelView` (back-office pages for a staff member who also duels, a JSON debug view).
- **Rule:** every surface that shows a duel to a player, the export included, goes through `DuelView` (or a `DuelExport` that applies the same hiding): a duel not finished exports the player's own snapshot and the shots so far, never the other seat's snapshot. Staff duel pages show snapshots only of finished duels, and a staff member's own unfinished duels are not shown to them.

### H11. The hidden queue leaks through the cost sort and the deck's identity

- **Units:** `DuelView` in `challenged`/`accepted` ("the other deck's 8 cards sorted by cost") and the deck rules (`DeckBuilder`'s deterministic shields-first order for game decks; public collections).
- **Divergence:** 8 cards under a budget of 90 share costs often. A builder sorts by `[-cost, slot]` (or Ruby's unstable `sort_by` over slot-ordered rows): equal-cost cards come out in queue order, so the friend learns part of the order before the duel. And if any view names the opponent's deck or marks it "Créé par le jeu", the opponent knows the order is shields first from a known knapsack over a collection their public profile shows, so the whole queue can be recomputed.
- **Rule:** the cost sort breaks ties by a key independent of the slot (card title, then card slug). No view, broadcast or result before the finish names the other seat's deck, its recipe or whether it was edited.

### H12. Decks are read through `EffectiveDeck` on some paths and raw on others

- **Units:** `EffectiveDeck` ("every screen reads decks through it; any deck operation, `ChallengeFriend` and `AcceptChallenge` first write what it gives") and the paths that list neither: `StartPracticeDuel` and `LaunchDuel` (snapshots), `DecksHolding` and "Laisse un trou dans <decks>" (a hypothetical removal), the export, and game decks ("gives each edited deck"; an unedited deck between rebuilds is not covered).
- **Divergence:** practice snapshots a deck holding a copy the player sold, or an empty place, as a nil card; the deck list shows a game deck with a card the player no longer owns while the Deck tag says it left; writing `EffectiveDeck`'s result through a deck operation sets `edited_at` (AD-52: "any edit sets `edited_at`"), turning a game deck into an edited one that never rebuilds; the replacement "another owned edition of the same game" is unspecified when two exist (screen and write pick different ones) and may pick an edition with no ATQ (a later season's unrated edition), which no deck may hold.
- **Rule:** `EffectiveDeck` covers every deck, game decks included (a game deck is given as `DeckBuilder` would rebuild it); every operation that snapshots a deck (`ChallengeFriend`, `AcceptChallenge`, `StartPracticeDuel`) writes it first, as a step that sets no `edited_at` and publishes nothing; the replacement is the owned edition with ATQ that keeps the deck within budget, highest ATQ + DEF, then the latest season; "Laisse un trou" is `EffectiveDeck` over the holdings less that copy.

---

## Medium

### M1. A trade's quantities do not fit a stake's rows

- **Units:** `ChallengeFromTrade` ("copies the trade's two current sides into the stake") and `game_duel_stakes` ("quantity 1 … unique on duel and card-season and side").
- **Divergence:** a trade side holds card-seasons with quantities (AD-8); a side of "2 × Portal" cannot be one stake row. Builder A truncates to 1 (the pot differs from the trade shown), builder B fails on the unique index.
- **Rule:** stake rows carry a quantity (≥ 1, the 4-card limit counting distinct card-seasons, as AD-8), or DUEL is absent and `ChallengeFromTrade` fails `:stake_shape` on a side with a quantity above 1 `[needs the author]`.

### M2. Double-or-nothing closes the trade at accept, the spec closes it at the start

- **Units:** AD-67 ("Accepting that challenge closes the trade") and `duel-rules.md` / EXPERIENCE ("the trade closes when the duel starts").
- **Divergence:** a staked accept only moves the duel to `accepted`; the challenger may then withdraw, or the launch may lapse. Under AD-67 the trade is already closed and gone; under the spec it stays open.
- **Rule:** the trade closes in `LaunchDuel`'s transaction (lock order: trade row, then duel); until then C3's lock holds it; a withdraw or lapse leaves it open at its terms.

### M3. A retried shot that succeeded reports failure

- **Units:** the duel screen's delivery ("retried while the timer runs; refused or lost … 'Tir non envoyé, rejouez.'", EXPERIENCE) and `Shoot` (refuses a stale `move_number`).
- **Divergence:** the first POST commits, its response is lost, the retry is refused `:not_your_move`, and the screen tells the player their shot was not sent while the journal shows it played.
- **Rule:** `Shoot` carries a client shot token stored on the shot (unique per duel); a repeat with the same token returns the recorded shot as success, as AD-60's purchase token does.

### M4. Whether a shot after its deadline counts

- **Units:** `Shoot` (checks state, `move_number`, turn; no deadline) and the deadline job (deadline + 2 s; the sweep up to 10 s later).
- **Divergence:** builder A accepts a shot that arrives after the deadline but before the job (2 to 12 s of grace, the shot not automatic, the capsule kept); builder B refuses it as late. The capsule and "Coup joué automatiquement" depend on which.
- **Rule:** state it: `Shoot` succeeds while `move_number` matches, whatever the clock; the deadline is the time from which the game may play it.

### M5. Three copies of the lives

- **Units:** `game_duels` (`challenger_life`, `opponent_life`, `shooter`), `game_duel_shots` ("both lives after") and `DuelRules.state(duel, shots)`; `DuelView` and the records (wins at 1 life) choose among them.
- **Divergence:** "checked against the replay in tests" only; a rule implemented once in `Shoot`'s write path and once in the replay (exposed, skips, own-riposte KO) shows a board whose lives and hands disagree.
- **Rule:** one function, `DuelRules.apply(state, shot)`, used by both the replay and `Shoot`; the operation writes only what it returns; `DuelView` reads the replay, and the stored columns serve lists and records.

### M6. The bot planner shares the live queue and may run under locks

- **Units:** `PlayBotShot` ("runs it in a job on the `duels` queue") and the live deadline jobs and seat broadcasts on the same queue.
- **Divergence:** 32 endings of every option per bot shot are CPU-heavy; a burst of practice delays live deadline jobs and broadcasts (8 s shots). A builder who runs the planner inside the operation holds the human's bank lock (AD-10: "a duel operation takes the bank locks of both seated players first") for the whole plan, blocking their pack openings and trades.
- **Rule:** the planner runs on its own queue (`duel_bots`), outside any transaction, from `DuelView.for` the bot's seat at a `move_number`; `PlayBotShot(move_number, choice)` then locks, rechecks and applies.

### M7. Nested deck operations publish inside `ChallengeFriend`

- **Units:** `ChallengeFriend` / `AcceptChallenge` / `StartPracticeDuel` (call `RebuildGameDecks` and write `EffectiveDeck`'s result) and AD-52's deck operations ("each … publishes one event") under AD-10 (one primary event per operation).
- **Divergence:** a challenge publishes three events or one, by builder.
- **Rule:** the rebuild and the `EffectiveDeck` write are steps that publish nothing, as AD-45's steps; only the outer operation publishes.

### M8. Which game decks `RebuildGameDecks` writes, and when the first exist

- **Units:** `RebuildGameDecks` ("rewrites them") and the deck slots (AD-62: game decks in the three free slots; "like any deck they can be … deleted").
- **Divergence:** builder A recreates a deleted game deck at every challenge (the player can never delete it; it may exceed the limit if the player filled the slot); builder B rewrites only existing ones. A friend who never opened the deck list receives a challenge: the dialog (a GET) has no deck to offer, since game decks are created only by a POST or a challenge of their own.
- **Rule:** game decks are created once per player (the deploy step for existing players, the `PlayerRegistered` handler for new ones, under the limit); `RebuildGameDecks` rewrites only existing unedited recipe decks and never recreates a deleted one.

### M9. The rewrite dropped the seat policy and the primary read

- **Units:** the duel and result pages (`DuelView.for(duel, seat)`) and the alpha's rule, removed in the rewrite: "read the primary, and a policy refuses a viewer who holds no seat".
- **Divergence:** a builder serves a token's duel page to any signed-in viewer (picking the challenger's seat), or on the reading role, where a replica would render an older `move_number` after a shot.
- **Rule:** restore it: duel pages and the seat channel read the primary; a policy refuses a viewer who holds no seat; the result page is seat-only.

### M10. "At once" for a removed player's deferred seat has no trigger

- **Units:** AD-56 ("a banned or deleted player's seat is played automatically to the end, at once") and AD-14 (the ban and deletion handlers "write no duel row"); a deferred seat has no lease to lapse.
- **Divergence:** builder A adds a handler that plays shots (a handler writing duel rows and publishing, against AD-10); builder B waits for each deadline, up to 3 days a shot, so a stake against a banned player settles in weeks.
- **Rule:** the effective deadline of a removed player's seat is now (read from `banned_at`/`deleted_at` under the lock); the ban and deletion handlers enqueue after commit a `DuelDeadlineJob` for each of the player's unfinished duels (enqueuing is not a write, AD-11).

### M11. `LaunchDuel` rechecks nothing

- **Units:** `LaunchDuel` and AD-54's "only `ChallengeFriend` and `AcceptChallenge` check friendship and `open_to_friends?`".
- **Divergence:** in the `accepted` window (48 hours deferred) the friend goes private or the pair unfriends; the staked duel still launches between non-friends, against "a private player cannot duel".
- **Rule:** `LaunchDuel` checks friendship, `open_to_friends?` and ties (H8), and lapses the challenge otherwise, releasing both sides.

### M12. "A copy is gone" or "not free"

- **Units:** `AcceptChallenge` ("fails `:stake_unavailable` when a copy is gone") and `RequestedStakes` ("never blocked").
- **Divergence:** the friend's requested copy is still owned but reserved by a trade offer or a listing; builder A accepts (raising `reserved` past `quantity` fails the check and aborts), builder B refuses.
- **Rule:** the friend's side needs free copies (`quantity - reserved`) under the lock, else `:stake_unavailable`.

### M13. The alpha deck data step races live traffic

- **Units:** the deploy step lowering `reserved` by each holding's deck share (AD-52) and the old code still serving requests during a rolling deploy.
- **Divergence:** an alpha deck edit or a trade between the step's read and its write leaves `reserved` off by one for good.
- **Rule:** folded into H5: the step runs per player under the bank lock, after the old deck operations no longer run.

---

## Low

- **L1. The reminder job's writer.** `DuelReminderJob` writes the 2-hour notice, but a job cannot write (AD-3) and AD-56 lets it run nothing. Rule: an operation `Game::RemindDuelShot(duel, move_number)` writes the notice only if `move_number` still matches, a housekeeping write with no event; the push subscriber hears it through the notice.
- **L2. The seum figure on the reticle.** `DuelView` gives the chance per pair but not with seum; a builder adds +20 in the browser. Rule: the view carries each pair's chance with and without seum when the seat holds a full gauge.
- **L3. The bot's deck.** `duel-rules.md` says "drawn from the current catalog"; `DeckBuilder` is deterministic, so every practice meets the same catalog optimum. Rule: the bot draws a random eligible pool from the catalog, then `DeckBuilder` picks from it.
- **L4. Plus beau coup.** "The lowest chance among a player's hits": the base chance or the chance with seum, and do exposed shots count? Rule: the base chance, exposed shots excluded.
- **L5. `ServiceMeasures` counts duels with every shot automatic.** Two alts in a deferred duel that neither plays finish one after 16 deadlines. Rule: a duel counts for a player only if at least one of their shots was not automatic.
- **L6. A live seat with no lease yet.** At a live duel's start `present_until` is null until the screen subscribes; read as absent, the reconnection deadline is in the past and the first shot is played at once. Rule: a seat with no lease yet counts as present until its first move deadline.
- **L7. `SwapDeckCard` ownership.** It takes a card-season without saying the player must own it. Rule: `:not_owned` unless the player holds it (quantity above zero) and it has ATQ.
- **L8. The last used deck.** "The last used preselected" was read from the latest seat's `deck_token`, which the deploy deletes. Rule: the last used deck is the latest seat's deck if it still exists, else the first game deck.

---

## Rules to add, in one place

1. Each seat's snapshot and seum readiness are written by the operation that commits that seat; the views before the start read snapshots only (C1).
2. A deleted player's at-stake copies survive `ReleasePlayer` until the duel finishes (C2).
3. A double-or-nothing locks its trade at the stored proposal; accept rechecks and releases exactly that offer; the trade closes at launch (C3, M2).
4. Every pre-start end releases both stake sides through one step (H1).
5. A full seum gauge moves onto one seat at the start and returns unspent; the finish orders return, then result (H2).
6. A deferred duel with no shot past its first deadline is lapsed (H3).
7. `DuelRules.for(version)`; reads by version family (H4).
8. Version-1 duels ended by the deploy step; jobs skip versions they cannot run (H5).
9. Seats carry `live`; the indexes are partial on it; practice is not live and one at a time (H6).
10. The pot moves through `MoveHoldings` with the receipt, and `DuelFinished` joins AD-45's and AD-61's tables (H7).
11. Stakes feed the tie signals; ties rechecked at accept and launch; no screen differs by tie (H8).
12. A refusal changes nothing the challenger's seat can observe (H9).
13. Every player surface of a duel goes through `DuelView`'s hiding, the export included (H10, M9).
14. The cost sort is slot-independent; the other deck is never named before the finish (H11).
15. `EffectiveDeck` covers every deck and every snapshotting operation, deterministically, ATQ required (H12).
