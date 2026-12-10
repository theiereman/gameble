require "test_helper"
require "support/market_core_handlers"
require "support/singleton_stub"
require "support/holdings"
require "support/market_auctions"
require "support/market_listings"
require "support/market"
require "support/sold_auction"
require_relative "../../game/test/support/removal_records"
require_relative "../../game/test/support/game_internals"

class Game::Market::CloseAuctionEventsTest < ActiveSupport::TestCase
  include MarketCoreHandlers
  include SingletonStub
  include ActiveJob::TestHelper
  include Holdings
  include MarketAuctions
  include MarketListings
  include MarketSettings
  include SoldAuction
  include RemovalRecords
  include GameInternals

  def sold_event = Game::Market::AuctionSold.new(data: { listing_id: @listing.id, seller_id: @seller.id, winner_id: @winner.id, card_season_id: @card.id,
    final_price: 31_500, surplus: 8_500 })

  test "goals hear the sale for the winner only, achievements for the seller and the winner" do
    dropped = []
    achieved = []
    stub_singleton(Game::DropReachedGoals, :call, ->(ids) { dropped << ids }) do
      with_achievement_grants(->(id) { achieved << id }) do
        market_core_handler(:goals).call(sold_event)
        market_core_handler(:achievements).call(sold_event)
      end
    end

    assert_equal [ [ @winner.id ] ], dropped
    assert_equal [ @seller.id, @winner.id ], achieved
  end

  test "the weekly contribution is not fed by a sale" do
    assert_no_difference -> { weekly_contribution_count } do
      close
    end
  end
end
