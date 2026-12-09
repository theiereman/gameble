---
title: 'The lanes rules engine plays a duel from its placements'
type: 'feature'
ticket: 2
created: '2026-12-09'
status: 'built'
baseline_revision: '23d0ba43272eaa0b4757f6a9f5b804debdfd3218'
route: 'full'
route_source: 'auto'
review: 'thorough'
review_source: 'pinned'
lenses_ran: ['blind-hunter', 'edge-case-hunter', 'verification-gap', 'intent-alignment']
review_loop_iteration: 0
followup_review_recommended: true
context: []
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Rules version 3, the lanes duel the author locked on 2026-12-09 (`change-lanes-duel.md` Section 4.5), has no engine: every later entry (the deck price, the start, PlaceCards, the view, the planner, the board's Vitest previews) needs one pure object that plays a turn, tests legality and replays stored placements.

**Approach:** Add the pure `Game::DuelRules::V3` (values as data, an immutable board, `reveal`, `refusal`, `room?`, `hand`, `replay`, `lose`), its unit tests (the mockup's self-check properties on seeded random duels, worked cases, the replay twice) and one shared JSON fixture of prices, values and worked turns that the engine's tests verify and the Vitest of the deck editor and the board will read.

Gate waiver: the epic's wait on 53.9 is waived by the orchestrator for this entry only (pure Ruby, no migration), 2026-12-09.

## Boundaries & Constraints

**Always:** pure Ruby, no I/O, no randomness, no ActiveRecord; values as constants; every result a frozen `Data` value; a lane is numbered 1 to 3 and a card is its index in the seat's snapshot (as the placement rows will store them); DEF in play is twice the cataloged DEF less its wear; the three lanes are counted on the board as revealed (new cards included) before any wear; the blow a side blocks, min(facing ATQ, its DEF), is shared one point at a time round robin from the first card of the lane, skipping a card at 0; a card at 0 leaves its lane at the end of the turn and is out; the hand is the first 4 indexes of the draw order not yet placed; both seats' losing empty turn in one reveal is a draw with ending `absence` (author, 2026-12-09).

**Never:** touch `DuelRules.for`, `DuelRules.current`, kinds, `Duel`, operations, migrations or the frontend (entries 3, 4, 5, 9 and epic 58); duplicate legality inside `reveal` (`refusal` is the only test); add a planning id or a mockup file name to code, tests or the fixture.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Price | `cost(7, 3)` | 11; DEF 1..5 add 1, 2, 4, 5, 6 | `KeyError`/`IndexError` outside 1..5 |
| Legal turn | 1 to 3 hand cards, lanes with room, within the turn's budget | `refusal` nil | — |
| Refusals | empty list with room / 4 cards / index not in hand or used twice / lane holding 3 or a lane outside 1..3 / total cost over the budget | `:no_card` / `:too_many_cards` / `:card_not_in_hand` / `:lane_full` / `:over_turn_budget`, checked in that order | returns a symbol, never raises |
| No room | all three lanes hold 3, or no hand card costs ≤ the turn's budget (empty hand included) | `room?` false; `refusal(board, hand, role, [])` nil | — |
| Placement of no card | `[]` for a seat | nothing joins; not an empty turn | — |
| Empty turn | `nil` for a seat (no row) | turn struck; turn number added to that seat's empty turns; live/practice: second in a row loses, deferred: second of the duel loses; ending `absence`, both at once a draw | — |
| End on points | reveal of turn 4 without a losing empty turn | ending `points`, result the higher score or `:draw` | — |
| Over board | `reveal` or `refusal` on a finished board | — | raises `DuelRules::V3::DuelOver` |
| Removal / forfeit | `lose(board, role, :removed or :absence)` | ending set, result the other role, scores unchanged | raises `DuelOver` if over, `ArgumentError` for another ending |

</intent-contract>

## Code Map

- `app/domains/game/app/models/game/duel_rules/v2.rb` -- the style to follow: a `module V2` inside `class DuelRules`, constants, `Data.define` values, `module_function`, `private_class_method`. Do not change it.
- `app/domains/game/app/models/game/duel_rules.rb` -- `DuelRules.for` maps 1 and 2 only; leave it (entry 3 registers V3). `test/domains/game/duel_rules_v2_test.rb` asserts `for(3)` raises `KeyError`: leave it.
- `app/domains/game/app/models/game/duel.rb` -- snapshots are `[{card_season_id, attack, defence}]`, `draw_order(role)` an array of indexes; read-only context for the engine's inputs.
- `test/fixtures/files/entrust_preview_cases.json` + `test/domains/game/market/entrust_preview_cases_test.rb` + `app/frontend/lib/entrust.test.ts` -- the repo's shared-fixture pattern (hand-written JSON under `test/fixtures/files/`, a Ruby test iterating it against the server code, Vitest importing it with `?raw`).
- `_bmad-output/initiative-gameble/forge-duel-lanes/mockup/Main.dc.html` lines 520-660 (`spread`, `strike`, `board`, `commit`, `record`, `deal`, `ready`) and `check.mjs` -- reference behaviour, mode `wear` (most 3, sizes 8..12, deck 85, energy 20,20,21,21, price 1,2,4,5,6, DEF ×2).

## Tasks & Acceptance

**Execution:**
- [ ] `app/domains/game/app/models/game/duel_rules/v3.rb` -- create `Game::DuelRules::V3` per Design Notes -- the engine (≤ 400 lines).
- [ ] `test/fixtures/files/lanes_duel_cases.json` -- create: `values` (every constant), `prices` (all 50 ATQ 1..10 × DEF 1..5 with cost), `turns` (worked reveals: a fresh turn 1 with three cards across lanes, a blow shared by three cards round robin, two sides wearing each other with a card going out, a worn card carried into a later turn, a lane where ATQ does not pass DEF) -- the cases Vitest will read.
- [ ] `test/domains/game/duel_rules_v3_test.rb` -- create: the fixture cases through the engine; refusal codes and their order; `room?` both ways; placement of no card; empty-turn losses (live in a row, live not in a row, deferred second of the duel, both seats at once a draw, at turn 4 over points); draw on equal scores; `lose`; `DuelOver`; `hand` refill; 200+ seeded random duels asserting the self-check properties; a seeded duel replayed twice to equal boards.

**Acceptance Criteria:**
- Given seeded random legal placements under V3, when a duel is played to its end, then it lasts 4 turns, no lane holds a card at 0 DEF in play, no card's wear exceeds twice its DEF, and each turn some placement passes `refusal`.
- Given the stored placements of a seeded duel, when `replay` runs twice from the same start, then both boards are equal (`==`) with the same scores and result.
- Given the fixture, when the Ruby test runs, then every case's lane ATQ/DEF totals, dealt points, per-card DEF before and after, scores and cards out equal the engine's.

## Implementation Notes

- Built by one implementing subagent: `v3.rb` (216 lines), `duel_rules_v3_test.rb` (worked turns, refusals and a seeded random-duel property test), `lanes_duel_cases.json` (values, 50 prices, 8 worked turns with every revealed turn's lanes, 12 refusal cases). The worked figures were computed by hand before running the engine.
- Choices the plan left open: `cost` and `turn_budget` raise `IndexError` outside DEF 1..5 and turns 1..4; `room?` is false on a finished board; `out` lists the out cards' indexes; a lane that is not an Integer 1..3 is refused `:lane_full`; practice takes the live empty-turn rule (it never closes a turn empty); `lose` takes one role or both (both: a draw).

## Plan Change Log

## Review Triage Log

### 2026-12-09 — Review pass
- verdicts: 30 findings — high 0, medium 6, low 8, false 4, maybe-false 0 (12 rejected as design choices or out of the engine)
- findings:
  - `[medium]` `[patch]` edge: `lose`/`other` with a string or unknown role makes the removed seat the winner — `lose` now raises unless every role is in ROLES.
  - `[low]` `[reject]` edge: lane 0 or a negative index wraps through `fetch(-1)` in `Board#lane`/`join` — rows are written only through `refusal`, which refuses a lane outside 1..3, and the placement table checks lane 1..3; a further guard is not worth it.
  - `[low]` `[reject]` edge: `reveal` accepts a card already placed — `refusal` and the unique key on duel, role and card index prevent it; `reveal` trusts its input by design.
  - `[low]` `[reject]` edge: `start` checks neither the deck budget nor DEF range — the freeze checks the budget (entry 7) and the catalog bounds ATQ and DEF.
  - `[low]` `[reject]` edge: a draw order with duplicates gives a doubled hand — the server draws it as a shuffle of the indexes (entry 9).
  - `[false]` `[reject]` edge: a float DEF prices wrong — card values are integer columns; no path hands a float.
  - `[low]` `[reject]` edge: `refusal` with nil cards raises — its contract is a list; `PlaceCards` passes one.
  - `[medium]` `[patch]` verification: the round robin's starting card is not pinned — fixture case DEF [2, 4] taking 3 ends [0, 3], card 0 out.
  - `[medium]` `[patch]` verification: `Board#budget` is never exercised past turn 1 — a 21-point placement is refused at turn 1 and accepted at turn 3 (test and fixture refusal case).
  - `[low]` `[reject]` verification (other): the `empty_turns.last == turn` guard in `loses?` is redundant — harmless; it states the rule.
  - `[false]` `[reject]` verification (other): `room?` `<=` vs `<` survives — unreachable with real cards (dearest 16 < 20); not a defect.
  - `[low]` `[reject]` intent: the fixture is hand-written, not generated — the repo's shared-fixture pattern (entrust, amounts); the Ruby test keeps it equal to the engine.
  - `[low]` `[reject]` intent: the mockup's bot and other rule sets are not ported — the bot is the planner of epic 58; only the locked rule is version 3.
  - `[low]` `[reject]` intent: no replay from placement rows — the row mapping (no row = `nil`, the null row = `[]`) belongs to `DuelTurnSteps.reveal` (58.3); the engine's contract is documented here.
  - `[medium]` `[patch]` intent: the worked draw was 0–0 reached through `[]` while the seat had room — the draw is now 4–4 with legal play, and every test placement goes through `refusal`.
  - `[false]` `[reject]` intent: lane 0 passed to `reveal` lands in lane 3 — same as the edge finding; not reachable through `refusal` or the rows.
  - `[low]` `[reject]` intent: practice gets the live rule — practice never closes a turn empty; recorded as a choice.
  - `[low]` `[patch]` intent: a multi-turn case checks only its last turn — every revealed turn's lanes are now in the fixture and compared.
  - `[false]` `[reject]` intent: `lose` and `:removed` go beyond the intent — AD-54 names the `removed` ending and the removal steps; the engine giving it is consistent.
  - `[medium]` `[patch]` blind: `lose` cannot end a duel as a draw when both seats are absent — `lose` takes one role or both, both giving `:draw`; tested.
  - `[medium]` `[patch]` blind: string role — grouped with the edge finding above.
  - `[low]` `[reject]` blind: lane 0 wraps — grouped with the edge finding above.
  - `[false]` `[reject]` blind: `share` has no termination guard — the blow is min(facing ATQ, the sum of the lane's DEF left), so it never exceeds what the cards hold; a rule that changes that is a new version.
  - `[low]` `[reject]` blind: card values and deck budget unchecked; the room test uses a card of cost 21 — the budget branch only exists for a later version, and a made-up card is the one way to reach it.
  - `[low]` `[patch]` blind: worked turns check only the last turn and never the legality of their placements — grouped with the intent finding; fixture placements now pass `refusal`.
  - `[medium]` `[patch]` blind: the fixture lacks refusal, room, empty-turn and two-way strike cases — added a `refusals` section of 12 cases, a two-way strike and an empty-turn case.
  - `[low]` `[patch]` blind: REFUSALS is not tied to the code — every code returned in tests is asserted to be in REFUSALS.
  - `[low]` `[patch]` blind: the order `:too_many_cards` before `:card_not_in_hand` and the per-turn budget are untested — grouped with the budget finding; both tested.
  - `[low]` `[reject]` blind: the list of modes comes from the absence rules — three modes, each with its rule; a separate constant adds nothing today.
  - `[low]` `[reject]` blind: the replay test does not test storage — grouped with the intent finding on rows.

## Design Notes

Public interface (module functions unless noted):

```ruby
VERSION = 3; ROLES = %i[challenger opponent]; LANES = 1..3; TURNS = 4; HAND = 4
MOST_CARDS_A_TURN = 3; LANE_PLACES = 3; DECK_SIZES = 8..12; DECK_BUDGET = 85
TURN_BUDGETS = [20, 20, 21, 21]; DEFENCE_PRICES = [1, 2, 4, 5, 6]; DEFENCE_WEIGHT = 2
EMPTY_TURNS_THAT_LOSE = { live: rule(2, in_a_row: true), practice: same, deferred: rule(2, in_a_row: false) }
ENDINGS = %i[points absence removed]; REFUSALS = %i[no_card too_many_cards card_not_in_hand lane_full over_turn_budget]
Card(attack, defence)  #cost, #play_defence ; Placement(card, lane)
Board(mode, cards, lanes, wear, out, scores, empty_turns, turns, ending, result)
  # revealed_turns, turn (awaited), over?, budget, lane(role, n), defence_left(role, i), placed(role), cards_out(role)
Turn(number, placements, lanes) ; LaneStrike(attack, defence, dealt, wear) ; CardWear(card, before, after)
cost(attack, defence); deck_budget; turn_budget(turn); start(mode:, challenger:, opponent:)  # snapshots of Card, size in DECK_SIZES else ArgumentError
hand(board, role, draw_order); room?(board, hand, role); refusal(board, hand, role, cards)
reveal(board, challenger:, opponent:)  # each nil (no row: empty turn) or [Placement] ([] = placement of no card)
replay(board, turns)  # turns: [{ challenger:, opponent: }]; lose(board, role, ending)
```

Role-keyed hashes everywhere (`{ challenger:, opponent: }`); `lanes[role]` is three arrays of snapshot indexes in lane order; `wear[role]` index → points; `turns` the revealed `Turn`s, which the view's journal will read. Result is `:challenger`, `:opponent` or `:draw` (the `game_duels.result` values).

## Verification

**Commands:**
- `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_lanes PARALLEL_WORKERS=4 bin/rails test test/domains/game/duel_rules_v3_test.rb test/domains/game/duel_rules_v2_test.rb test/domains/game/duel_rules_test.rb` -- expected: green
- `bundle exec rubocop <changed files>`; `bundle exec packwerk check`; `bin/rails zeitwerk:check`; `script/check_planning_references`; `script/check_file_sizes` -- expected: clean

## Auto Run Result

- **Summary:** the pure `Game::DuelRules::V3` plays the lanes duel: values as data, an immutable board, `reveal`, `refusal` (five codes), `room?`, `hand`, `replay`, `lose`, `cost`, `deck_budget`, `turn_budget`; its cases are shared with Vitest through one JSON fixture.
- **Files:** `app/domains/game/app/models/game/duel_rules/v3.rb` (the engine); `test/domains/game/duel_rules_v3_test.rb` (worked turns, refusals, empty turns, ends, 220 seeded random duels, replay twice); `test/fixtures/files/lanes_duel_cases.json` (values, 50 prices, 8 worked turns, 12 refusal cases).
- **Review:** 30 findings; 7 entries patched (6 medium, the rest low), 0 deferred, the rest rejected with their reasons in the triage log.
- **Follow-up review recommended:** true — two or more medium entries patched; the named risk is the reshaped fixture (`reveals` per turn, `refusals`), which the Vitest of the deck editor and the board will read and which only Ruby has exercised.
- **Verification:** the three duel rules test files 76 runs, 0 failures; rubocop on the changed Ruby files, `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `script/check_planning_references`, `script/check_file_sizes` clean.
- **Residual risks:** `DuelRules.for` does not reach version 3 until entry 3; the row-to-placement mapping is untested until 58.3.

