require "test_helper"
require "support/market_auctions"
require "support/market_bidding"
require "support/market"
require "support/cancelled_order"

class Game::Market::CancelOrderTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include MarketAuctions
  include MarketBidding
  include MarketSettings
  include CancelledOrder

  test "a cancel releases the held price, free, and publishes one OrderCancelled" do
    assert cancel.success?

    assert_equal "cancelled", @order.reload.status
    assert_equal [ 1_000, 0 ], figures(@player)
    release = Game::Market::LedgerEntry.find_by!(order_id: @order.id, kind: "release")
    assert_equal [ 300, -300, @settings.id ], release.attributes.values_at("available_delta", "committed_delta", "settings_id")
    assert_equal [ @order.id ], events_of_type(Game::Market::OrderCancelled).map { it.data[:order_id] }
  end

  test "a cancel works while the market is closed" do
    close_market!(first_opened_at: 1.day.ago)

    assert cancel.success?
    assert_equal [ 1_000, 0 ], figures(@player)
  end

  test "a second cancel refuses and moves nothing" do
    cancel

    assert_no_difference(-> { Game::Market::LedgerEntry.count }) { assert_equal :order_not_open, cancel.failure }
  end

  test "an order served before the cancel is refused as served and moves nothing" do
    @order.update_columns(status: "served", seller_id: accounts_players(:moderator).id, served_card_season_id: catalog_card_seasons(:rare_card_one).id,
      served_at: Time.current, average_after_sale: 300)

    assert_no_difference([ -> { Game::Market::LedgerEntry.count }, -> { Rails.configuration.event_store.read.count } ]) do
      assert_equal :order_served, cancel.failure
    end
    assert_equal "served", @order.reload.status
  end

  test "another player's order or an unknown one is not found" do
    assert_equal :order_not_found, cancel(player: accounts_players(:moderator)).failure
    assert_equal :order_not_found, cancel(order_id: 0).failure
    assert_equal "open", @order.reload.status
  end
end
