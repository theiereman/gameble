require "test_helper"
require_relative "../../../app/domains/market/test/support/market_settings"
require_relative "../../support/bell_scenario"
require_relative "../../../app/domains/market/test/support/market_notices"
require_relative "../../../app/domains/market/test/support/market_listings"

class Game::BellItemsMarketTest < ActiveSupport::TestCase
  include BellScenario
  include MarketNotices
  include MarketListings
  include MarketSettings

  test "the market lines are the player's own notices, never another's" do
    listing = listing!(seller: @max, card_season: catalog_card_seasons(:common_card_one), settings: open_market!, starting_price: 1_300,
      ends_at: 1.day.from_now)
    market_notice!(player_id: @hugo.id, listing_id: listing.id, kind: "outbid", other_player_id: @eve.id, amount: 2_000, at: NOW)

    assert_equal [ listing.token ], items.market.map(&:token)
    assert_empty items(@eve).market
  end
end
