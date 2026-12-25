---
title: 'Seven daily missions take turns'
type: feature
ticket: '3'
created: '2026-12-25'
status: built
baseline_revision: '1074721db676c5d7b3bb8c3c11ceb53069a886cb'
route: full
route_source: auto
risk: medium
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context: [_bmad-output/initiative-gameble/tickets/epic-personal-missions/tickets/story-seven-daily-missions-take-turns.md, _bmad-output/initiative-gameble/spec-gameble/personal-missions.md]
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E65-REQ-02, E65-REQ-03, INV-2, INV-3

**Problem:** The day's three missions are always the same, and trading, dueling and the market move none of them.

**Approach:** Four missions join the list, and each UTC day deals three of the seven in laps shuffled from the date alone, the same for every player. The market dates the copies entrusted on its mint entry and answers the core through its port.

## Boundaries & Constraints

**Always:**
- INV-2: a trade or duel with an account tied to the player's counts for nothing while the tie is in force, and a tie found later never undoes a completion. INV-3: only duels ended on points count.
- Architecture rules AD-87, AD-89 and AD-90 as written.
- `copies` moves no PiCoin and enters no reconciliation; entries before the release keep it null.

**Never:** Any change to the panel, the capsule, the three missions already there, the market's amounts, caps and balances, trades, duels or their rewards. The weekly missions (65.4). A word to the player about tied accounts.

## I/O & Edge-Case Matrix

The story's Verification table is the matrix, row for row; each row needs a test in the layer it names.

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E65-REQ-02 | Rotation | 200 blocks of 7 days | Each mission three times a block, never twice a day, none back before the seven are out | none |
| INV-2 | Tie set aside by staff | Trade and duel between tied accounts | 0, then counted once set aside | none |
| INV-3 | Duel not played out | Absence, removed account | Counter at 0 | none |
| E65-REQ-03 | Daily cap | 5 chosen, 3 fit | "3 / 5" | none |
| E65-REQ-03 | Sale cancelled or sold at once | Listing opened today | Finished | none |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/**/missions/*` -- what story 65.2 built: calendar, mission table, progress, completion job and handler
- `app/domains/accounts/app/**/communication_rotation.rb` -- the SHA-256 ordering to follow
- `app/domains/game/app/queries/game/market_port.rb` (`QUESTIONS`), `app/domains/market/app/queries/game/market/port.rb` -- `entrusted_copies(player, window:)`, `listings_opened(player, window:)`; `tied_accounts` exists
- `app/domains/market/app/operations/game/market/entrusting.rb` -- the one step of `EntrustCards` and `ApplyWantedChoices`; `models/game/market/mint.rb`, `ledger.rb`, `ledger_entry.rb`
- `game_market_ledger_entries` -- new nullable `copies` with its check, validated in a second migration; `MintedToday` shows the window on `created_at`. `game_market_listings` has `seller_id` and `created_at`
- `app/domains/game/app/operations/game/schedule_achievement_grants.rb` and `app/domains/market/app/handlers/game/market/handlers/grant_achievements.rb` -- the shape of a step the market's handler calls; events `CardsEntrusted`, `WantedChoicesApplied`, `CardListed`
- `game_trades` (`status`, `closed_at`, `low_player_id`, `high_player_id`), `Game::TradeAccepted`; `game_duels` (`mode`, `ending`, `ended_at`) with `game_duel_seats.player_id`, `Game::DuelFinished`
- `app/views/pages/how_it_works.html.erb`, both locales -- the seven missions and the duel sentence of the story's Notes
- `app/domains/market/app/queries/game/market/export_of.rb` -- says whether a ledger column is exported

## Tasks & Acceptance

**Execution:**
- [x] calendar -- the list of seven replaces the list of three, dealt in shuffled laps as AD-90 says
- [x] mission table, progress, handlers -- trade, duel, entrust and sale, with ties left out
- [x] ledger migration pair, `Mint`, `Entrusting`, port -- copies dated on the mint entry, two questions
- [x] How it works, mission names, both locales
- [x] tests -- every row of the story's Verification table

**Acceptance Criteria:**
- E65-REQ-03: WHEN one duel or trade ends, one job per player shall be enqueued, and none on a day whose missions do not count it.
- WHEN an entrustment is reconciled, the amounts shall be those of before the change.

## Implementation Notes

- Author's instruction (2026-12-25): the five stories are built in a chain, so this plan went on without a stop for approval; it has no open question.

## Plan Change Log

## Review Triage Log

| Finding | Verdict | Route | Evidence |
|---------|---------|-------|----------|
| One wanted-table validation that sells and entrusts enqueues two jobs for one player | low | reject | True and harmless: the two actions sit on two source rows with two times, and each job records its own mission once. One job would have to carry a time per mission. |
| Header comments in the new tests | low | reject | The repository's own habit in its test files, about half of the domain's. |
| One test is indented as if nested | low | patch | Fixed. |

## Design Notes

- The hub's tests need days whose missions they choose. Pick days by asking the calendar for one that holds the mission under test, never a date copied from its output.
- A lap that begins mid-day moves the missions the day already holds to the end of the new lap.

## Verification

**Commands:**
- `bin/rails test app/domains/game/test`, `bin/rails test app/domains/market/test`, `bin/rails test test/controllers` -- expected: green
- `npx vitest run`, `npm run format:check` -- expected: clean
- `bundle exec packwerk check`, `script/check_core_market_references`, `script/check_cross_domain_sql`, `script/check_cross_domain_writes`, `script/check_operation_steps`, `bin/rails zeitwerk:check`, `bin/rubocop` -- expected: clean
- `db/schema.rb` regenerated from the migrations -- expected: no drift
