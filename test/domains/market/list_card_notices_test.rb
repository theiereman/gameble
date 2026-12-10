require "test_helper"
require_relative "../../support/holdings"
require_relative "../../support/market"
require_relative "../../support/card_listing_scenario"

class Game::Market::ListCardNoticesTest < ActiveSupport::TestCase
  include Holdings
  include MarketSettings
  include ActiveJob::TestHelper
  include CardListingScenario

  test "the seller's balance job is enqueued after commit, and none for a refusal" do
    assert_enqueued_with(job: PlayerStreamJob, args: [ [ { player_id: @player.id, balance: true } ] ]) { list.value! }
    assert_no_enqueued_jobs(only: PlayerStreamJob) { list(starting_price: 1) }
  end
end
