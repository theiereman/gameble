---
title: 'Staff review of tied accounts'
type: feature
ticket: ''
created: '2026-12-21'
status: built
baseline_revision: 'b98a4552b13521a7a7dff9b0c8462058dbc3fa97'
route: full
route_source: auto
risk: medium
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** A tying alt-account signal silently excludes two players' duels, sales and stakes from one another. Staff are not told and cannot overrule a false positive (seen in production: two war opponents tied by `minimum_price_sales`).

**Approach:** Every tie without a staff decision appears in the existing staff queue with its live badge. Staff decide "linked" or "not linked" with one button each; the decision is stored per pair and survives the nightly rebuild.

**Decisions (author):** a decision covers the pair, all signals, for good; a "linked" button clears the queue item and keeps the tie; a decision can be undone from the signals page, which puts the pair back in the queue.

Success signal: after "not linked", the pair's war duels count at once and still do after the next refresh.

## Boundaries & Constraints

**Always:** writes go through operations publishing one event; moderators and administrators only; strings in `en.yml` and `fr.yml`; the signal stays listed on the signals page whatever the decision; deleting an account deletes its decisions.

**Never:** change detection thresholds; change which signals tie; remove the exclusion of tied accounts from war duels; attach trade duels to wars (separate matter); add an email or push channel.

</frozen-after-approval>

## Code Map

All market paths are under `app/domains/market/`.

- `app/operations/game/market/refresh_alt_signals.rb` -- rebuilds `AltSignal` and `TiedAccount` nightly (delete_all + insert); ties are still stored whatever the decision
- `app/queries/game/market/alt_signals.rb` -- `ties` also feeds `TiedBids`, `OrderSalesToTiedBuyer`, `ArchivePurchasesOfTiedDeposit`; an unlinked pair must not feed them
- `app/queries/game/market/tied_accounts.rb`, `sale_revenue.rb` -- the only readers of `TiedAccount` for effects; both must ignore unlinked pairs
- `app/queries/game/market/alt_signal_rows.rb` -- rows for the back-office page
- `handlers/release_player_market.rb` (under `app/`) -- drops a deleted account's signals and ties
- `app/models/staff_queue.rb`, `staff_queue_stream.rb` -- queue items and live badge events
- `app/views/staff_queues/_row.html.erb`, `app/controllers/staff_queue_names_controller.rb`, `app/policies/staff_queue_name_policy.rb` -- pattern for in-queue decisions
- `app/controllers/back_office/market_signals_controller.rb`, `app/views/back_office/market_signals/show.html.erb` -- signals page

## Tasks & Acceptance

**Execution:**
- [x] `db/migrate/`, `db/schema.rb` -- table `game_market_tie_reviews` (ordered pair, decision, staff, date), unique on the pair -- survives the rebuild
- [x] market operations `ReviewTie` and `ReopenTie` + events -- record or remove the decision; readers make it take effect at once
- [x] `tied_accounts.rb`, `sale_revenue.rb` -- one shared scope leaving unlinked pairs out
- [x] `refresh_alt_signals.rb`, `alt_signals.rb` -- dependent signals ignore unlinked pairs; publish one event when an undecided tie appears
- [x] `staff_queue.rb`, `staff_queue_stream.rb`, `_row.html.erb`, a staff-queue controller, policy, routes -- queue item with both buttons, live badge
- [x] signals page -- show each tie's decision, with an undo button
- [x] `release_player_market.rb` -- delete decisions
- [x] tests in `app/domains/market/test`, `test/policies`, `test/controllers` -- one layer per assertion

**Acceptance Criteria:**
- WHEN a refresh finds an undecided tie, the system shall list it in the staff queue and count it in the badge.
- WHEN staff mark it "not linked", the system shall stop treating the pair as tied immediately and after later refreshes.
- WHEN staff mark it "linked", the system shall keep the tie and remove the queue item.
- WHEN staff undo a decision, the system shall restore the tie and list the pair in the queue again.
- IF a non-staff player posts a decision, THEN the system shall refuse it.

## Verification

**Commands:**
- `bin/rails test app/domains/market/test test/policies test/controllers` -- expected: green
- `bin/rails zeitwerk:check`, `bundle exec packwerk check`, `bin/ci` -- expected: green

Worktree setup: run `npm ci` first; use your own test database (`DATABASE_URL` ending in `/gameble_test_tied`, same credentials and port as `config/database.yml`) and `PARALLEL_WORKERS=4`. With that override append `db:schema:dump` when regenerating `db/schema.rb`, and `rm -f tmp/migrated_schema.rb` first.

## Review Triage Log

Pass 1 (quick): 0 high, 1 medium, 3 low, 0 false. 

- low, patch -- live badge stale when ties vanish: `publish` only on appearance. Sent to the implementer.
- low, rejected -- tie age reset nightly by delete_all/insert: real but staff-only ordering on a handful of rows; the fix needs a stored first-seen date.
- medium, patch -- privacy page omits stored decisions. Sent to the implementer.
- low, patch -- added intent comments break the comment rule; fix is deletion. Sent to the implementer.
