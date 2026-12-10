require "test_helper"
require_relative "../../../support/market_core_handlers"
require_relative "../../../support/singleton_stub"
require_relative "../../../support/captured_metrics"

class Game::Handlers::MarketMetricsTest < ActiveSupport::TestCase
  include MarketCoreHandlers
  include SingletonStub
  include CapturedMetrics

  test "a served order counts once and records its price, naming no player" do
    counted = capture_metrics { publish(Game::Market::OrderServed.new(data: { order_id: 1, buyer_id: 2, seller_id: 3, card_season_id: 4, price: 120 })) }

    assert_equal [ [ :count, "market.order.served", nil ], [ :distribution, "market.order.served.price", 120 ] ], counted
  end
end
