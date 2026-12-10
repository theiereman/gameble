require "test_helper"
require_relative "../../support/market_listings"
require_relative "../../support/market"
require_relative "../../support/converted_orders"

class Game::Market::ConvertedOrderStreamsTest < ActiveSupport::TestCase
  include MarketListings
  include MarketSettings
  include ConvertedOrders

  test "the stream and the push readers read no converted order" do
    assert_equal [ { player_id: @seller.id, balance: true } ], PlayerStream.notices(@listed)
    assert_equal [ { player_id: @seller.id, balance: true } ], PlayerStream.notices(@applied)
    assert_empty MarketPushNotice.notices(@listed)
    assert_empty MarketPushNotice.notices(@applied)
  end
end
