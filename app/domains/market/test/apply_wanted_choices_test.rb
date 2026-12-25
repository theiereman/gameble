require "test_helper"
require "support/singleton_stub"
require "support/holdings"
require "support/market"
require "support/market_auctions"
require "support/market_bidding"
require "support/market_listings"
require "support/market_orders"
require_relative "../../game/test/support/capacity_slots"

class Game::Market::ApplyWantedChoicesTest < ActiveSupport::TestCase
  include SingletonStub
  include Holdings
  include MarketAuctions
  include MarketBidding
  include MarketListings
  include MarketOrders
  include MarketSettings
  include CapacitySlots

  Choices = Game::Market::ApplyWantedChoices

  setup do
    @seller = accounts_players(:player)
    @buyer = accounts_players(:moderator)
    @other = accounts_players(:administrator)
    @rare = catalog_card_seasons(:rare_card_one)
    @common = catalog_card_seasons(:common_card_one)
    @uncommon = catalog_card_seasons(:uncommon_card_one)
    @epic = catalog_card_seasons(:portal_one)
    @settings = open_market!
    fund!(@buyer, 10_000)
    fund!(@other, 10_000)
  end

  def apply(lines, player: @seller, settings_token: Game::Market::CurrentSettings.call.token)
    Game::Market::ApplyWantedChoices.new.call(player:, lines:, settings_token:)
  end

  def auction(card, copies: 1, price: 100, hours: 24) = { card_season_id: card.id, copies:, choice: "auction", starting_price: price, duration_hours: hours }

  def entrust(card, copies: 1) = { card_season_id: card.id, copies:, choice: "entrust" }

  def copies(player, card) = Game::HoldingFacts.call.find_by(player_id: player.id, card_season_id: card.id)&.attributes&.values_at("quantity", "reserved")

  def deposited(card) = Game::Market::ArchiveDeposit.find_by(player_id: @seller.id, card_season_id: card.id)&.quantity

  def nothing_moves(&)
    assert_no_difference([ -> { Game::Market::LedgerEntry.count }, -> { Game::HoldingFacts.call.sum(:quantity) }, -> { Game::HoldingFacts.call.sum(:reserved) },
      -> { Game::Market::Listing.count }, -> { Game::Market::ArchiveDeposit.sum(:quantity) }, -> { Game::Market::Order.where(status: "open").count },
      -> { Rails.configuration.event_store.read.count } ], &)
  end

  def refused(lines, **)
    result = nil
    nothing_moves { result = apply(lines, **) }
    result.failure
  end

  test "an auction and an entrustment apply together in one post that reconciles" do
    hold(@seller, @rare.id, 2)
    hold(@seller, @common.id, 2)
    fund!(@seller, 100)
    before = Game::Market::LedgerEntry.maximum(:id)

    result = apply([ auction(@rare, copies: 2, price: 100, hours: 72), entrust(@common, copies: 2) ])

    applied = result.value!
    listings = Game::Market::Listing.where(seller_id: @seller.id).order(:id)
    assert_equal listings.map { Choices::Listed.new(line: 0, listing: it) }, applied.listed
    assert_equal [ Choices::Entrusted.new(line: 1, copies: 2, minted: 20) ], applied.entrusted
    assert_empty applied.skipped
    assert_equal [ 2, 2 ], copies(@seller, @rare)
    assert_equal [ [ "open", 100, 72, @rare.id ] ] * 2, listings.pluck(:status, :starting_price, :duration_hours, :card_season_id)
    assert_equal [ [ 0, 0 ], 2 ], [ copies(@seller, @common), deposited(@common) ]
    entries = Game::Market::LedgerEntry.where("id > ?", before)
    assert_equal [ *listings.map { [ @seller.id, "stamp", -@settings.stamp(:rare), 0, it.id ] }, [ @seller.id, "mint", 20, 0, nil ] ],
      entries.order(:id).pluck(:player_id, :kind, :available_delta, :committed_delta, :listing_id)
    assert_equal [ nil, nil, 2 ], entries.order(:id).pluck(:copies)
    assert_equal 1, entries.distinct.count(:created_at)
    assert_equal [ @settings.id ], entries.distinct.pluck(:settings_id)
    assert_equal [ 100 - 2 * @settings.stamp(:rare) + 20, 0 ], figures(@seller)
    assert Game::Market::ReconcileWallets.call.balanced?
    assert_equal [ { seller_id: @seller.id, sales: [], listing_ids: listings.map(&:id), entrusted: [ { card_season_id: @common.id, quantity: 2 } ], converted: [] } ],
      events_of_type(Game::Market::WantedChoicesApplied).map(&:data)
    assert_equal 1, Rails.configuration.event_store.read.stream(Game::Operation.stream_name(@seller.id)).of_type(Game::Market::WantedChoicesApplied).count
    assert_empty [ Game::Market::CardListed, Game::Market::CardsEntrusted, Game::Market::OrderServed ].flat_map { events_of_type(it) }
  end

  test "an auction line on a Common or an Uncommon is refused with its line and its code, and nothing moves" do
    hold(@seller, @rare.id, 1)
    hold(@seller, @common.id, 1)
    hold(@seller, @uncommon.id, 1)
    fund!(@seller, 100)

    failure = refused([ auction(@rare), auction(@common, price: 13), auction(@uncommon, price: 34) ])

    assert_equal [ :invalid_choices, [ Choices::Refused.new(line: 1, code: :rarity_not_sold), Choices::Refused.new(line: 2, code: :rarity_not_sold) ] ], failure
    assert_equal "Le marché vend les cartes Rares et plus. Confiez cette carte ou échangez-la avec un ami.",
      I18n.with_locale(:fr) { Choices.failure_message(:rarity_not_sold) }
  end

  test "an auction line at or below an order converts it inside the one transaction, with one event carrying it" do
    hold(@seller, @rare.id, 1)
    fund!(@seller, 100)
    leader = order!(@buyer, @rare, 900)

    applied = apply([ auction(@rare, price: 800) ]).value!

    listing = applied.listed.sole.listing.reload
    assert_equal [ @buyer.id, 900, 800, "bid" ], listing.attributes.values_at("leader_id", "leader_maximum", "current_price") + [ leader.reload.status ]
    assert_equal [ { order_id: leader.id, owner_id: @buyer.id, listing_id: listing.id, price: 900, status: "bid" } ], applied.converted
    assert_equal [ { order_id: leader.id, owner_id: @buyer.id, listing_id: listing.id, price: 900, status: "bid" } ],
      events_of_type(Game::Market::WantedChoicesApplied).sole.data[:converted]
    assert_equal [ [ @buyer.id, 900 ] ], entries_of(listing, kind: "hold").pluck(:player_id, :committed_delta)
    assert_equal [ [ @buyer.id, -900 ] ], Game::Market::LedgerEntry.where(order_id: leader.id, kind: "release").pluck(:player_id, :committed_delta)
    assert_equal [ 9_100, 900 ], figures(@buyer)
    assert_equal [ 1, 1 ], [ Game::Market::Bid.where(listing_id: listing.id).count, events_of_type(Game::Market::WantedChoicesApplied).size ]
    assert Game::Market::ReconcileWallets.call.balanced?
  end

  test "an auction line above every order leaves them open" do
    hold(@seller, @rare.id, 1)
    fund!(@seller, 100)
    order = order!(@other, @rare, 900)

    applied = apply([ auction(@rare, price: 950) ]).value!

    assert_equal [ "open", [] ], [ order.reload.status, applied.converted ]
    assert_nil applied.listed.sole.listing.leader_id
  end

  test "a stamp is paid from the same validation's entrustment within the cap" do
    hold(@seller, @rare.id, 1)
    hold(@seller, @common.id, 1)
    fund!(@seller, 15)

    assert apply([ auction(@rare), entrust(@common) ]).success?

    assert_equal [ 5, 0 ], figures(@seller)
  end

  test "auction lines whose stamps run past the funds are refused from the first one short" do
    hold(@seller, @rare.id, 2)
    hold(@seller, @epic.id, 1)
    fund!(@seller, 30)

    failure = refused([ auction(@rare), auction(@rare), auction(@epic, price: 300) ])

    short = 2 * @settings.stamp(:rare) + @settings.stamp(:epic) - 30
    assert_equal [ :invalid_choices, [ Choices::Refused.new(line: 1, code: :stamp_not_covered, amount: short),
      Choices::Refused.new(line: 2, code: :stamp_not_covered, amount: short) ] ], failure
    assert_equal "Il vous manque #{short} PiCoins pour le timbre.",
      I18n.with_locale(:fr) { Choices.failure_message(:stamp_not_covered, amount: failure.last.first.amount) }
  end

  test "auction copies past the sale slots left are refused from the first line past the room, and nothing applies" do
    hold(@seller, @rare.id, 2)
    hold(@seller, @epic.id, 1)
    hold(@seller, @common.id, 1)
    fund!(@seller, 1_000)
    4.times { listing!(seller: @seller, card_season: @rare, starting_price: 78) }

    failure = refused([ auction(@rare), entrust(@common), auction(@rare), auction(@epic, price: 300) ])

    assert_equal [ :invalid_choices, [ Choices::Refused.new(line: 2, code: :sale_slots_full), Choices::Refused.new(line: 3, code: :sale_slots_full) ] ], failure
  end

  test "one line of several copies past the room is refused whole" do
    hold(@seller, @rare.id, 3)
    fund!(@seller, 1_000)
    4.times { listing!(seller: @seller, card_season: @rare, starting_price: 78) }

    assert_equal [ :invalid_choices, [ Choices::Refused.new(line: 0, code: :sale_slots_full) ] ], refused([ auction(@rare, copies: 3) ])
  end

  test "auction copies that fill the room exactly apply, a bought slot counted, and entrusted copies take no slot" do
    hold(@seller, @rare.id, 2)
    hold(@seller, @common.id, 9)
    fund!(@seller, 1_000)
    4.times { listing!(seller: @seller, card_season: @rare, starting_price: 78) }
    own_slots(@seller, kind: :sale, bought: 1)

    applied = apply([ auction(@rare, copies: 2), entrust(@common, copies: 9) ]).value!

    assert_equal [ 2, 9, 6 ], [ applied.listed.size, applied.entrusted.sole.copies, Game::Market::OpenSales.call(@seller) ]
    assert_equal [ :invalid_choices, [ Choices::Refused.new(line: 0, code: :not_enough_copies), Choices::Refused.new(line: 0, code: :sale_slots_full) ] ],
      refused([ auction(@rare) ])
  end

  test "an entrusted copy leaves the order on its card open" do
    order = order!(@buyer, @rare, 900)
    hold(@seller, @rare.id, 1)

    assert apply([ entrust(@rare) ]).success?

    assert_equal [ "open", 1 ], [ order.reload.status, deposited(@rare) ]
  end

  test "every invalid field is named with its line" do
    legendary = catalog_card_seasons(:legendary_card_one)
    legendary.update_columns(rarity: nil)
    hold(@seller, @rare.id, 2)
    hold(@seller, @epic.id, 1)
    hold(@seller, @uncommon.id, 2, reserved: 1)
    hold(@seller, legendary.id, 1)
    fund!(@seller, 1_000)

    failure = refused([ auction(@rare, price: "abc"), auction(@rare, price: 50), auction(@epic, price: 300, hours: 5), entrust(@uncommon, copies: 2),
      entrust(legendary) ])

    assert_equal [ :invalid_choices, [ [ 0, :invalid_price ], [ 1, :start_below_minimum, @settings.minimum_price(:rare) ], [ 2, :invalid_duration ],
      [ 3, :not_enough_copies ], [ 4, :no_rarity ] ].map { |line, code, amount| Choices::Refused.new(line:, code:, amount:) } ], failure
    assert_equal "Au moins #{@settings.minimum_price(:rare)} pour une rare.",
      I18n.with_locale(:fr) { Choices.failure_message(:start_below_minimum, amount: failure.last[1].amount, rarity: "rare") }
  end

  test "a malformed line is refused before anything is read" do
    hold(@seller, @rare.id, 1)

    failure = refused([ { card_season_id: "x", copies: 1, choice: "entrust" }, entrust(@rare, copies: 0), { card_season_id: @rare.id, copies: 1, choice: "gift" },
      { card_season_id: @rare.id, copies: 1, choice: "order" }, entrust(@rare), "line" ])

    assert_equal [ :invalid_choices, [ 0, 1, 2, 3, 5 ].map { Choices::Refused.new(line: it, code: :invalid_choice) } ], failure
  end

  test "copies over the cap are skipped and kept while the rest applies" do
    open_market!(daily_cap: 60)
    hold(@seller, @rare.id, 2)
    hold(@seller, @common.id, 1)

    applied = apply([ entrust(@rare, copies: 2), entrust(@common) ]).value!

    assert_equal [ Choices::Entrusted.new(line: 0, copies: 1, minted: 50), Choices::Entrusted.new(line: 1, copies: 1, minted: 10) ], applied.entrusted
    assert_equal [ Choices::Skipped.new(line: 0, copies: 1) ], applied.skipped
    assert_equal [ [ 1, 0 ], 1, 1 ], [ copies(@seller, @rare), deposited(@rare), deposited(@common) ]
    assert_equal [ 60, 0 ], figures(@seller)
  end

  test "a table whose every copy is over the cap applies nothing" do
    open_market!(daily_cap: 100)
    fund!(@seller, 100)
    hold(@seller, @common.id, 1)

    assert_equal :nothing_fits, refused([ entrust(@common) ])
  end

  test "an already listed copy keeps its reservation beside the new auctions" do
    hold(@seller, @rare.id, 3)
    fund!(@seller, 100)
    listed = Game::Market::ListCard.new.call(player: @seller, card_season_id: @rare.id, starting_price: 100, duration_hours: 24, settings_token: @settings.token).value!

    assert apply([ auction(@rare), entrust(@rare) ]).success?

    assert_equal [ [ 2, 2 ], "open" ], [ copies(@seller, @rare), listed.reload.status ]
  end

  test "an empty table, a closed market, a stale version, a removed seller and a deadlock are refused" do
    hold(@seller, @common.id, 1)

    assert_equal :empty_batch, refused([])
    assert_equal :amounts_changed, refused([ entrust(@common) ], settings_token: "stale")
    stub_singleton(Game::Market::Ledger, :post, ->(*) { raise ActiveRecord::Deadlocked }) do
      assert_equal :market_busy, refused([ entrust(@common) ])
    end
    close_market!
    assert_equal :market_closed, refused([ entrust(@common) ])
    @seller.update_columns(banned_at: Time.current)
    assert_equal :player_required, refused([ entrust(@common) ])
  end
end
