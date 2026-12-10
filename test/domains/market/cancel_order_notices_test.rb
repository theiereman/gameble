require "test_helper"
require_relative "../../support/market_auctions"
require_relative "../../support/market"
require_relative "../../support/cancelled_order"

class Game::Market::CancelOrderNoticesTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include MarketAuctions
  include MarketSettings
  include CancelledOrder

  test "the balance notice leaves once the cancel commits" do
    assert_enqueued_with(job: PlayerStreamJob, args: [ [ { player_id: @player.id, balance: true } ] ]) { assert cancel.success? }
  end
end
