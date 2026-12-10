---
title: 'The lanes view gives each seat its duel and nothing of the other seat''s turn'
type: 'feature'
ticket: '1'
created: '2026-12-10'
status: 'built'
baseline_revision: '53e3d700e'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
followup_review_recommended: false
context: ['{project-root}/AGENTS.md']
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** A started lanes duel has no view: `Game::DuelView.for` hands it the challenge view, which holds nothing of the board.

**Approach:** `DuelView.for(duel, seat)` hands a started lanes duel to a lanes view of its own, built from the replay of the revealed turns only, with the seat's own committed placement of the awaited turn laid over it and, of the other seat, only whether it is ready.

## Boundaries & Constraints

**Always:** AGENTS.md rules (privacy, domain tests in `app/domains/game/test/`, no planning ids in code or tests, no comments except an external constraint, English). Nothing outside `DuelRules` names a rules version class: `DuelRules.for(duel.rules_version)`. The browser computes no strike, so every figure comes from the server through the engine (no second formula). Hands, pile counts and lanes come from revealed turns only: a committed placement never removes a card from the hand the other seat sees. Between a commit and the reveal the other seat's view differs by the ready mark and `move_number`, nothing else. No view in any state holds a draw order, a pile beyond its count, or a row of the other seat for a turn not yet revealed. No database id in the view.

**Never:** No `PlaceCards`, reveal step, board page, stream, clock change, bot or export (later stories). No schema change. No change to the rules' values or to how the engine plays a turn. No new locale string. Version-1 and version-2 views unchanged.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Challenged lanes duel | invited seat | the challenger's snapshot sorted by cost, then title, then card slug; no deck name | none |
| Active, turn 1, nothing placed | either seat | both hands of 4, pile counts, empty lanes with figure 0, scores 0, turn 1, budget 20, caps 3 and 3, deadline, not ready | none |
| Other seat committed, not revealed | viewer | only `other_ready` and `move_number` differ from before | none |
| Own commit | viewer | `committed` lists its cards with their lanes; `[]` for a placement of no card; hand unchanged | none |
| After revealed turns | either seat | lanes, wear, cards out, scores from the replay; one journal entry a turn, `unseen` after the seat's `seen_turn` | none |
| Live turn, other seat not ready and absent | viewer | `away_until` set; nil once present, ready, deferred or practice; the viewer's own lapse never shown | none |
| Practice, active | human seat | `deadline` nil, `practice` true | none |
| Finished (points, absence, removed) | either seat | no turn, no budget, no deadline; ending and outcome from the duel | none |
| Seat of another duel | any | refused | `ArgumentError` |
| Viewer with no seat | duel page | refused by `DuelPolicy` | 403/404 as for other duels |

</intent-contract>

## Code Map

All paths under `app/domains/game/` unless they start with `test/`.

- `app/models/game/duel_view.rb` `DuelView.for` -- dispatch: rounds -> `VersionOneDuelView`; any kind not started -> `ChallengeView` (as before); lanes started (`active`, `finished`) -> the new view; shooting as now. The seat-of-another-duel guard stays first.
- `app/models/game/lanes_duel_view.rb` (new) -- a `Data` like `version_one_duel_view.rb`, `for(duel, seat, locale: nil)`. Members: `token`, `stream_key` (the seat's), `state`, `practice`, `move_number`, `role`, `turn` (`revealed_turns + 1` while active, else nil), `budget`, `most_cards_a_turn`, `lane_places` (engine constants), `mine`, `theirs` (sides: role, hand face up, pile count, score, cards out count), `lanes` (three: number, my cards, their cards, what each side would deal there as the board stands, and `figure` = mine minus theirs), `turns` (journal), `board` (the engine's board, which holds no hand and no draw order), `committed` (own awaited rows as card + lane; `[]` for the no-card row; nil when not committed), `other_ready`, `deadline`, `away_until`, `ending`, `outcome` (`:win`, `:loss`, `:draw`, nil). A card carries index (in its seat's snapshot), ATQ, DEF left in play units (double the cataloged DEF, less wear; a hand card unworn), cost, and the `Catalog::CardViews` card when a locale is given. A journal turn carries number, `unseen`, each side's placed cards with lanes (nil when the seat's turn was empty, `[]` for a placement of no card), and per lane: both ATQ totals, both DEF totals, points dealt each way, each side's cards with DEF before and after. All oriented `mine`/`theirs`, not challenger/opponent.
- `app/models/game/duel.rb` -- add the replay of a lanes duel's revealed turns as an engine board (a later story's reveal step reuses it): `rules = DuelRules.for(rules_version)`, `rules::Card.new(attack:, defence:)` from `snapshot(role)`, `rules.start(mode: mode.to_sym, challenger:, opponent:)`, then `rules.replay(board, turns)` where each turn 1..`revealed_turns` is `{ challenger:, opponent: }` of `rules::Placement.new(card:, lane:)` ordered by `position`; a seat with no row in a turn is `nil` (empty turn), the single row with null `card_index` is `[]`. `placements` is already ordered by turn, role, position. `snapshot(role)` and `draw_order(role)` exist.
- `app/models/game/duel_rules/v3.rb` -- the engine (`hand(board, role, draw_order)`, `turn_budget`, `Board#lane/card/defence_left/placed/cards_out/scores`, `turns.lanes` of `LaneStrike(attack, defence, dealt, wear)`, `wear` being `CardWear(card, before, after)`, `card` an index). Add one public read, e.g. `standing(board)`, giving what each side would deal in each lane as the board stands, through the existing private `strike`, also on a board that is over. Nothing else changes.
- `app/models/game/challenge_view.rb` -- for a lanes duel sort by cost (`DuelRules.for(version).cost(attack, defence)`), then title, then card slug; shooting order unchanged. `app/models/duel_challenge.rb` (web layer) delegates `token`, `move_number`, `theirs` to the view and renders `theirs` only for a pending challenge, so a started lanes duel's challenge sheet needs no change.
- `app/models/game/duel_clock.rb` -- read `away_until(role)` per seat for the other seat while it has not placed in a live duel. Do not call `deadline`, `mover` or `action` for a lanes duel (they read `shooter`); the view's `deadline` is `move_deadline_at`, nil in practice and once over. Do not change the clock.
- `app/policies/duel_policy.rb` -- `play?` already refuses a viewer with no seat; only a test.
- Tests: `test/duel_kinds_test.rb` and `test/support/lanes_duels.rb` (builds lanes duels; the first expects `ChallengeView` for a started lanes duel and must be updated), `test/lanes_duel_start_test.rb`, `test/duel_rules_v3_test.rb`, `test/shooting_duel_view_test.rb`, `test/controllers/lanes_duel_pages_test.rb` (repo root `test/`). `PlaceCards` does not exist: tests commit and reveal by creating `Game::DuelPlacement` rows and updating `move_number`, `revealed_turns`, scores and cards out themselves; set draw orders explicitly so assertions are deterministic, and give live seats a current `present_until` where the lease matters.

## Tasks & Acceptance

**Execution:**
- [x] the files of the Code Map -- as described
- [x] `app/domains/game/test/lanes_duel_view_test.rb` -- every matrix row but the policy one
- [x] `test/controllers/lanes_duel_pages_test.rb` or `test/policies/` -- a viewer with no seat is refused

**Acceptance Criteria:**
- Given a seat has committed its turn and it is not revealed, when the other seat's view is built, then it equals the view before the commit except `other_ready` and `move_number`, its hand and pile counts included.
- Given a duel replayed from stored placements, when the view is built, then its scores and cards out equal the engine's and those stored on the duel.
- Given any state of a lanes duel, when either seat's view is built, then it holds no draw order and no unrevealed row of the other seat.
- Given a finished version-1 or version-2 duel, when its view is built, then it is the view it had.

## Implementation Notes

- A seat's own commit shows in `committed` only: lanes, figures and hand stay as of the last revealed turn.
- The journal is newest turn first. `card_id` is blanked on the lanes catalog cards, challenge view included.
- `board` holds both decks' ATQ and DEF (no hand, no draw order): a later renderer must not send it as is.
- The own draw pile is a count only, as the story's verify says; listing its titles is a later story's.

## Plan Change Log

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: 2 findings — high 0, medium 0, low 2, false 0, maybe-false 0
- findings:
  - `[low]` `[patch]` The challenged lanes view carried the catalog card's database id — blanked for a lanes duel and asserted.
  - `[low]` `[reject]` `away_until` clears when an absent seat's commit lands — the seat is no longer waited for, which its ready mark says; keeping it would count down to nothing.

## Verification

**Commands:**
- `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_lanes PARALLEL_WORKERS=4 CHROME_BIN=/usr/bin/chromium bin/rails test <touched and related test files>` -- expected: green (Postgres already runs; never `docker compose up`, never system tests, never `bin/ci`)
- `bundle exec rubocop <touched files>`; `bundle exec packwerk check`; `bin/rails zeitwerk:check`; `for s in script/check_*; do $s; done` -- expected: clean (`check_package_todo` already fails on this branch; do not add to it)

## Auto Run Result

- `DuelView.for` hands a started lanes duel to `LanesDuelView`, built from the replay of the revealed turns, with the seat's own commit over it and the other seat's ready mark only.
- Files: `lanes_duel_view.rb` (new), `duel.rb` (`revealed_board`), `duel_rules/v3.rb` (`standing`), `duel_view.rb`, `challenge_view.rb` (lanes sorted by cost), tests.
- Review: 1 patched (low), 1 rejected. Follow-up review recommended: false.
- Verification: domain, controller, model, job, helper and policy tests, 4437 runs, 0 failures; rubocop, packwerk, zeitwerk and `script/check_*` clean except `check_package_todo`, which already failed on the branch. No system test run.
- Residual risk: the epic asks for a thorough review of the view's secrecy together with the streams, which the placement story records.
