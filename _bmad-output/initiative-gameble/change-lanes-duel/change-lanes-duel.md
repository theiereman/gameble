---
title: "Sprint Change Proposal: the lanes duel replaces the shooting duel"
date: 2026-12-08
status: approved
approved: 2026-12-08
scope: major
trigger: ../forge-duel-lanes/forge-duel-lanes.md (hardened with the author, 2026-12-07 and 2026-12-08)
---

# The lanes duel replaces the shooting duel

Written while the author was away, then approved by the author on 2026-12-08 with every recommended answer of Section 6 (see "Author decisions").

## 1. Issue summary

The shooting duel (rules version 2, epics 49 to 53) is in production since v1.4.5 (2026-12-04). Three of its first players said the same thing: the shot is always "the lowest DEF", the result feels random, and the game could play itself. The real engine agrees (`forge-duel-lanes/sims/duel_skill_sim.rb`, 2,000 duels): a player who computes its shot beats one who shoots at random only 58 %, "always the lowest DEF" equals the computed play, and the less likely side still wins 28 % of replayed duels. No variant of the shooting duel gives choice, an open deck meta and a neutral first shooter together (forge, "The shooting duel").

One of those players proposed lanes. The author had a lanes duel mocked up, played it, and decided its rules over two days (forge, "Decided by the author"):

- 3 lanes, 4 turns. A deck of 8 cards, shuffled; a hand of 4, refilled from the deck. Each turn both players place 1 or 2 cards in secret, within the turn's budget (23, 23, 24, 24), then the cards are revealed together. At most 3 cards a side in a lane. Cards stay and strike every turn.
- A lane deals max(0, its ATQ total minus the facing DEF total). DEF counts double in play. A card loses the DEF it blocks with; the cards of a lane share a blow one point at a time, from the card nearest the centre; a card at 0 DEF is out of the duel.
- No life and no KO: each side scores what its lanes deal, and the higher score after 4 turns wins; equal scores are a draw. There is no dice roll, no first player, and no seum.
- A card costs its ATQ plus 1, 2, 4, 5 or 6 for a DEF of 1 to 5; a deck costs at most 95. This price is "good enough" for a beta and is to be adjusted from production data.
- The board: a lane sums up as one figure and one colour; one bar pulled to the side that leads; no text that does not help understanding; a phone board that scrolls as rarely as possible; animations that snap.

Evidence for the price (`forge-duel-lanes`, "The price of a point of DEF"): on the 30 real collections of 40 cards or more exported from production on 2026-12-08, under today's price (ATQ + DEF, budget 90) the all-attack deck wins 13 % against the best deck; under the chosen price every one of five deck styles wins 36 to 49 % against the best. Production holds 12,434 cards and 38 players with cards, whose median collection is 2,337 cards: nearly every player can build any deck.

The author's direction on timing (2026-12-07): "we will probably go with the lanes"; a change of mode happens once and for all, so players try the mockup before the live duel is replaced. On 2026-12-08 the author asked for the next steps (this proposal, the spec, the tickets) to be run in a row.

Playable mockup: https://claude.ai/artifact/KPkU82gHPfpxmn3P1dAoCd (source `forge-duel-lanes/mockup/Main.dc.html`).

## 2. Impact analysis

### Epic impact

| Epic | State | Impact |
|---|---|---|
| 42, 43 (Top Trump stats, decks of 12, live duel) | done, 1.4.0 | None: already replaced by 49 and 50. |
| 44 · duel-capsule-record-and-achievements | done, 1.4.0 | Its achievement list is the one to redefine (three conditions lose their object). |
| 45 · duels-alpha | done, 1.4.0 | Stands: the rules version and the back-office page are reused. |
| 49 · duel-values-and-decks-of-8 | built, in v1.4.5; 49.8 (hitl) unmarked | Superseded in part: 49.4 (recipes, "shields first", cost), 49.5 ("Coût n / 90"), 49.6 (reorder, budget). ATQ and DEF values, decks of 8 and their storage stand. |
| 50 · the-shooting-duel-live-and-practice | built, in v1.4.5 | Obsolete as the played mode: the version-2 engine (kept to read history), the board, the aiming, the per-shot clock. Challenges between friends and the practice duel stand as capabilities. |
| 51 · deferred-duels | built, in v1.4.5 | Superseded in part: days per shot, first shot within 48 hours, unseen shots played out, "your shot" notices and reminders. |
| 52 · stakes-double-or-nothing-and-seum | built, in v1.4.5; 52.6 (hitl) open | 52.7 (seum) obsolete. Stakes, double or nothing and the trade duel stand: they need only a winner or a draw. 52.6 stands. |
| 53 · duel-beta-rewards-record-and-release | partly built; 53.3, 53.8, 53.9 (hitl) open | Capsule and record stand. 53.2 in part (Plus beau coup, wins at 1 life). 53.4 and 53.5 (measures, export) to redo on placements. 53.3 (achievements) to rewrite before anyone holds one. 53.8 is pointless as written. 53.9 (contract release) still valid and to extend. |
| 54 to 56 · squads and squad wars | planned, 1.5.x | Stand: they count duels won. Their `after` names "the version-2 duel". |
| New: four epics, 57 to 60 | | Section 4.4. |

`tickets.py status` shows most entries of 49 to 53 as `planned` because their builds left no plan file it can read; git and the tags are the evidence that they shipped.

### Artifact conflicts

- **Spec.** CAP-40 (ordered queue, shields first, three recipes), CAP-41 (shots, hit chance, riposte, life, 8 seconds per shot, three passed turns), CAP-42 (Plus beau coup, wins at 1 life, the seum gauge), CAP-43 (seum in matchmaking), CAP-50 (the bot), CAP-51 (the measures), CAP-52 (days per move, first shot, playing out the last shot), CAP-54 (seum, whole), the constraints "Honest odds", "Launch scope" and "Platforms", the non-goal that excludes "an energy or comeback gauge", the duels beta success signal, three assumptions, one open question, `duel-rules.md` (most of it), `achievements.md` (three conditions), `later-roadmap.md` (one line). Nothing in the spec asks for the record of deck shapes the author wants.
- **Architecture.** AD-54 (shots, roll, lives, first shooter, endings) is contradicted at its core, while its frame stands: frozen deck snapshots, a rules version per duel, "any change is a new version", a pure engine that replays, one view as the only way out. AD-52 (cost formula, budget 90, queue order) and AD-56 (one seat awaited per move) need amending. AD-57 loses its two shot feats and its shot figures, and gains the deck-shape record. AD-68 (seum) retires. AD-55, AD-67, AD-69, AD-75 stand. A new release order is needed beside AD-70.
- **UX.** In `EXPERIENCE.md` the duel board, aiming, impact, time and absence, result, deck editor, and flows 11 and 14 are to replace; about 25 other passages are to amend (seum gauges, "/ 90", "your shot", K.-O. wording, the copy deck rows 193 to 199, the accessibility floor of duels, the focus table). In `DESIGN.md` the duel board, aiming, impact, result and deck editor entries are to replace, and the colour rule "Neither colour is ever a fill there" is contradicted by the score bar. The documents describe no lanes screen at all.
- **The code has drifted from the documents already**, apart from this change: stakes left the challenge sheet on 2026-12-03 (they exist only through trades), a live shot lasts 30 seconds and not 8, ATQ and DEF show only on duel and deck screens, and several operations the architecture names do not exist (`LaunchDuel`, `WithdrawChallenge`, `SwapDeckCard`). The spec and architecture edits should be made from the code.

### Technical impact

Size of what exists (domain `game`, web layer, frontend):

| Area | Files, lines | Fate |
|---|---|---|
| Rules engine, moves, bot, view (`DuelRules::V2`, `DuelShooting`, `Shoot`, passes, `DuelPlanner`, `DuelView`) | about 15 files, 700 lines | Replaced by a version-3 engine; version 2 kept to read finished duels, as version 1 is. |
| Challenges, seats, streams, stakes, capsule, record, notices | about 45 files, 1,400 lines | Kept. The clock and the deferred agenda are adapted: two seats are awaited in one turn. |
| Decks (`DeckBuilder`, `EffectiveDeck`, `FrozenDeck`, `SaveDeck`, editor) | 32 files, 710 lines | Kept; the cost formula (written in four places) and the budget change; the order of the queue loses its meaning. |
| Board on the frontend (`duel.ts`, impact, lives, motion, reticle, clock) | 11 files, 1,678 lines of TypeScript; about 3,000 lines of CSS | Replaced. This is the bulk of the work. |
| Views, presenters, locales (`duels.shooting.*` 117 keys, `seum`) | 47 views; 279 `duels` keys | Board, journal and result partials replaced; hub, challenge sheets and trade duel screens kept. |
| Tests | 50 Ruby files, 5,196 lines; 7 system files; 6 vitest files | The engine, board and shot tests are rewritten. |

What the data model cannot hold today:

- `game_duel_shots` is one row per move with one shooter and required lives, hit, damage and riposte. Two secret submissions a turn, each of one or two placements with their lane and order, need a new table. The board, the wear of each card and the scores can be replayed from the placements, since nothing is rolled.
- `move_number` is both the turn guard and the staleness key: the second seat's submission of the same turn would be refused. A key per turn and per seat is needed, and the view must show a committed placement to the other seat as "ready" only.
- `game_duels_scores_check` caps each score at 10 for every rules version; lanes scores have a median near 48.
- The hand is today the first four cards of the deck's stored order, and a seat sees its own queue. The lanes duel needs an order drawn by the server for each seat, which neither seat sees ahead.
- A deck is checked against the budget only when it is saved. A stored deck that passes 95 under the new price would still be frozen into a duel: a deck whose eight cards have a DEF of 3 or more gains 8 points of cost for 5 of budget.
- There is no feature flag: the two modes cannot run side by side without building one.

The previous change of rules (version 1 to 2) gives the pattern: new tables and columns with checks per version, a deploy task that ends the open duels of the old version with no result, finished duels kept readable, the old play deleted by one mechanical story, and a later contract release, which has still not happened: the alpha's leftovers (`game_duel_rounds`, `game_duel_stats`, six columns on `game_duels`) are still in the schema.

## 3. Recommended approach

**Direct adjustment: the lanes duel is rules version 3, built beside version 2 and switched on once.** No rollback (the version-2 duel keeps running until the switch) and no reduction of scope: the capabilities around the duel (challenges, deferred play, stakes, capsule, record, practice) stay.

- It follows the architecture's own rule (AD-54, "any change is a new version") and the path already walked once from version 1 to 2.
- It matches the author's direction: one change of mode, after players have tried the mockup. No feature flag is built; the work lands on `develop` and no release is cut until the four epics are done, as for the duels beta.
- The price is data of the rules version. A later tuning from production data is a new version number, so the record of deck shapes and winners reads per price.

Considered and not recommended: running both modes side by side behind a flag (it doubles the board, the clock and the copy to maintain, and the author wants one switch); tuning the shooting duel instead (the forge measured it: no variant fixes choice, deck meta and first shooter together).

Effort, by analogy with epics 49 to 53 (five epics, about 35 stories, built by sequential agent loops in two days on 2026-12-02 and 03): four epics, about 30 stories, the board being the largest and the riskiest. Risks: the phone board (the mockup scrolls under 726 px of height and the documents require 320 × 568); accessibility, which the mockup does not meet (Section 4.3); decks that pass the budget at the switch; deferred duels now awaiting two players at once; a bot ported from a mockup.

## 4. Detailed change proposals

### 4.1 Spec (`spec-gameble/`)

| Where | Today | Proposed |
|---|---|---|
| CAP-40 | "A deck is 8 cards the player owns in an ordered queue… within the budget of `duel-rules.md`"; "shields first"; "a swap within budget or a move in the queue" | A deck is 8 cards the player owns, a game at most once, within the budget; no order (the deck is shuffled at each duel); the three game recipes are redefined under the new price. |
| CAP-41 | Intent: "taking shown odds knowingly…"; a shooter aims one hand card at one of three front cards; the duel ends at 0 life; 8 seconds per shot; a third passed turn loses | Intent: choosing where to put strength, read against an opponent who chooses at the same time. The rules of Section 1. The challenge bullet (60 seconds to accept, one live duel, friends only) and the freeze bullet stay, without "seum". The turn clock per decision 9. |
| CAP-42 | "Plus beau coup… and their wins at 1 life"; "beside the seum gauge" | Two lanes feats per decision 4; no seum gauge. Capsule, record and head-to-head unchanged. |
| CAP-43 | "seum (CAP-54) may then feed matchmaking" | Clause removed. |
| CAP-50 | "The bot plays as the planning player of the simulations, never reading the player's queue… in the best order rule for that deck" | The bot plans on the board as it stands before the turn, never reading the player's placement of the turn nor either draw order. |
| CAP-51 | first shooter's win rate, KO and draw shares, average shots, passed turns, long shots, own riposte | Per rules version: duels played, draws, mean score and mean gap, the share of empty turns, wins by absence; and a table of deck shapes (ATQ total, DEF total, cost) against results. |
| CAP-52 | "1, 2 or 3 days per move"; "no first shot within 48 hours is cancelled"; "Opening the duel first plays out the friend's last shot" | 1, 2 or 3 days per turn, for both players at once; a challenge accepted with no first placement from either side within 48 hours is cancelled; opening the duel first plays out the last revealed turn. |
| CAP-53 | "A challenge may carry a stake" | Brought in line with the code (stakes are set through a trade), independent of this change. |
| CAP-54 | the seum | Removed. |
| New capability | none | The record of the shape of each deck played and of who won, per rules version, read in the back-office, so that the price can be adjusted. |
| Constraint "Honest odds" | "the hit chance shown in a duel is the true chance… balance is tuned through life, the front row, the budget, the riposte and the card numbers, never the roll" | Nothing is rolled in a duel: the shuffle of each deck is the only chance, and it is drawn by the server. Balance is tuned through the price of a card and the budgets, each tuning being a new rules version. |
| Constraint "Launch scope" | lists CAP-39 to CAP-42 and CAP-50 to CAP-54 | The lanes duel replaces the shooting duel; CAP-54 leaves the list. |
| Constraint "Platforms" | "On every size the interface is never scaled: pages scroll and reflow by width, and the duel has its own landscape layout" | Exception: the duel board fits the screen without scrolling (decision 12 sets from which size). |
| Non-goals | "Battle modes other than the duel of CAP-41: […] an energy or comeback gauge" | Reworded: the turn budget is part of the duel; still no comeback gauge. |
| Success signal, duels beta | first shooter at 48 to 52 %, draws near 2 %, own riposte share | At least 5 players with 5 lanes duels each; no deck style above 60 % against the others over 200 duels in the back-office table, else the price is tuned. |
| Assumptions (lines 571, 574, 580), open question "Riposte feel" | first shot, spending a full seum gauge, 8 seconds | Rewritten or removed; new open questions: the end of a duel without a KO, the clock. |
| `duel-rules.md` | header, Decks ("ATQ + DEF… 90", "Shields first"), "A duel", "Time and absence", "Seum", "Reward and record", "Practice duel" | Rewritten around Section 1; the simulation paragraphs point at the forge's measures. |
| `achievements.md` | "Destroy a Légendaire card with a Commune card", "Win a duel by KO without losing a card", "Win a duel with 1 life left" | Per decision 5. |
| `later-roadmap.md` line 40, front matter `sources` | seum; no forge | Line removed; the forge added. |

### 4.2 Architecture (`architecture-gameble.md`)

- **AD-54, amended.** Rules version 3 is the lanes duel. A duel stays its two frozen deck snapshots plus its moves, replayed by one pure engine (`DuelRules::V3`); a move is a seat's placement of a turn: one or two cards, each with its lane and its order in the lane. The engine holds the turn budgets, the price, the doubling of DEF, wear and the scores; nothing is rolled. The server draws each seat's draw order when the duel starts and stores it; no view shows either order ahead. `DuelView` stays the only way out and shows a seat the other seat's placement of the current turn as "ready" only, until both are in. Version 2 stays readable through its own view, as version 1 does. `DuelRules.for(version)` becomes the single entry: today `DuelRules::V2` is named directly 60 times.
- **A new table for placements**, with a unique key on duel, turn and seat, and checks bound to `rules_version = 3`; the scores get columns or a check that does not cap them at 10. The staleness key of a submission is the turn and the seat, not `move_number`.
- **AD-52, amended.** A card's cost is a function of the rules version, written once and read by the deck builder, the bot's deck, the challenge view and the editor; the budget too. The order of a deck's cards carries no meaning. A deck is checked against the budget when it is frozen into a duel as well as when it is saved (decision 7).
- **AD-56, amended.** One deadline per turn, awaited from both seats. At the deadline a seat's placement is whatever it has committed, possibly nothing (decision 9). The disconnection rule stands.
- **AD-57, amended.** The capsule stands. The two feats are per decision 4. The back-office figures and the export read placements. The deck-shape record is read from the stored snapshots joined to the results, per rules version: no new table (decision 15).
- **AD-68, retired.** The gauges are deleted at the switch; `game_duel_seum` leaves in the contract release.
- **AD-69, amended.** A deferred turn's notice says "your turn" to each seat until it has placed.
- **A new decision, the release order of the lanes duel**, beside AD-70: contract the alpha's leftovers first (ticket 53.9); expand for version 3; deploy with a task that ends open version-2 duels (decision 3), deletes the seum gauges, rebuilds the three game decks and marks stored decks over budget; delete the shooting play in one mechanical story; contract the shots later.
- **The capability table**: CAP-54 leaves; the new capability maps to AD-57.

### 4.3 UX (`ux-gameble/EXPERIENCE.md`, `DESIGN.md`)

To write, since the documents describe no lanes screen: the board at rest; placing (drag, or select then lane; taking a card back; a full lane; the projected stretch of the bar; the reveal button; the two error lines); waiting in a live duel when one side has placed; reveal and strike (order of lanes, the two blows of a lane, the reduced-motion form of each effect); wear (when the worn figure shows, a card going out, its place freed); the end and the result (no KO; "aux points"; a draw; then pot, capsule, head-to-head, rematch, feedback); the opponent's hand; the journal; the deck editor under the new price and without order; the phone board; the deferred lanes duel; the clock; the rules text of "Comment ça marche"; the record lines.

To replace or amend: the passages listed in Section 2, from the Component Patterns of duels (`EXPERIENCE.md` 459 to 489) to flows 11, 14, 15 and 16, the copy deck rows, the accessibility floor of duels and the focus table; in `DESIGN.md` the duel entries 1357 to 1385 and the colour rules 666 to 670.

What the real board must meet and the mockup does not (it is a mockup; these are requirements for the build, each from the documents):

- Every action works with the keyboard; the hand is a toolbar with a roving tab stop; every drag has a way without dragging. The mockup's cards listen to the pointer only.
- Colour is never the only signal: a worn DEF is shown by colour alone in the mockup. No text is dimmed by opacity: an out card is the whole card at 30 %.
- Under reduced motion nothing shakes, flashes, blinks or loops, and nothing blinks faster than once a second: the projected stretch and the selection halo blink every 0.4 second.
- One sentence per event for screen readers, in a polite status line apart from the banner: the mockup announces each lane half a second apart.
- Focus is never left on `body` when a card leaves the board.
- Touch targets of 44 × 44 CSS px, 8 px apart; no meaningful text under 10 px; text in rem. The mockup has 8 px labels and 28 px header buttons.
- No information only in a tooltip (the draw pile's thumbnails use `title`).
- Server HTML without `style` attributes and no markup built in script: the mockup positions every card inline, so the board's layout must come from classes and custom properties set by the controller.
- Tokens only: the lane's red and the bar's fills are not tokens today.

### 4.4 Epics and stories (for `bmad-ticket`)

**Existing epics**

- 49.4, 49.5, 49.6: superseded in part by epic 57 (recipes, cost display, order).
- 50.1 stays as the reader of finished version-2 duels; 50.3, 50.4 and the per-shot part of 50.6 are superseded by epic 58.
- 51.1 to 51.4: superseded in part by epic 59.
- 52.7 (seum): obsolete, removed by epic 60.
- 53.3 (achievements, hitl): rewritten in epic 60. 53.8: cancelled, replaced by epic 60's release ticket. 53.9 (contract release): kept, and to run before epic 57's migrations.
- 54 to 56: `after` reworded from "the version-2 duel" to the duel in force.

**New epic 57 · the-lanes-rules-and-decks-at-the-new-price**

1. **The lanes rules engine plays a duel from its placements.** A pure version-3 engine: budgets, the price, DEF doubled, wear shared from the centre, scores, the end after 4 turns; the mockup's `check.mjs` cases become its tests; replay gives the same board and scores.
2. **A duel stores each seat's placements and draw order.** The placements table, the checks bound to version 3, scores no longer capped at 10, the draw order drawn and stored by the server at the start.
3. **A card's cost and the deck budget come from the rules in force.** One cost function and one budget, read by the builder, the bot's deck, the challenge view and the editor; "90" leaves the error strings.
4. **The deck editor builds 8 cards within 95, without order.** The move controls and the "FRONT" marker leave; the cost of each card shows; the line for the first turn's budget.
5. **A deck that passes the budget cannot enter a duel, and its owner sees why.** Checked at the freeze; the deck list marks it; decision 7.
6. **The three game decks are rebuilt under the new price.** Decision 8.
7. **Refactor sweep.**

**New epic 58 · the-lanes-board-live-and-practice**

1. **A player places cards and both placements are revealed together.** The operation for a placement, the "ready" state the other seat sees, the reveal when both are in, the seat streams.
2. **The board shows three lanes, the two sides and the score bar.** Desktop, from server-rendered templates; a lane's figure; the segmented bar and its projected stretch; the turn and the budget.
3. **The board fits a phone without scrolling.** Each side pinned, the centre adapting; decision 12.
4. **A turn resolves lane by lane, and worn cards show after the last lane.** Strike, the two blows of a lane, wear, a card going out, the snap of the bar; the reduced-motion form.
5. **The opponent's hand and the journal.** Decision 11; the journal as one line a turn.
6. **The duel ends on points and shows its result.** The result screen with pot, capsule, head-to-head, rematch and feedback; a draw.
7. **The turn clock and absence in a live duel.** Decision 9.
8. **The practice bot plays the lanes duel.** Decision 19.
9. **The board is playable with the keyboard and a screen reader.** The requirements of Section 4.3.
10. **Refactor sweep.**

**New epic 59 · deferred-lanes-duels**

1. **A deferred lanes duel awaits both players each turn.** Days per turn, the deadline, the first placement within 48 hours; decision 10.
2. **Opening a deferred duel plays out the last revealed turn.**
3. **The Duels screen, the bell and the pushes say whose turn it is.** "Your turn" for each seat until it has placed; the reminder.
4. **Refactor sweep.**

**New epic 60 · the-lanes-duel-record-measures-and-release**

1. **The record carries over and shows two lanes feats.** Decision 4.
2. **The duel achievements are restated for the lanes duel.** Decision 5; still withheld until the release.
3. **The back-office shows how lanes duels play, and the shape of the decks that win.** The CAP-51 figures and the deck-shape table, per rules version; decision 15.
4. **The export lists a duel's placements.**
5. **Open shooting duels end at the switch, and players are told.** The deploy task, stakes released, the announcement; decision 3. The seum gauges are deleted.
6. **The shooting play leaves the code.** One mechanical story: the version-2 moves, board, aiming, seum and their locales and tests; the version-2 reader stays.
7. **The author ships the lanes duel (HITL).** On staging with two accounts on a phone and a desktop; the release order of Section 4.2.
8. **The contract release after the lanes duel (HITL).** `game_duel_shots`, `game_duel_seum` and the shot-only columns.

## 4.5 Amendment of 2026-12-09: the locked rule

After the proposal was approved, the author asked for more studies, chose a rule from them and validated the mockup that plays it ("ok alors on part sur cet optimum", then "je valide la maquette, on enchaine", 2026-12-09). The evidence is in the forge, sections "A budget that carries over", "One dear card or three cheap ones a turn", "Every variable at once" and "The variables left, one at a time". This amendment replaces the figures of Section 1 where they differ; everything else in this proposal stands.

| | Approved on 2026-12-08 | Locked on 2026-12-09 |
|---|---|---|
| Cards a turn | 1 or 2 | 1 to 3 |
| Deck | 8 cards | 8 to 12 cards, a game at most once |
| Deck budget | 95 | 85 |
| Turn budgets | 23, 23, 24, 24 | 20, 20, 21, 21 |
| Price of a card | ATQ + 1, 2, 4, 5, 6 for DEF 1 to 5 | unchanged |
| Hand, turns, lanes, 3 cards a side in a lane, DEF doubled, wear, score | | unchanged |

- **Why.** On production's collections, the weakest kind of deck holds 40 to 42 % against the others under the locked rule, against 26 % under the approved one. Cheap cards become a real choice: a deck of 12 cards costing 2 to 8 covers the lanes, a deck of 8 dear cards strikes harder.
- **A turn with no room.** When the player's three lanes hold 3 cards each, or no card of the hand fits the turn's budget, the turn may be revealed empty. Such a turn is not an "empty turn" in the sense of the clock (decisions 9 and 10), which counts only a turn the clock or the deadline closed with nothing placed.
- **Studied and not kept.** A budget that carries over from turn to turn (passing to save never pays: a card placed early strikes more turns); cheaper cards or larger turn budgets; DEF weighing 1.5 or 3 times ATQ; a point of ATQ at 0.8 or 1.2; a hand of 5; 5 turns.
- **What it changes in Section 4.**
  - Spec: CAP-40 (8 to 12 cards, budget 85), CAP-41 (1 to 3 cards a turn, budgets 20, 20, 21, 21), CAP-59 (the deck-shape record also reads the deck's size); `duel-rules.md`.
  - Architecture: AD-52 (a deck holds 8 to 12 cards: the slot check of `game_deck_cards` is 1 to 12, so the existing 1-to-12 check is kept and the unvalidated 1-to-8 check is dropped, which reverses that line of AD-82), AD-54 (a placement's position is 1 to 3; the engine's budgets and deck sizes), AD-57 (deck size in the deck-shape query).
  - UX: the Duel hand and Placing (up to 3 cards, the error line "Trois cartes par tour"), the Turn budget (20), the Deck editor (12 places, the 9th to the 12th optional, the trios that fit a turn), the Deck list, the Duel journal (up to 3 cards a side and a turn), the rules text of "Comment ça marche".
  - Tickets: epics 57 to 60 where they name 2 cards, decks of 8, 95 or 23; 57.1 records the author's validation.
- **Saved decks at the switch (decision 7, consequence).** Under a budget of 85 nearly every saved deck of today (8 cards built for 90) is over budget. Decision 7 stands: they are kept, marked and refused at a duel's start until their owner fixes them, and the three game decks are rebuilt. The switch's announcement says so; the deck list shows how many points to remove.

## 5. Implementation handoff

**Scope: major.** A live mode is replaced: the spec, the architecture and the UX documents are rewritten in their duel parts, and four epics are added.

- **Author:** decide Section 6, approve this proposal, and say when the build may start (decision 1).
- **`bmad-spec`, `bmad-architecture`, `bmad-ux`:** apply Sections 4.1 to 4.3, from the code where the documents have drifted.
- **`bmad-ticket`:** apply Section 4.4: note the superseded entries, cancel 53.8, rewrite 53.3 into epic 60, create epics 57 to 60 with their entries and order.
- **`bmad-build`:** one build per story; thorough review for the engine, the placement operation, the freeze check and the deploy task.

**Success criteria:** a lanes duel plays live, deferred and against the bot under the rules of Section 1; the phone board does not scroll at the size decision 12 sets; the board passes the requirements of Section 4.3; no deck over budget enters a duel; the back-office shows deck shapes against results per rules version; no shooting move, seum or "90" left in the code; open shooting duels were ended with their stakes released; the release is published.

## 6. Decisions waiting for the author

Each with a recommended answer. The author accepted all of them on 2026-12-08 (see "Author decisions").

1. **When the build starts.** Recommended: the documents and tickets are prepared once this proposal is approved, and the build starts only after players have tried the mockup and the author locks the mode, as decided on 2026-12-07.
2. **One switch or two modes side by side.** Recommended: one switch, no feature flag, no release until the four epics are done.
3. **Shooting duels open at the switch.** Recommended: end them as version 1 was ended (challenged becomes lapsed, active becomes cancelled, no result, no capsule, stakes and reserved trade cards released), and announce the date a few days ahead, since a deferred duel can last days.
4. **The record.** Recommended: wins, losses, draws and head-to-head carry over (they count "since the beta"). "Plus beau coup" and "Victoires à 1 PV" give way to "Plus gros écart" (the widest winning margin) and "Victoires d'un point".
5. **The three achievements that need a KO, life or a destroyed card.** Recommended: "Win a duel without any of your cards going out", "Win a duel by one point", and "Win a duel with a deck of Commune and Peu commune cards only". None is granted yet, so nothing is to backfill.
6. **The seum gauges players hold.** Recommended: deleted at the switch, with one line in the announcement.
7. **Saved decks that pass 95 under the new price.** Recommended: keep them, mark them over budget in the deck list, and refuse them when a duel starts until their owner fixes them. Count them in production before the switch (a read-only query).
8. **The three game decks and their names.** Recommended: one offensive, one balanced and one defensive deck of 95, each of cards costing 9 to 15, the three shapes the production sample found closest to each other.
9. **The live turn clock.** Recommended: 45 seconds a turn for both players at once; at 0 what a player has placed is revealed, an empty turn included; a second empty turn in a row or 60 seconds disconnected loses the duel. To be tried on the mockup first; the accessibility gap on timing must be accepted again.
10. **The deferred duel.** Recommended: 1, 2 or 3 days per turn; each player places when they want and the turn reveals when both have; at the deadline a missing placement is an empty turn, and a second one loses; a challenge with no placement from either side within 48 hours is cancelled.
11. **The opponent's hand.** Recommended: visible, as in the mockup the author played; neither draw pile is shown. Correction after approval (2026-12-08): the recommendation was badly worded. As in the mockup the author played, a player sees the cards left in their own draw pile, listed by title and never in draw order; the opponent's pile is not shown. The UX documents follow the mockup; the author confirms or changes it at the final summary.
12. **The phone size the board must fit.** Recommended: no scrolling from 360 × 640 upwards; below, the board scrolls. The documents ask for 320 × 568 today; the mockup needs 726 px of height.
13. **The landscape board.** Recommended: no layout of its own: a phone in landscape shows the desktop arrangement at its width.
14. **The sentences hidden from sight.** Recommended: kept for screen readers only, one per turn.
15. **The record of deck shapes.** Recommended: no new table: a back-office table read from the stored snapshots (ATQ total, DEF total, cost, result), per rules version.
16. **The end of a duel without a KO.** Recommended: decide after players have tried the mockup; the build draws the last swing of the bar and the result screen.
17. **The release line.** Recommended: 1.5.0, before squads (54 to 56), whose `after` is reworded.
18. **The contract releases.** Recommended: run 53.9 (the alpha's leftovers) before epic 57; contract the shots and the seum after the lanes duel has shipped.
19. **The practice bot.** Recommended: port the mockup's plan (it beats random play nine times in ten and loses 58 to 67 % to "the whole budget on a new lane each turn"), and make its look ahead count wear.
20. **The cost on a card's face.** Recommended: shown in the hand and in the deck editor only, an exception to the rule that a face carries ATQ and DEF alone.
21. **The drift between documents and code that predates this change** (stakes through trades only, a 30-second shot, ATQ and DEF on duel screens only). Recommended: settle it in the same spec and architecture edits, from the code.

## Author decisions (2026-12-08)

- The proposal is approved, and the 21 recommended answers of Section 6 are taken as they stand: "ok pour tout si qqch me va pas dans le résumé final on changera à ce moment là". The author keeps the right to change any of them when reading the final summary of the documents and tickets.
- Decision 1 stands as recommended: the documents and the tickets are prepared now; the build starts only once players have tried the mockup and the author locks the mode.
- The price of the beta (DEF 1 to 5 at 1, 2, 4, 5, 6; deck 95; turns 23, 23, 24, 24) was decided earlier the same day, after the sample on production's cards.
- The lanes duel is built on the branch `feature/lanes-duel`, cut from `develop`, and deployed all at once: "commit tout ça sur une branche et on déploiera tout d'un coup" (2026-12-08). The planning documents of this change were already on `develop` when the branch was cut.

## Author decisions (2026-12-09)

- The locked rule of Section 4.5: up to 3 cards a turn, decks of 8 to 12 cards, a deck budget of 85, turn budgets of 20, 20, 21, 21 ("ok alors on part sur cet optimum").
- The mockup that plays it is validated, and the work goes on: "je valide la maquette, on enchaine". This is the author's lock of the mode that ticket 57.1 waits for; the two rule values that ticket also names (both seats absent at once, the clock of a returning live seat) stay as the architecture assumed them until the author says otherwise.
