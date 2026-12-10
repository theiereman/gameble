require "test_helper"
require_relative "../../support/market_auctions"
require_relative "../../support/market"
require_relative "../../support/order_placement"

class Game::Market::PlaceOrderNoticesTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include MarketAuctions
  include MarketSettings
  include OrderPlacement

  test "the balance notice leaves once the order commits" do
    assert_enqueued_with(job: PlayerStreamJob, args: [ [ { player_id: @player.id, balance: true } ] ]) { assert place.success? }
  end
end
