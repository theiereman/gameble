---
title: 'The market sells Rare and above, five sales at a time'
type: 'feature'
ticket: ''
created: '2026-12-08'
status: 'built'
baseline_revision: '74529388bef51047169c0e38c7e71decc729dd53'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context:
  - '{project-root}/docs/design-system.md'
  - '{project-root}/_bmad-output/initiative-gameble/spec-gameble/market-economy.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Any rarity can be put on sale, and a seller opens as many auctions as they hold free copies. The author wants Commons and Uncommons off the market and a seller limited to 5 sales at once, with more room bought in PiCoins (author, 2026-12-08).

**Approach:** One rule names the rarities the market sells, and every operation and screen that opens a sale reads it. Open sales become a fourth capacity beside goals, custom sets and decks: 5 free, the next slots bought through the existing slot purchase.

## Boundaries & Constraints

**Always:**
- The market sells Rare, Epic and Legendary only: a Common or Uncommon has no auction and no direct sale. The direct sale to an order, its banner and the wanted table's À L'ORDRE choice go. A buy order must reach Rare at least, and a card published only below Rare takes no order (author, 2026-12-08).
- Sales and orders open on those two rarities at release run out: auctions settle as before, orders expire or are cancelled, and an unsold one is not relisted. No release task (author, 2026-12-08).
- Sale slots 6 to 10 start at 500, 1,000, 2,000, 3,000 and 5,000 PiCoins, the goal prices, editable in the back office (author, 2026-12-08).
- Both rules are enforced in the operations, under the seller's bank lock; a screen only stops offering what an operation refuses.
- A sale slot is a capacity slot like the others: bought by its number at the settings version read, its PiCoins destroyed, kept for good.
- An open sale is a listing with status `open` whose seller is the player, an ended one not yet closed included. The Archives' auctions have no seller and never count.
- A player already above the limit keeps their open sales and opens no other until they are under it.
- Entrusting, friend trades and the Archive shop keep every rarity.

**Never:**
- No change to bids, auction closing, the stamp, the commission or the entrustment values.
- No per-rarity setting is dropped and no history rewritten: past sales, served orders, their events and the export stay readable.
- No slot sold in the shop: the offer shows in context, at the limit.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Common at auction | A free Common or Uncommon copy, any entry point | No listing, no stamp | `:rarity_not_sold` |
| Order below Rare | A price under the Rare minimum, or a card with no edition at Rare or above | No order, nothing held | `:order_below_minimum`, naming the lowest sold rarity |
| Order placed before | An open order reaching only Common or Uncommon | Stays open, served by nothing, expires with its PiCoins returned | None |
| Sixth sale | 5 open sales, no slot bought | No listing, no stamp | `:sale_slots_full`; the sale form offers slot 6 at its price |
| Sale after a slot | 5 open sales, slot 6 bought | The listing opens | None |
| Room freed | A sale ends, is cancelled or withdrawn | The next sale opens | None |
| Batch past the room | Wanted table asks 3 auctions, room for 1 | Nothing applied | The lines past the room are refused, as an unpaid stamp is |
| Two sales at once | Two requests at 4 open sales | One opens | The other gets `:sale_slots_full` |

</frozen-after-approval>

## Code Map

Domain root `D = app/domains/game/app`.

- `D/models/game/market/direct_sale.rb` -- the only rarity rule today (`RARITIES = %w[common uncommon]`); readers: `sell_to_order.rb:50`, `apply_wanted_choices.rb:95`, `D/queries/game/market/wanted_table.rb:8,25`, `app/controllers/market/sales_controller.rb:103`, `app/helpers/market_sales_helper.rb:44`.
- `D/operations/game/market/list_card.rb` -- reads rarity at `rarity_of`, under `lock_bank`; both gates go here. `listing_opening.rb#open_listing` is the only player listing writer, also called by `apply_wanted_choices.rb:197`.
- `D/operations/game/market/apply_wanted_choices.rb` -- `CHOICES`, `direct_sale_only` (94-98), `still_drawn` (112-129), `fields_valid` (147-162, line refusals), `apply` (180-202, one listing per auction copy).
- `D/operations/game/market/sell_to_order.rb`, `order_serving.rb`, `D/queries/game/market/best_eligible_order.rb`, `eligible_orders.rb#draw` -- reachable only for Common and Uncommon.
- `D/models/game/market/order.rb:18-22` (`reaching`), `D/queries/game/market/order_rarities.rb` -- which rarities an order reaches; read by `place_order.rb:44`, `reprice_order.rb:51`, `refresh_wanted.rb:19-25`, `player_orders.rb:24`, `app/controllers/market/orders_controller.rb:52-53`.
- `D/queries/game/market/wanted_copies.rb` -- free copies other players want, any rarity (goal rows carry no rarity); feeds the SOUGHT tab, the card detail's wanted line and `app/controllers/concerns/market/set_apart.rb`.
- `D/models/game/market/listing.rb` -- `open_now`; index `[seller_id, status]` exists. No count query exists yet.
- `D/queries/game/capacity.rb` -- `FREE`, `CEILING`, `limit`; `D/models/game/market/settings_rules.rb:15-17` derives `slot_price_<kind>_<n>` from them, so a new kind needs its columns. `D/operations/game/buy_slot.rb` and `D/queries/game/slot_offer.rb` take any kind.
- `db/schema.rb:430-439` -- `game_capacity_slots` kind check lists `goal`, `custom_set`, `deck`; `bought` 1 to 5 already fits. Settings slot columns at 1162-1173.
- `app/controllers/slot_purchases_controller.rb` -- `KINDS`, `bought`; `config/routes.rb:134-135` constrain `capacity`. Offer in context: `app/views/duels/_decks.html.erb` is the model.
- `app/controllers/market/sales_controller.rb` -- `create` (also the capsule's JSON quick sale), `sell`, `SALE_REFUSAL_SLOTS` in `app/helpers/market_sales_helper.rb:10-19`; views `app/views/market/sales/` (`_cell`, `_summary`, `_order_banner`, `_fields`).
- Other entry points: `app/views/cards/_detail.html.erb:215-231`, `app/views/boosters/_card.html.erb:34-37` with `app/helpers/boosters_helper.rb:30-36` and `app/frontend/lib/booster_market.ts`, `app/views/market/buyers/`, `app/views/market/my_sales/show.html.erb:11-14`.
- Wanted table UI: `app/helpers/market_wanted_choices_helper.rb:12-31`, `app/views/market/wanted_choices/_line.html.erb`, `app/frontend/lib/wanted_table.ts:82-143`.
- Sale form script: `app/frontend/lib/listing_form.ts`, `listing_form_view.ts:102-118`, `app/frontend/controllers/listing_form_controller.ts:49-51,173-180`.
- Copy: `errors.game.*`, `market.sales.*`, `market.wanted_choices.*`, `market.orders.*`, `slot_purchases.*`, `back_office.markets.settings.{labels,help}`, `pages.how_it_works.{orders,wanted,market,shop}` in both locales; `app/views/pages/_market_rules.html.erb`, `_market_trading.html.erb`.
- Tests leaning on Common fixtures: `list_card_test.rb`, `order_backed_auction_test.rb`, `wanted_notices_test.rb`, `order_conversion_race_test.rb`, `order_notices_test.rb` call `ListCard` on a Common; `test/support/market_listings.rb#listing!` inserts rows and is unaffected.

## Tasks & Acceptance

**Execution:**
- [x] `D/models/game/market/sold_rarities.rb` -- new rule (Rare, Epic, Legendary) replacing `direct_sale.rb`, with `rarity?` and `edition_ids` -- one place says what the market sells.
- [x] `D/operations/game/market/list_card.rb`, `apply_wanted_choices.rb` -- refuse a rarity not sold (`:rarity_not_sold`); drop the `order` choice and its serving path -- the rule holds whatever the screen.
- [x] `D/operations/game/market/sell_to_order.rb`, `order_serving.rb`, `best_eligible_order.rb`, `eligible_orders.rb#draw`, `sales#sell` and its route -- remove, with their tests; keep `OrderServed`, the `served` status, the export and the alt signal -- history stays readable.
- [x] `D/models/game/market/order.rb`, `order_rarities.rb`, `wanted_copies.rb` -- an order reaches sold rarities only, and a wanted copy is a sold rarity -- no order or wanted line with no outlet.
- [x] `db/migrate/*` (three), `db/schema.rb` -- widen the kind check to `sale` (added unvalidated, validated, old one dropped) and add `slot_price_sale_6..10` with defaults -- expand/contract.
- [x] `D/queries/game/capacity.rb`, `D/queries/game/market/open_sales.rb` (new) -- `sale: 5` free, 10 at most; the seller's open listings counted.
- [x] `list_card.rb`, `apply_wanted_choices.rb` -- refuse past `Capacity.limit(player, :sale)` (`:sale_slots_full`), per auction copy in the table.
- [x] `app/controllers/slot_purchases_controller.rb`, `config/routes.rb`, `app/views/slot_purchases/` -- kind `sales`; a bought slot returns to the sale form with the copy chosen.
- [x] `app/controllers/market/sales_controller.rb`, `app/views/market/sales/`, `app/helpers/market_sales_helper.rb`, `app/views/market/my_sales/show.html.erb` -- the grid lists sold rarities with one line saying why; no order banner; at the limit the submit opens the slot purchase; MES VENTES shows sales against the limit.
- [x] `app/views/cards/_detail.html.erb`, `app/helpers/boosters_helper.rb`, `app/views/boosters/_card.html.erb`, `app/controllers/market/orders_controller.rb` -- sell and order actions only where a sold rarity exists.
- [x] `app/helpers/market_wanted_choices_helper.rb`, `app/views/market/wanted_choices/`, `app/frontend/lib/{wanted_table,listing_form,listing_form_view,booster_market}.ts`, `app/frontend/controllers/listing_form_controller.ts` -- two choices a line, no direct-sale branch, with their vitest files.
- [x] `config/locales/en.yml`, `fr.yml`, `app/views/pages/_market_rules.html.erb`, `_market_trading.html.erb` -- new and reworded copy, the dead keys removed.
- [x] `test/domains/game/market/`, `test/controllers/market/`, `test/controllers/slot_purchases_controller_test.rb`, `test/system/market_sales_test.rb`, `test/system/capacity_slots_test.rb` -- the matrix, the rarity refusals, the tests above moved to a Rare; `market_direct_sale_test.rb` removed.
- [x] `spec-gameble/spec-gameble.md`, `spec-gameble/market-economy.md`, `architecture-gameble/architecture-gameble.md`, `ux-gameble/EXPERIENCE.md` (own commit) -- state both rules, dated; new French copy marked "to approve".

**Acceptance Criteria:**
- Given a free Common or Uncommon copy, when its holder tries any market sale (form, capsule, wanted table, a posted request), then no listing opens and no screen offers it.
- Given a card published only as Common or Uncommon, when a player opens it, then no buy order is offered and one posted is refused.
- Given a Common auction opened before the change, when it ends, then it settles as before.
- Given 5 open sales, when the seller opens the sale form, then the sixth slot's price shows and buying it returns to the form, able to list.
- Given a sale slot price changed in the back office, when a player buys with the old version, then `:amounts_changed`.

## Implementation Notes

Built on 2026-12-08, uncommitted on `develop`.

- `SoldRarities` has `rarity?`, `tiers` and `of_cards`; `edition_ids` was not written, nothing reading it.
- `OrderServed`, the `served` status and the `sales` of `WantedChoicesApplied` keep their handlers; nothing publishes a direct sale any more, so their tests replay one through `test/support/market_sales.rb` (`serve!`, `serve_from_table!`).
- The slot offer shows only when the open sales equal the limit and the market is open. Above the limit, at the ceiling or with the market suspended the form says the slots are taken and its submit is disabled.
- At the limit the submit gives way to a link opening the purchase dialog, aimed at the chosen copy by `listing_summary_controller.ts`. `Market::SalesController#new` answers HTML to the redirect a Turbo form follows after the purchase, which asks for a stream.
- The wanted table names auctions past the sale slots in its dock before validation, and its prefill entrusts a line that does not fit the slots left; the operation refuses those lines whatever the script did.
- The order screen of a card published only below Rare keeps the cancel of an order still running there.
- The rules page shows a dash for the stamp and minimum price of Common and Uncommon.
- Tests moved to a Rare beyond those the Code Map names: the goal orders, card detail, shop panel, bell, push and wanted notice tests, and `test/system/goal_orders_test.rb`.
- `bundle exec i18n-tasks unused` exits 1 before and after this change (dynamic keys it cannot see); against the list taken before, the removed direct sale left no key and the one new entry is `market.wanted_choices.strings.over_slots`, read by the script as its siblings are.
- New and reworded French copy is listed in `ux-gameble/EXPERIENCE.md` (Copy deck, Rare and above, sale slots), marked to approve.

## Plan Change Log

## Review Triage Log

Pass 1, 2026-12-08, quick lens: 8 findings; high 0, medium 2, low 5, false 0, maybe-false 0; 1 rejected as a plan edit, 1 rejected as low.

| # | Finding | Verdict | Route | Evidence |
|---|---|---|---|---|
| 1 | MES VENTES offers REMETTRE EN VENTE on an unsold Common or Uncommon | medium | patch | `SellerListings.relistable_among` filters on the latest listing and a free copy, never on rarity; the link opens a form with nothing chosen. The relist is offered for sold rarities only. |
| 2 | A sale refused `:sale_slots_full` can redraw with no message | low | patch | The `:slots` refusal draws only inside the summary's slots block; with no free sold copy the form is absent and `new.html.erb` passes `slots: %i[grid form]`. The refusal falls back to a slot that is drawn. |
| 3 | A slot bought from a card's sale form returns to the general form | low | patch | `SlotPurchasesController#aim` carries `ref` only; the card slug is carried too and the redirect goes back to that card's form. |
| 4 | Development seeds list and order what the market now refuses | medium | patch | `db/seeds.rb` offers any rarity and prices orders at the lowest minimum of all five; `db/seeds/edition_sales.rb#first_free_edition` takes any rarity. A developer's `db:seed` builds an empty market. Seeds read the sold rarities. |
| 5 | The plan names `test/system/capacity_slots_test.rb`, untouched by the diff | low | rejected | The fix edits this plan; the purchase flow is covered by the system test in `market_sales_test.rb`. |
| 6 | MES ORDRES still notes "every edition" on an order | low | patch | `market.my_orders.all_editions` in both locales; the order form's lead was reworded, this note was not. |
| 7 | An order served by a Common before the change shows no rarity pill | low | rejected | `PlayerOrders` reads `OrderRarities`, now sold rarities only; the row still names the edition received and leaves the list 7 days after it was served. Reading the rarities an ended order reached under the old rule needs a second rule kept for a week. |
| 8 | `@market_open` in `CardsController` is read by no view; the slot routes' comment names three capacities | low | patch | grep finds `@market_open` only on the two lines of `cards_controller.rb`; `config/routes.rb` comment above `slots/:capacity/:slot`. |

## Design Notes

A sale slot reuses `BuySlot` unchanged: it reads its kinds from `Capacity::FREE`. Only the count is new, and it must be read after `lock_bank`, which `CancelListing`, `CloseAuction` and `WithdrawListing` also hold, so a sale freed and a sale opened never race.

Build in two passes, the rarity rule first, the sale capacity second, running the domain tests between them.

Other sessions write in this checkout: touch only this plan's files, leave everything uncommitted, and never push.

## Verification

Prefix every `bin/rails test` with `PARALLEL_WORKERS=4`; the whole system suite and `bin/ci` exhaust this machine's memory, so run only the files named here.

**Commands:**
- `bin/rails test test/domains/game test/controllers/market test/controllers/slot_purchases_controller_test.rb test/controllers/how_it_works_test.rb` -- expected: green
- `bin/rails test test/system/market_sales_test.rb test/system/market_wanted_table_rarity_test.rb test/system/capacity_slots_test.rb test/system/booster_test.rb` -- expected: green
- `npm run test:js && npm run format:check && npm run lint:css` -- expected: green
- `bundle exec packwerk check && bin/rails zeitwerk:check && bundle exec i18n-tasks unused && script/check_planning_references && script/check_file_sizes` -- expected: clean
