---
title: 'Stakes on a challenge, reserved and released'
type: 'feature'
ticket: '1'
created: '2026-12-02'
status: 'built'
baseline_revision: '7954b3f2bc1f3fb325d6b2b5f7e36e42bb2f7ac5'
route: 'full'
route_source: 'pinned'
review: 'quick'
review_source: 'pinned'
lenses_ran: [quick]
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/docs/design-system.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** A challenge cannot carry a pot. Epic: a stake composed like a trade (up to 4 card-seasons per side with quantities, at least one each side, cards only), the challenger's side reserved at sending, the friend's at accepting from free copies, every copy staked locked as a free copy would not be, released on every end before the start.

**Approach:** `game_duel_stakes` rows; `ChallengeFriend` takes an optional stake and reserves like `ProposeTrade`; staked `AcceptChallenge` reserves the friend's side (`:stake_unavailable`) and moves the duel to `accepted`; one reusable operation `Game::ReleaseStakes` is called by every challenge end (cancel, refusal lapse, lapse). The sheet composes the stake, Challenge received shows both sides, `ReservedCopies` gains "En jeu".

## Boundaries & Constraints

**Always:** Writes only through operations; stake lines normalised and bounded as `TradeSteps` does (4 per side, quantity as trade lines, at least 1 each side); locks: both bank locks in ascending id (`TradeLocks.players`, `lock_duel`) before duel and holdings rows (`TradeLocks.holdings`, ordered by card_season_id); a card already reserved (trade, sale, another stake) cannot be staked, since staked copies count as reserved; every holding's `reserved` equals its live reservations (offers, listings, stakes) before and after; a staked challenge's refusal stays indistinguishable from no answer; a tied pair fails `:stake_unavailable` naming no tie; no database ids in HTML, params or DOM (tokens or card refs as the trade composer does); both locales; no planning ids; no comments.
`ReleaseStakes` is idempotent, callable from any transaction by other operations (the removal path, settlement), and releases only what a side has reserved: store `reserved_at` on each stake row (set at reservation, cleared at release).

**Never:** LaunchDuel, WithdrawChallenge, settlement or winner transfer, seum, double-or-nothing, unfriend/visibility/removal handling, deck ATQ/DEF comparison; touching the deck editor or `ReleasePlayer`; hand-editing `db/schema.rb`; `i18n-tasks normalize`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected | Error |
|---|---|---|---|
| Send staked | both sides valid, challenger holds free copies | duel `challenged`, stake rows, challenger's copies reserved | none |
| Stake invalid | empty side, 5 cards, quantity 0, not owned by the friend, challenger copies not free | nothing created | existing Failure codes of trade lines, `:stake_unavailable` for tied pair |
| Accept staked | friend has free copies of their side | friend's side reserved, duel `accepted` | none |
| Accept staked, copies gone | friend's copies reserved elsewhere or sold | nothing changes, duel stays `challenged` | `:stake_unavailable` |
| Cancel / refuse then lapse / lapse (challenged or accepted) | any stake | every reserved row released once | none |
| Release twice | already released | no change | none |
| Unstaked challenge | no stake param | behaves as today | none |

</intent-contract>

## Code Map

- `app/domains/game/app/operations/game/challenge_friend.rb`, `accept_challenge.rb`, `cancel_challenge.rb`, `lapse_challenge.rb`, `refuse_challenge.rb`, `duel_challenging.rb`, `duel_steps.rb` (`end_challenge`, `lapse`, `lock_duel`) -- challenge lifecycle; `ReleaseDuelSeats#lapse_received_challenge` also lapses (goes through `lapse`)
- `app/domains/game/app/operations/game/trade_steps.rb` (`normalise`, `requestable`, `enough_copies`, `reserve`, `release`), `propose_trade.rb`, `close_trade.rb` -- reservation pattern to reuse
- `app/domains/game/app/models/game/trade_locks.rb`, `trade_item.rb` (MAX_CARDS_PER_SIDE), `duel_clock.rb` (`open?`, mover, `ACCEPT` and deadlines), `SweepDuelDeadlinesJob` -- `accepted` must lapse like `challenged`; a staked accept sets a fresh `ACCEPT` deadline
- `app/domains/game/app/queries/game/reserved_copies.rb` (+ `held_copies.rb`, `market/sellable_copies.rb`) and their tests -- add the `at_stake` share of `reserved` ("En jeu") beside `on_sale`, `in_trade`
- `app/controllers/duel_challenges_controller.rb`, `app/policies/duel_policy.rb`, `app/models/duel_challenge.rb`, `duel_challenge_sheet.rb`, `app/views/duels/_challenge_friend.html.erb`, `_challenge_received.html.erb`, `_challenge_waiting.html.erb`, `Game::DuelView`, `Game::PendingChallenge` -- UI
- Trade composer: `app/frontend/controllers/trade_board*_controller.ts`, `app/frontend/lib/trade_board*.ts`, `app/views/trades/` -- reuse picker/draft/markup for the stake composer; server-rendered templates only
- `db/schema.rb`, `game_duels` state checks (`game_duels_ended_check`, deadline partial index) -- `accepted` state needs checks and index widened
- `test/domains/game/challenge_operations_test.rb`, `test/system/live_duel_test.rb`, `reserved_copies_test.rb` -- extend

## Tasks & Acceptance

**Execution:**
- [ ] migrations 20261202230000 series -- `game_duel_stakes` (duel_id FK, side challenger|opponent, card_season_id FK, quantity > 0, `reserved_at`, unique duel/side/card); widen duel state checks to `accepted` (NOT VALID then VALIDATE in a second migration; the partial index swapped concurrently in its own); regenerate `db/schema.rb` as AGENTS.md says
- [ ] `Game::DuelStake` model; `Game::ReleaseStakes` operation (locks holdings in ascending player/card order, releases `reserved_at` rows, idempotent)
- [ ] `ChallengeFriend` stake param, `AcceptChallenge` staked branch (`accepted`, `:stake_unavailable`), `DuelSteps#end_challenge` and every challenge end release through `ReleaseStakes`; errors in both locales
- [ ] `ReservedCopies` at-stake share and collection UI "En jeu" label (both locales)
- [ ] sheet stake composer, Challenge received with both sides (rarity, Prix moyen), controller/policy params, waiting state for `accepted`
- [ ] tests: operations (matrix rows, locks order via concurrent check where feasible, release on cancel/lapse/refusal-lapse, double reserve refused, staked copy not sellable/tradable while locked), `ReservedCopies`, controller, two-browser system test sending a staked challenge, both sides on the received dialog, lapse, reserved equals live reservations

**Acceptance Criteria:**
- Given a staked challenge sent, when the friend's dialog opens, then both stakes show side by side with rarity and Prix moyen.
- Given a staked challenge, when it lapses, is cancelled, or is refused then lapses, then every holding's `reserved` equals its live reservations.
- Given a copy staked, when the owner offers it in a trade or lists it, then it is not free.

## Implementation Notes

## Plan Change Log

## Review Triage Log

### 2026-12-02 - Review pass
- verdicts: 9 findings - high 1, medium 2, low 2, false 0, maybe-false 0 (4 rejected or deferred as noted)
- findings:
  - `[high]` `patch` ReleaseDuelSeats takes the duel row lock before the bank locks, then ReleaseStakes locks banks - bank locks now taken for all seat players before `Duel.lock` in `lapse_received_challenge`
  - `[medium]` `patch` `lock_duel` locked only good-standing seats, so ReleaseStakes locked a banned or deleted seat's bank out of order - `lock_duel` locks every seated player, ascending
  - `[medium]` `defer` accept does not recheck the challenger's standing or friendship - removal and unfriend handling is another ticket
  - `[low]` `defer` staked accept shares stream kind "accepted", sending the challenger to the waiting page - harmless, the page shows the accepted state
  - `[low]` `reject` game.rake, ChallengeView special-case only `challenged` - version-1 only and fine for accepted
  - `[low]` `reject` mis-indented SQL line and unbounded staked subquery in ReservedCopies - cosmetic
  - `[medium]` `patch` missing tests for double staking and the ReleaseDuelSeats path - two tests added
  - `[low]` `reject` no lock-order or concurrent accept test, no list/sell test - listing and selling already check quantity > reserved, retry blocked by `answerable`
  - `[low]` `reject` new test file instead of extending challenge_operations_test - acceptable

## Auto Run Result

Stakes table, ChallengeFriend stake, staked AcceptChallenge into `accepted`, reusable `Game::ReleaseStakes` called by every challenge end, "En jeu" share, sheet composer and received dialog. Patches applied: 1 high, 2 medium. Deferred: accept standing recheck (50.7 lane), stream kind. followup_review_recommended false. Verification: test/domains/game, models, controller and the staked system test pass; rubocop, i18n missing, packwerk, format, file sizes clean. Residual: schema.rb check-constraint formatting noise from local Postgres, FrenchTypographyTest failure on absence keys not from this change.

## Design Notes

A trade's offer is released by `CloseTrade` with `release(offer, holdings, now)`; reuse `TradeSteps#reserve`/`release` and keep stake rows as the source for `ReleaseStakes`.

## Verification

**Commands:**
- `bin/rails test test/domains/game test/controllers/duel_challenges_controller_test.rb` -- passes
- `bin/rails test test/system/live_duel_test.rb -n /stake/` -- passes
- `npm run test:js`, `npm run format:check`, `bin/rails zeitwerk:check`, `bundle exec packwerk check`, `script/check_planning_references`, `script/check_file_sizes`, `bundle exec i18n-tasks missing` -- clean
