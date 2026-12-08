require "test_helper"
require_relative "../../../support/market"
require_relative "../../../support/market_auctions"
require_relative "../../../support/market_orders"

class Game::Market::EligibleOrdersTest < ActiveSupport::TestCase
  include MarketAuctions
  include MarketOrders
  include MarketSettings

  setup do
    @seller = accounts_players(:player)
    @rare = catalog_card_seasons(:rare_card_one)
    @common = catalog_card_seasons(:common_card_one)
    @epic = catalog_card_seasons(:portal_one)
    @settings = open_market!
    @now = Time.current
  end

  def funded_buyer(player = buyer!) = player.tap { fund!(it, 100_000) }

  def eligible(card = @rare) = Game::Market::EligibleOrders.call(card.id, except: @seller.id, now: @now).to_a

  test "the best price comes first, then the oldest, then the lowest id" do
    at = 1.day.ago
    cheap = order!(funded_buyer, @rare, 500, created_at: 2.days.ago)
    newer = order!(funded_buyer, @rare, 900, created_at: @now)
    older = order!(funded_buyer, @rare, 900, created_at: at)
    tied = order!(funded_buyer, @rare, 900, created_at: at)

    assert_equal [ older, tied, newer, cheap ], eligible
  end

  test "the seller's own order, a removed owner's, one under the rarity's minimum, another game's and a closed one are skipped" do
    fund!(@seller, 1_000)
    order!(@seller, @rare, 900)
    order!(funded_buyer(accounts_players(:banned)), @rare, 900)
    order!(funded_buyer.tap { it.update_columns(deleted_at: 1.hour.ago) }, @rare, 900)
    order!(funded_buyer, @rare, @settings.minimum_price(:rare) - 1)
    order!(funded_buyer, @epic, 900)
    order!(funded_buyer, @rare, 900, expires_at: @now)
    order!(funded_buyer, @rare, 900).update!(status: "cancelled")

    assert_empty eligible
  end

  test "the minimum is the one of the order's own version" do
    order = order!(funded_buyer, @rare, 100, settings: open_market!(minimum_price_rare: 100))
    open_market!(minimum_price_rare: 200)

    assert_equal [ order ], eligible
  end

  test "an edition without a rarity has no eligible order" do
    order!(funded_buyer, @rare, 900)
    @rare.update_columns(rarity: nil)

    assert_empty eligible
    assert_empty Game::Market::EligibleOrders.best([ @rare.id ], except: @seller.id, now: @now)
  end

  test "the grid reads each edition's best order and leaves out the editions no order reaches" do
    buyer = funded_buyer
    best = order!(buyer, @rare, 900)
    order!(funded_buyer, @rare, 800)
    epic = order!(buyer, @epic, 300)
    legendary = catalog_card_seasons(:legendary_card_one)
    order!(funded_buyer, legendary, 900)

    assert_equal({ @rare.id => best, @epic.id => epic },
      Game::Market::EligibleOrders.best([ @rare.id, @epic.id, legendary.id ], except: @seller.id, now: @now))
  end

  test "the prices read every eligible price of each edition, best first, and leave out the editions no order reaches" do
    order!(funded_buyer, @rare, 800)
    order!(funded_buyer, @rare, 900)
    order!(funded_buyer, @epic, 300)
    legendary = catalog_card_seasons(:legendary_card_one)
    order!(funded_buyer, legendary, 900)

    assert_equal({ @rare.id => [ 900, 800 ], @epic.id => [ 300 ] },
      Game::Market::EligibleOrders.prices([ @rare.id, @epic.id, legendary.id ], except: @seller.id, now: @now))
  end

  test "an order on a Common or an Uncommon is never eligible, whatever its price" do
    uncommon = catalog_card_seasons(:uncommon_card_one)
    [ @common, uncommon ].each { order!(funded_buyer, it, 70_000) }

    assert_empty [ @common, uncommon ].flat_map { eligible(it) }
    assert_empty Game::Market::EligibleOrders.best([ @common.id, uncommon.id ], except: @seller.id, now: @now)
    assert_empty Game::Market::EligibleOrders.prices([ @common.id, uncommon.id ], except: @seller.id, now: @now)
  end
end
