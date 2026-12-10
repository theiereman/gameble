require "test_helper"
require "support/market_core_handlers"
require "support/market"
require "support/market_auctions"
require "support/market_orders"
require "support/market_sales"
require_relative "../../game/test/support/sale_entries"

class Game::Market::OrderSaleFeedTest < ActiveSupport::TestCase
  include MarketCoreHandlers
  include MarketAuctions
  include MarketOrders
  include MarketSales
  include MarketSettings
  include SaleEntries

  setup do
    @seller = accounts_players(:player)
    @buyer = accounts_players(:moderator)
    @other = accounts_players(:administrator)
    open_market!(feed_threshold_multiple: 10)
    @uncommon = catalog_card_seasons(:uncommon_card_one)
    @common = catalog_card_seasons(:common_card_one)
    fund!(@seller, 1_000)
    fund!(@buyer, 10_000)
    fund!(@other, 10_000)
  end

  def sell!(card, price, buyer: @buyer) = serve!(order!(buyer, card, price), card, seller: @seller)

  def insert(**row)
    now = Time.current
    base = { kind: "sale", player_id: @buyer.id, card_season_id: @common.id, rarity: 1, notable: true, occurred_at: now, created_at: now, updated_at: now }
    insert_feed_entry!(base.merge(row))
  end

  test "an uncommon sold to a buy order above the threshold is one entry naming the buyer and carrying the order" do
    order = sell!(@uncommon, 400)

    entry = sale_entry
    assert_equal [ @buyer.id, order.id, nil, @uncommon.id, 2 ], [ entry.player_id, entry.order_id, entry.listing_id, entry.card_season_id, entry.rarity ]
  end

  test "a common sold to an order just below the threshold is not an entry" do
    sell!(@common, 129)

    assert_equal 0, sale_entry_count
  end

  test "a common sold to an order at the threshold is an entry written in the sale's transaction" do
    order = sell!(@common, 130)

    assert_equal [ order.id ], sale_entry_values(:order_id)
  end

  test "the wanted table writes one entry per notable sale, by buyer then order, and never twice" do
    uncommon = order!(@buyer, @uncommon, 400)
    common = order!(@other, @common, 130)

    serve_from_table!({ @uncommon => uncommon, @common => common }, seller: @seller)

    expected = [ [ @buyer.id, uncommon.id ], [ @other.id, common.id ] ].sort
    assert_equal expected, sale_entry_values(:player_id, :order_id)
    event = Rails.configuration.event_store.read.of_type(Game::Market::WantedChoicesApplied).last
    market_core_handler(:sales).call(event)
    assert_equal 2, sale_entry_count
  end

  test "the database refuses a sale with both references, with neither, an order on another kind and an unknown order" do
    order = order!(@buyer, @common, 50)

    assert_raises(ActiveRecord::CheckViolation) { insert(listing_id: 1, order_id: order.id) }
    assert_raises(ActiveRecord::CheckViolation) { insert }
    assert_raises(ActiveRecord::CheckViolation) { insert(kind: "repost", order_id: order.id) }
    assert_raises(ActiveRecord::InvalidForeignKey) { insert(order_id: Game::Market::Order.maximum(:id) + 1_000) }
  end

  test "an order's entry is priced at the order's price" do
    sell!(@uncommon, 900)

    assert_equal [ 900 ], Game::FeedEntries.call(nil).select { it.entry.kind == "sale" }.map(&:price)
  end

  test "an order's entry is listed whatever the buyer's visibility, unless the buyer is banned" do
    order = sell!(@uncommon, 900)
    @buyer.update!(visibility: "private")

    assert_equal [ [ @buyer.id, 900 ] ], Game::NewFeedEntries.call(order_ids: [ order.id ]).map { [ it.player.id, it.price ] }
    assert_equal [ @buyer.id ], Game::FeedEntries.call(@other).select { it.entry.kind == "sale" }.map { it.player.id }
    assert_equal sale_entry, Game::VisibleFeedEntry.call(nil, sale_entry.token)

    @buyer.update_columns(banned_at: Time.current)
    assert_empty Game::NewFeedEntries.call(order_ids: [ order.id ])
    assert_nil Game::VisibleFeedEntry.call(nil, sale_entry.token)
  end
end
