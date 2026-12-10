require "test_helper"
require_relative "../../support/holdings"
require_relative "../../support/market_auctions"
require_relative "../../support/market_listings"
require_relative "../../support/market"
require_relative "../../support/sold_auction"

class Game::Market::CloseAuctionNoticesTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include Holdings
  include MarketAuctions
  include MarketListings
  include MarketSettings
  include SoldAuction

  test "balance notices are enqueued after the commit" do
    assert_enqueued_with(job: PlayerStreamJob) { close }

    notices = enqueued_jobs.select { it[:job] == PlayerStreamJob }.flat_map { it[:args].first }.select { it["balance"] }
    assert_equal [ @seller.id, @winner.id ].sort, notices.map { it["player_id"] }.sort
  end

  test "no notice survives a rollback" do
    ActiveRecord::Base.transaction(requires_new: true) do
      close
      raise ActiveRecord::Rollback
    end

    assert_empty enqueued_jobs.select { it[:job] == PlayerStreamJob }
  end
end
