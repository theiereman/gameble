require "test_helper"
require_relative "../../support/market_auctions"
require_relative "../../support/market"
require_relative "../../support/repriced_order"

class Game::Market::RepriceOrderNoticesTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include MarketAuctions
  include MarketSettings
  include RepricedOrder

  test "the balance notice leaves once the reprice commits" do
    assert_enqueued_with(job: PlayerStreamJob, args: [ [ { player_id: @player.id, balance: true } ] ]) { assert reprice(150).success? }
  end
end
