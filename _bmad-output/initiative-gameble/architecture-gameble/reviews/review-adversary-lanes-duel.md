# Adversarial review: the lanes duel in the architecture spine

Date: 2026-12-08. Reviewed: `architecture-gameble.md` as amended for `change-lanes-duel.md` (AD-52, AD-54, AD-55, AD-56, AD-57, AD-67, AD-68, AD-69, AD-70, AD-82, AD-10's lock order, the capability map, the Deferred list), read against the change proposal (Sections 1, 4.2, 4.4, 6), the spec as it stands (`spec-gameble.md`, `duel-rules.md`) and the existing code (`app/domains/game/app/`, `db/schema.rb`).

Method: for each pair of stories of Section 4.4 that share a fact, build each one to the letter of the spine and look for the place where the two cannot meet. The absence of version-3 code is not a finding.

Verdict: the frame holds (frozen snapshots, one pure engine, one view, a key per turn and seat, an expand/switch/contract order), and Section 4.2 is applied in full. The spine is not yet safe to build from: one secrecy hole, one contradiction with the spec on who loses, and one fact (which turns of an ended duel were revealed) that has no home, each of which two careful builders would settle differently.

Severity: **critical** breaks the game's central rule or loses cards; **high** makes two stories build incompatibly or store a wrong result; **medium** leaves a case two builders settle differently; **low** is a wording contradiction or a gap with a cheap fix.

| # | Severity | Finding | Decisions |
| --- | --- | --- | --- |
| 1 | critical | The other seat's hand leaks a committed placement, and the next cards of the pile | AD-54, AD-55 |
| 2 | high | Deferred duels: the spine loses at two empty turns in a row, the spec at any second one | AD-54, AD-56, spec CAP-52 |
| 3 | high | Nothing says which turns of an ended duel were revealed: replay, journal, export and the empty-turn share disagree | AD-54, AD-56, AD-57 |
| 4 | high | The view does not carry what the reveal draws, so the strike is recomputed in the browser | AD-54, AD-55, AD-16, AD-30 |
| 5 | high | No story owns the flip of `DuelRules.current`, a duel's version has no stamping moment, and code binds to the literal 3 | AD-52, AD-54, AD-82 |
| 6 | medium | At 0 the spec reveals "what each has placed", the spine only what is committed | AD-55, AD-56, decision 9 |
| 7 | medium | A late acceptance turns the 48 hours into an empty turn for the challenger | AD-56, decision 10 |
| 8 | medium | Both live seats gone: `ForfeitByAbsence` names one loser, the Deferred list a draw | AD-54, AD-56, Deferred |
| 9 | medium | After the one restart, a disconnected seat can lose before its 60 s | AD-56, spec CAP-41 |
| 10 | medium | Five operations reveal or finish a duel and no step is named as the one writer | AD-54, AD-56, AD-57, AD-67, AD-69 |
| 11 | medium | Legality has no named function: `PlaceCards`, the planner and the preview each check lanes, hand and budget | AD-54 |
| 12 | medium | The practice duel's deadline is the bot's, and the deadline rule would close it on the human | AD-54, AD-56 |
| 13 | medium | A repeated `PlaceCards` for a turn already revealed: success or `:turn_over` | AD-54 |
| 14 | medium | Achievements: no ending filter, and a release that offers them without AD-37's backfill | AD-37, AD-57, AD-82 |
| 15 | medium | A trade duel accepted then lapsed at 48 hours: the trade is closed and nothing says what becomes of it | AD-56, AD-67 |
| 16 | medium | `FrozenDeck` with no deck chosen answers "incomplete" for a player whose decks are over budget | AD-52, decision 7 |
| 17 | medium | The switch: `EndSupersededDuel` has no event, and new code can accept a version-2 challenge between the two runs | AD-69, AD-82 |
| 18 | low | Wording contradictions and small gaps (ten items) | several |

---

## 1. Critical: the other seat's hand leaks a committed placement

**Decisions:** AD-54 (the hand, the view), AD-55 (the secret).

**The two units.** Story 57.2 or 58.1 builds the hand from AD-54's definition: "A hand is the first 4 cards of the order not yet placed, refilled to 4 from the order after each revealed turn." Story 58.5 builds the opponent's hand from the view: "The version-3 view gives both hands face up with each card's ATQ, DEF and cost".

**How each obeys and still leaks.** The first half of the definition is a formula over the placements table: the order, less the cards that have a row, first four. Once seat B has committed its turn, its rows exist. A view that applies the formula to B's side shows seat A a hand from which B's one or two committed cards are gone, and in which the next one or two cards of B's pile have appeared. The view rule is obeyed to the letter: it gives no "row of the other seat for a turn not yet revealed", no draw order, no pile "beyond its count". Seat A now knows which cards B plays this turn, how many, and B's next draws, before choosing its own placement. The duel is no longer simultaneous. The same view feeds `DuelPlanner`, so the bot reads the player's cards of the turn whenever the player commits first, against "it can read neither the player's placement of the turn nor a draw order".

The second half of the sentence ("refilled … after each revealed turn") points the right way, but it describes the refill, not what the other seat sees between a commit and a reveal, and no test of "no row leaks" would catch a hand that shrank.

**Rule that closes it:** `DuelView.for(duel, seat)` builds both hands, both pile counts and both sides of the lanes from the replay of revealed turns only; the committed placement of the awaited turn is laid over the committing seat's own view alone, and the other seat's view differs from before the commit by the ready mark and nothing else.

## 2. High: deferred duels lose at two empty turns in a row in the spine, at any second one in the spec

**Decisions:** AD-54, AD-56, decision 10, spec CAP-52.

**The contradiction.**

- AD-56: "A seat with no placement gets an empty turn, and loses the duel when its previous turn was empty too (ending `absence`, AD-54). In a deferred duel that is the whole rule."
- AD-54: `DuelRules::V3` holds as data "the loss at the second empty turn in a row".
- `spec-gameble.md`, Assumptions: "In a deferred duel the second empty turn loses whether or not it follows the first, since the author's answer says "a second one"; live, only two in a row lose (CAP-41, CAP-52)."
- Decision 10: "at the deadline a missing placement is an empty turn, and a second one loses".

**The two units.** The engine story (57.1) reads AD-54 and writes one rule, in a row, in an engine that is pure and never learns the mode: "`start` takes the two snapshots and the two draw orders". The deferred story (59.1) reads CAP-52 and its assumption, and must lose a seat whose empty turns are turns 1 and 3. It cannot get that from `reveal`, so it writes the ending itself, against "the operations, which write only what it returns"; the replay of that duel through the engine then plays turn 3 and a turn 4 the duel never had.

**Rule that closes it:** state one rule in both documents; if the two modes differ, `reveal` takes the absence rule as an argument the operation reads from the duel's mode (`:in_a_row` live, `:any_second` deferred), and no operation decides an absence ending by itself.

## 3. High: nothing says which turns of an ended duel were revealed

**Decisions:** AD-54 (`turn`, the replay, the journal), AD-56 (`ForfeitByAbsence`, `LoseByRemoval`), AD-57 (empty turns, the export).

**The hole.** `turn` is "the turn awaited, or the last one reached once the duel has ended". A duel can end in turn n in four ways:

| Ending | Turn n struck | Rows of turn n may exist |
| --- | --- | --- |
| `points` after turn 4 | yes | yes |
| `absence` at a second empty turn ("the turn not being struck") | no | the present seat's |
| `absence` through `ForfeitByAbsence` (60 s gone) | no | the present seat's, committed in secret |
| `removed` through `LoseByRemoval` | no | either seat's, committed in secret |

The row holds the same `turn` and, for the two middle cases, the same `ending`.

**The units that diverge.**

- *The view's replay and the stored scores.* `ForfeitByAbsence` ends a duel in turn 3 where seat A had placed and seat B was gone. The operation writes scores as they stood after turn 2. The view replays the placements: turn 3 has A's rows and none of B's, which `reveal` reads as B's first empty turn and strikes. The board shows A's turn-3 cards and a higher score than the row: "a board and a history that disagree", which AD-54 claims to prevent. The same happens after `removed`.
- *The journal and the export.* The journal is "per revealed turn"; the export gives "a version-3 duel's revealed placements". Whether A's unstruck turn-3 cards are revealed is undefined: one builder shows them to B on the result screen, another never does.
- *The back-office.* "the share of empty turns (a seat and a turn, up to the duel's `turn`, with no placement row)" counts a turn that was cut by a removal as two empty turns, and counts the turn of a disconnected seat as empty, against the spec ("A disconnected player's turn is never counted empty"). A live duel lost by two empty turns and one lost by 60 s away are both `absence`, so the query cannot tell them apart.
- *The engine as sole writer.* "the operations, which write only what it returns" does not hold for `ForfeitByAbsence` and `LoseByRemoval`, whose endings the engine never returns.

**Rule that closes it:** `game_duels` stores the last turn struck (a `revealed_turn` column, or `turn` redefined as that); only turns up to it are replayed, shown, exported or counted, a row of a later turn is read by nothing, and the loss by lease is an ending of its own (`away`) so that empty turns are counted from the row alone.

## 4. High: the view does not carry what the reveal draws

**Decisions:** AD-54 (the view's content, "rules computed in two places"), AD-55 (the stream), AD-16, AD-30.

**The two units.** Story 58.1 builds the view to AD-54's list: hands, lanes "with each card's DEF left", scores, turn and budget, "the journal (per revealed turn: the cards each side placed and the points each side scored)", the deadline. Story 58.4 builds "A turn resolves lane by lane, and worn cards show after the last lane": for each lane it needs both sides' ATQ and DEF as revealed, the points each way, and each card's DEF before and after. Story 59.2 plays out the last revealed turn when a deferred duel is opened, with no earlier view in the browser.

**How they diverge.** The journal gives points per side, not per lane, and the lanes give DEF after wear only. To draw the strike, 58.4 either recomputes max(0, ATQ less facing DEF), the doubling and the sharing of wear in TypeScript from the previous view (a second engine, live only), or adds fields the list does not name. 59.2 has no previous view at all and needs the board before the turn from the server. The lane's figure at rest has the same problem: the list does not hold it, the spine lets the browser compute it for the preview, and the server-rendered board needs it too, so the figure gets a Ruby formula and a TypeScript one. The doubling of DEF also crosses over: a hand card carries its cataloged DEF (1 to 5), a lane card its DEF left in play units (0 to 10), and the preview must multiply by a value that Deferred lists as tunable per version.

Two further points are open between the same stories: how the pushed view reaches the board (a Turbo Stream that replaces the board erases the uncommitted placement the root controller holds; AD-30's hold would hide "ready" while the player composes), and whether `seen_turn` is written in live and practice duels (if only `SeeDuelTurns` in a deferred duel writes it, a reload of a live duel replays the last turn every time).

**Rule that closes it:** the view gives, for every revealed turn, each lane's two ATQ totals, two DEF totals, the points dealt each way and each card's DEF before and after, and for the board at rest each lane's figure and every card's strike and block in play units, all from the replay; the browser adds a hand card to those figures for the preview and computes no strike, and the stream delivers the view as a `<template>` the root controller applies.

## 5. High: the version in force has no owner on `develop`, no stamping moment, and readers bound to the literal 3

**Decisions:** AD-52, AD-54, AD-82, the Deferred entry "Duel tuning after the lanes release".

**Three holes around one fact.**

- *Who flips `current`, and when.* "`Game::DuelRules.current` the version new duels start under (3 once AD-82's switch has run)". Story 57.3 prices decks under `current`; 57.4 must show 95; `ChallengeFriend` starts duels of `current`; the shooting board is the only board until epic 58 ends, and the shooting play leaves only in 60.6. No story is given the flip. One builder flips it in 57.3 (every version-2 test of a challenge then starts a version-3 duel with no board, and `develop` has no playable duel for three epics); another leaves it at 2 and prices decks with an explicit 3; a third adds a setting, against "no feature flag". Each obeys.
- *When a duel takes its version.* The spine never says which operation writes `rules_version`. `FrozenDeck.for(player, deck_token:)` takes no version, so it can only price under `current`, while it "fails … `:deck_over_budget` when the chosen deck costs more than the budget of the rules version the duel starts under". At the first tuning (version 4), a version-3 challenge still pending is accepted: the challenger's snapshot was checked at version 3's price, the friend's at version 4's, and the duel plays under whichever version the builder of `AcceptChallenge` chose. AD-82 ends open duels at its own switch only; nothing says a later version does.
- *The literal 3.* `PlaceCards` "requires an active version-3 duel"; the checks are "bound to `rules_version = 3`"; "jobs skip a duel of version 1 or 2"; the feats read "`rules_version >= 3`". The spine says a tuning of the price "is a new version" and expects one from the beta's first 200 duels. At version 4 the jobs act on the duel, `PlaceCards` refuses it and no check holds its row. "nothing outside `DuelRules` names `V2` or `V3`" is also not enforced by anything: AD-22's list has no check for it.

**Rule that closes it:** a duel takes `DuelRules.current` when its challenge is created and never changes it; `FrozenDeck.for` takes the duel's version; the deploy step of each new version lapses the challenges pending under the old one; `DuelRules.for(version)` answers the family (`lanes?`) that code and checks bind to (`rules_version >= 3`); and story 57.3 flips `current` to 3, version-2 tests naming their version.

## 6. Medium: at 0, "what each has placed" against "what is committed"

**Decisions:** AD-55, AD-56, decision 9, spec CAP-41.

**The contradiction.** Decision 9 and the spec: "at 0 what a player has placed is revealed, an empty turn included"; the spec separates the two states ("a turn is revealed as soon as both players are ready"). AD-56: "`RevealOverdueTurn` reveals the turn with what is committed. A seat with no placement gets an empty turn"; AD-55: "A placement not yet committed never leaves the browser".

**The two units.** The board story (58.2) leaves cards dragged to lanes in the screen module until the reveal button is pressed. The clock story (58.7) reveals what is committed. A player with two cards on the lanes at 0 gets an empty turn, and loses the duel at the second. Another builder has the browser commit at 0, which the 2 s between the deadline and its job seem made for ("A placement that commits while its turn is still the duel's is in, whatever the clock"), but the spine never says so.

**Rule that closes it:** at 0 the root controller commits the placement it shows, if it holds at least one card, through `PlaceCards`; the server reveals 2 s later with what is committed and plays nothing for a player.

## 7. Medium: a late acceptance makes the 48 hours an empty turn for the challenger

**Decisions:** AD-56, decision 10.

**The hole.** "Deferred: 48 hours from the challenge for the acceptance and the first turn together", and "When one seat has placed by then, the turn is revealed and the other seat's turn is empty." Decision 10 only cancels a challenge "with no placement from either side within 48 hours"; the empty turn is the spine's addition. A friend who accepts at 47 h 59 and places at once gives the challenger one minute for a deferred turn: the challenger's turn 1 is empty, the friend's cards strike unanswered, and under finding 2's spec rule one more empty turn at any time loses the duel. It can be done on purpose. Under the shooting duel the same window ended in a cancellation, never in a penalty.

**Rule that closes it:** the first turn's deadline is the later of the challenge plus 48 hours and the acceptance plus `turn_days`; the duel lapses when neither seat has placed at the challenge plus 48 hours.

## 8. Medium: both live seats gone

**Decisions:** AD-54, AD-56, Deferred ("Both seats absent at once").

**The contradiction.** AD-56: "the turn waits for it until `present_until` plus 60 s, and `ForfeitByAbsence(token:, turn:)` then ends the duel against it". Deferred: "AD-54 ends such a duel as a draw with ending `absence`". AD-54's draw is written for "a second [empty turn] in a row … when it is both seats'", which is `RevealOverdueTurn`'s case, not the lease's.

**The two units.** `ForfeitByAbsence` takes no seat. When both leases have lapsed (both closed the tab, or the cable server was down for a minute during a deploy), one builder ends against the seat whose lease lapsed first, by up to one heartbeat, and the other seat wins a capsule; another ends a draw.

**Rule that closes it:** `ForfeitByAbsence` ends the duel against every seat that has no placement for the turn and whose `present_until` plus 60 s has passed when it runs, and as a draw when that is both.

## 9. Medium: after the one restart, a disconnected seat can lose before its 60 s

**Decisions:** AD-56, spec CAP-41.

**The contradiction.** AD-56 prevents "an absent live player losing before their 60 s", and the spec says "A disconnected player's turn is never counted empty: the duel waits 60 seconds for them". AD-56 also says: "the turn's deadline becomes its return plus 45 s, once per seat and turn …; after that only the stored deadline counts `[ASSUMPTION]`."

**The case.** Seat B's turn 1 was empty. In turn 2 it drops, returns (the restart is used), and drops again 5 s before the new deadline. By "only the stored deadline counts" the turn is revealed, B's turn is empty, it is the second in a row, and B has lost 5 s after disconnecting.

The same paragraph leaves the time of the forfeit open when a seat that placed in turn n stays gone into turn n+1: "waits … until `present_until` plus 60 s" can fall before the new turn's deadline. And the write of the restart has no named owner: today `NoteDuelPresence` rewrites the deadline, re-enqueues the job and publishes `DuelPresenceChanged`, while AD-55 calls it "a housekeeping write that skips other seats".

**Rule that closes it:** in a live turn the clock acts on a seat that has not placed at the later of the stored deadline and that seat's `present_until` plus 60 s, restart or not; the restart moves the stored deadline once per seat and turn, in `NoteDuelPresence`, which then publishes `DuelPresenceChanged` and re-enqueues the deadline job.

## 10. Medium: no single step reveals a turn or finishes a duel

**Decisions:** AD-54, AD-56, AD-57, AD-67, AD-69.

**The hole.** A turn is revealed by `PlaceCards` (58.1), `PlaceBotCards` (58.8) and `RevealOverdueTurn` (58.7, 59.1); a duel is finished by those three and by `ForfeitByAbsence` and `LoseByRemoval`. A reveal must write the scores, the cards out, `turn`, the deadline, the notices of both seats, and enqueue the deadline job, the reminder job, the bot job and the stream job; a finish must grant the capsule, settle or release the stake, reopen the trade on a draw and write the `finished` notices. The engine is one, but the spine names no step that writes its return. Four stories in three epics each write it, and the first one built will not know of the reminder job or the bot job that a later story needs it to enqueue.

**Rule that closes it:** one step of `Game`, `DuelTurns.reveal(duel, seats)`, called by the three revealing operations, is the only writer of scores, cards out, `turn` and the next deadline and the only enqueuer of the turn's jobs, and one step, `DuelTurns.finish(duel, seats, ending:, against:)`, called by it and by `ForfeitByAbsence` and `LoseByRemoval`, is the only writer of a result, a capsule and a settlement.

## 11. Medium: legality has no named function

**Decisions:** AD-54.

**The hole.** The engine's named functions are `start` and `reveal`. `PlaceCards` "writes what the engine accepts, refusing `:turn_over`, `:no_card`, `:too_many_cards`, `:card_not_in_hand`, `:lane_full` and `:over_turn_budget`"; `DuelPlanner` must list legal placements; the preview shows "the budget left" and a full lane. Three stories (58.1, 58.8, 58.2) each write the lane count (cards out free a place, the turn's first card counts for the second), the hand and the budget.

The planner has a second problem. It reads `DuelView.for` the bot's seat and has "a look ahead that counts wear", so it must run `reveal` on a board, but an engine state comes only from `start`, which "takes the two snapshots and the two draw orders". The builder either hands the planner the replayed state, draw orders included, or writes a second strike in the planner.

**Rule that closes it:** `DuelRules::V3.refusal(board, hand, turn, cards)` returns nil or the code and is the only legality check, read by `PlaceCards`, `PlaceBotCards` and the planner; the engine's board (lanes, wear, scores) is a value apart from the piles, `reveal` needs no draw order, and the view hands the planner that board.

## 12. Medium: the practice duel's deadline is the bot's

**Decisions:** AD-54, AD-56.

**The two units.** Story 58.8 sets `move_deadline_at` to the turn's opening plus 1 s: "the bot's placement is due 1 s after the turn opens". Story 58.7 builds `DuelDeadlines.settle` to AD-56: "At the deadline `RevealOverdueTurn(token:, turn:)` reveals the turn with what is committed. A seat with no placement gets an empty turn". No sentence excepts practice there; "the human has no clock" sits two bullets above. Built to the letter, a practice duel closes its turn on the human 3 s after it opens, and the second such turn ends it.

Also open: a practice duel has no ending for a human who walks away, so its seat holds the one practice seat for good and the sweep reloads it every 10 s (the code's `StartPracticeDuel` hands the open duel back, which the spine does not say); and what the sweep does once the bot has placed.

**Rule that closes it:** in a practice duel the deadline is the bot's alone: `settle` re-enqueues `DuelBotJob` while the bot has no row for the turn and does nothing else, `RevealOverdueTurn` and `ForfeitByAbsence` refuse a practice duel, and `StartPracticeDuel` returns the practice duel still open.

## 13. Medium: a repeated `PlaceCards` for a turn already revealed

**Decisions:** AD-54.

**The contradiction.** "Under the duel lock it requires an active version-3 duel whose `turn` is the one submitted and a seat with no row for it" and "A repeat for a turn the seat has already placed returns the stored placement as success and writes nothing."

**The case.** The second seat's placement always completes the turn, so `turn` has moved on (or the duel has finished) when its lost answer is retried: the commonest retry meets the first sentence (`:turn_over`) and the second (success). The spine also does not say whether a repeat with other cards is a repeat; answered as success, the browser believes its new cards are in.

**Rule that closes it:** `PlaceCards` looks first for the seat's rows of the submitted turn and returns them as success whatever the payload and the duel's state; only then does it check the state and the turn.

## 14. Medium: achievements without an ending, and without a backfill

**Decisions:** AD-37, AD-57, AD-82.

- *The ending.* The feats read "the player's wins ended `points`"; the achievements sentence has no such filter: "a win with none of the player's cards out reads the seat's `cards_out` column, a win by one point the scores". A win by the opponent's absence in turn 1 has 0 cards out, and its stored scores can stand one point apart in either direction. The spec's assumption settles it ("read duels that ended on points after their four turns"); the spine does not carry it. `DuelBalance`'s mean score and mean gap have no stated filter either.
- *The backfill.* AD-37: "A release that adds achievements runs the backfill as a data step of its deploy, before the new code takes traffic, so no live grant announces history as new". AD-57: "None has been granted, so nothing is backfilled or revoked." The code withholds every duel achievement (`OFFERED = CATALOGUE.reject(&:duel?)`), and the spec counts shooting duels for the counting ones. The release that offers them meets players who already have wins, and AD-82's step 3 lists no backfill: either a live grant toasts history at the next duel, or the builder adds a step the release order does not name. The spine also never says which release offers them.

**Rule that closes it:** the three restated metrics read wins ended `points`; the release that first offers the duel achievements runs `BackfillAchievementsJob` in its data step, and AD-82 says whether that release is 1.5.0.

## 15. Medium: a trade duel accepted, then lapsed at 48 hours

**Decisions:** AD-56, AD-67.

**The hole.** `AcceptChallenge` "moves that reservation to the stake and closes the trade (`duelled`)". AD-56 then lapses "a deferred duel whose first turn has no placement from either seat at the 48 hours (`lapsed`, no result, no reward, stakes released, AD-67)". AD-67 covers "Every end before the start" and says "A refusal or a lapse leaves the trade open at its terms", which was written for a lapse before acceptance; a draw "reopens the trade at its terms". For this lapse the trade is already closed: one builder releases both sides and leaves the trade `duelled`, so the proposal is gone and can never be duelled again; another reopens it as a draw does. AD-82 settles the same question for its own case only ("a trade duel under way closes its trade `cancelled`").

What the lapse leaves on the row is also open. The code's `end_challenge` clears `started_at` and `first_caller` to satisfy the version-2 check, which is an equality; `game_duels_started_v3_check` is described as an implication ("an active or finished duel has …"). A builder who copies the version-2 shape makes the database refuse the lapse.

**Rule that closes it:** a deferred duel that lapses after its acceptance keeps `started_at`, its snapshots and `turn` 1, and settles its stake as a draw does; `game_duels_started_v3_check` is an implication.

## 16. Medium: `FrozenDeck` with no deck chosen, and only over-budget decks

**Decisions:** AD-52, decision 7, story 57.5 ("its owner sees why").

**The hole.** "the chosen deck, else the player's most recently changed deck that is complete and within budget. It fails `:deck_incomplete`, and `:deck_over_budget` when the chosen deck costs more than the budget". With no deck chosen (a live acceptance, practice) and every complete deck over budget, the letter answers `:deck_incomplete`: the player is told a complete deck is incomplete. AD-82 makes the case likely on the day of the switch ("a recipe the collection can no longer field keeps its rows").

A neighbour: `EffectiveDeck` replaces a lost edition by one "that keeps the deck within budget, else an empty place", so a deck over budget that also lost an edition reads as incomplete, and `PlayerDecks.listing` prices seven cards.

**Rule that closes it:** with no deck chosen, `FrozenDeck.for` fails `:deck_over_budget` when the player has a complete deck and none within budget, and `:deck_incomplete` only when no deck is complete; `EffectiveDeck` replaces a lost edition by the lowest owned one whatever the budget.

## 17. Medium: the switch's operation has no event, and the gap between its two runs has no guard

**Decisions:** AD-69, AD-82, AD-10.

- `EndSupersededDuel`, `RetireSeum` and `RebuildGameDecks` are operations that change state, so each publishes one event, and none is named. The story of the deploy task (60.5) picks one; the story of the pushes (59.3) maps events to pushes. If the first reuses `DuelChallengeLapsed`, every player with an open deferred challenge gets a push and a `lapsed` bell line at the deploy, beside the announcement; if it publishes a new event, nothing deletes the `your_shot` lines unless it also calls `DuelNotice.follow`.
- "The step is run once more after the new code takes traffic, to end a version-2 duel the old code started in between." Between the two runs the new code serves a version-2 challenge the old code sent. `AcceptChallenge` "draws each seat's draw order …, sets `turn` to 1": on a version-2 row that either violates `game_duels_version_2_check` (no shooter, no lives) or starts a duel no code can play, since the shooting play leaves in the same release.
- Step 1 lists `forfeited_by` among the columns to contract and notes that it "is still read by the version-1 result screen and one achievement metric" (`margin_wins` in the code). The metric is rewritten in epic 60, the contraction runs before epic 57, and no step is given the removal of those two readers.

**Rule that closes it:** `EndSupersededDuel` publishes `Game::DuelSuperseded`, deletes the duel's notices and sends no push; every duel operation refuses a duel whose `rules_version` is not `DuelRules.current` with `:superseded`; and step 1 says which story removes the readers of `forfeited_by`, or leaves the column to step 5.

## 18. Low: wording contradictions and small gaps

1. **AD-54 against AD-55, the refusal.** AD-54 lists `RefuseChallenge` among the operations of which "Each locks as AD-10 says, checks the state, raises `move_number` and publishes one event"; AD-55: "A refusal changes nothing the challenger's seat can observe: no `move_number`, no broadcast, no notice". Rule: the sentence of AD-54 excepts `RefuseChallenge`.
2. **`SeeDuelTurns` and `RemindDuelTurn`.** The same sentence makes `SeeDuelTurns` raise the duel's revision and publish, which re-renders the other seat's board for a private mark; `RemindDuelTurn` is "a housekeeping operation" that "publishes `Game::DuelTurnReminded`", while AD-10 says "housekeeping writes … publish none". Rule: `SeeDuelTurns` is a housekeeping write on the seat with no event and no `move_number`; `RemindDuelTurn` is an operation.
3. **AD-55, the lease.** "the clock reads no lease off a live seat, and in a live turn it reads the lease of each seat that has not placed" contradicts itself; the first half means a seat that is not live. Rule: say "off a deferred or practice seat".
4. **AD-57, "the seat's `cards_out` column".** The columns are `game_duels.challenger_cards_out` and `opponent_cards_out` (AD-54); `game_duel_seats` has none. Rule: name the two columns.
5. **Equal `move_number`.** "the screen drops an older one": a stream job that renders late delivers the reveal twice, beside the answer of the POST. Rule: the screen drops a view whose `move_number` is not greater than the one shown, and anything a seat must see changes `move_number`.
6. **The first live turn.** "45 s a turn, counted from the previous reveal's commit plus the reveal's staging time" says nothing of turn 1, which follows no reveal; and for a deferred duel `AcceptChallenge` leaves the deadline's time unchanged, so a builder who enqueues a job only when the deadline moves leaves turn 1 to the sweep (the job queued at the challenge carries turn 0). Rule: turn 1 of a live duel is due 45 s after the acceptance commits, and `AcceptChallenge` always enqueues the deadline job of turn 1.
7. **AD-53 and decision 21.** The proposal records that "ATQ and DEF show only on duel and deck screens" and asks to settle the drift from the code; AD-53 still says "Every card face, the card detail, the deck editor, the duel snapshots and the bots read these columns", and the map row of CAP-39 says "every card face, card detail". The card component draws them only when asked (`if duel`). Rule: bring AD-53 and the row in line with the code, and name the cost of decision 20 as a variant of the one card component.
8. **CAP-59's table.** The spec wants "each deck style's win rate against the others"; `DuelDeckShapes` returns, "for each seat's snapshot", its totals "with the duel's result for that seat", which cannot pair a style with the style it faced. Rule: one row per duel with both shapes and the result.
9. **CAP-51's figures.** The spec lists "players' win rate against the bot" and a table for practice duels; AD-57's `DuelBalance` reads "practice apart" and names neither. Rule: add the practice table and the win rate against the bot to `DuelBalance`.
10. **The reply of the absent seat's opponent.** The view's list holds "the deadline" but not that the turn waits for a seat that is away, nor until when (the code has `away_until`); the countdown of the present seat passes 0 with no explanation. Rule: the view gives, for a live turn that waits, the seat awaited and the time its absence ends.

---

## Section 4.2 and the 21 decisions

**Section 4.2:** every edit is applied. One difference of wording is a sound choice, not a gap: the proposal has the deploy task "mark" stored decks over budget; AD-82 only reports them and AD-52 derives the mark at each read ("nothing stores that mark"), which also covers a deck saved by the old code between the task and the new code.

**Decisions of Section 6:** 1 to 8, 11, 15 and 17 to 20 are carried as accepted. The spine departs from, or leaves open, three:

- **Decision 9** ("at 0 what a player has placed is revealed"): finding 6; and its "60 seconds disconnected loses": finding 9.
- **Decision 10** ("a second one loses"): finding 2; its 48 hours gain an empty turn the decision does not hold: finding 7.
- **Decision 21** (settle the drift from the code): done for stakes and the 30-second shot, not for ATQ and DEF on card faces: finding 18.7.

Decisions 12, 13, 14 and 16 are UX rules the spine rightly leaves to `EXPERIENCE.md`.

## What holds under attack

- The key on duel, turn, role and position refuses a second submission without reading `move_number`, and the key on duel, role and card index refuses a card placed twice, whatever the operations do.
- `PlaceCards` against `RevealOverdueTurn`: both take the duel lock and recheck `turn`; either order gives one reveal.
- A legal placement always exists (a card costs at most 16 against a budget of 23, and nine places hold eight cards), so no seat is ever forced into an empty turn.
- Legality reads the seat's own side only, so a refusal code tells nothing of the other seat's placement.
- The over-budget mark is derived, so no window of the deploy can leave it stale.
- Reusing `challenger_draw_order` and `opponent_draw_order` works: they are `bigint[]`, read by `Duel#draw_order`, and the version-1 engine is their only other reader.
- `game_duels_version_3_check` and `game_duels_started_v3_check` name no column of version 2, and no global check of `game_duels` blocks a version-3 row once the score check is replaced.
- The job arguments change meaning (a move number becomes a turn) without harm: an old job finds a version-2 duel and stops, and a new job read by old code finds a duel that is not shooting.
