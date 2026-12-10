require "test_helper"
require "support/market_listings"
require "support/market"
require "support/converted_orders"

# An event stored before an opening converted orders carries no converted key; every reader of it reads none.
class Game::Market::ConvertedOrdersTest < ActiveSupport::TestCase
  include MarketListings
  include MarketSettings
  include ConvertedOrders

  test "the reader gives no rows and no owners" do
    [ @listed, @applied ].each do |event|
      assert_empty Game::Market::ConvertedOrders.rows(event.data)
      assert_empty Game::Market::ConvertedOrders.owner_ids(event.data)
    end
  end

  test "the reader gives the converted rows and their owners when the event carries them" do
    row = { order_id: 7, owner_id: 9, listing_id: @listing.id, price: 400, status: "bid" }
    event = Game::Market::CardListed.with(listing_id: @listing.id, seller_id: @seller.id, card_season_id: @listing.card_season_id, converted: [ row ])

    assert_equal [ row ], Game::Market::ConvertedOrders.rows(event.data)
    assert_equal [ 9 ], Game::Market::ConvertedOrders.owner_ids(event.data)
  end

  test "every handler replays such an event" do
    assert_nothing_raised do
      [ @listed, @applied ].each do |event|
        Game::Market::Handlers::OrderNotices.call(event)
        Game::Market::Handlers::WantedNotices.call(event)
        Game::Market::Handlers::WantedRefresh.call(event)
      end
    end
  end
end
