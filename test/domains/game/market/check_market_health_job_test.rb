require "test_helper"
require_relative "../../../support/market"
require_relative "../../../support/market_listings"
require_relative "../../../support/market_auctions"
require_relative "../../../support/market_orders"

class Game::Market::CheckMarketHealthJobTest < ActiveSupport::TestCase
  include MarketAuctions
  include MarketListings
  include MarketOrders
  include MarketSettings

  setup do
    open_market!
    @seller = accounts_players(:player)
    @card = catalog_card_seasons(:common_card_one)
  end

  test "an auction due for four minutes reports nothing" do
    listing!(seller: @seller, card_season: @card, ends_at: 4.minutes.ago)

    assert_no_error_reported { Game::Market::CheckMarketHealthJob.perform_now }
  end

  test "no due auction reports nothing" do
    assert_no_error_reported { Game::Market::CheckMarketHealthJob.perform_now }
  end

  test "an auction due for six minutes reports once with its age" do
    listing!(seller: @seller, card_season: @card, ends_at: 6.minutes.ago)

    report = assert_error_reported(Game::Market::CheckMarketHealthJob::StaleClose) { Game::Market::CheckMarketHealthJob.perform_now }

    assert_in_delta 360, report.context[:age_seconds], 5
  end

  test "a buy order due for four minutes reports nothing" do
    fund!(@seller, 1_000)
    order!(@seller, @card, 300, expires_at: 4.minutes.ago)

    assert_no_error_reported { Game::Market::CheckMarketHealthJob.perform_now }
  end

  test "a buy order due for six minutes reports a stale expiry with its age" do
    fund!(@seller, 1_000)
    order!(@seller, @card, 300, expires_at: 6.minutes.ago)

    report = assert_error_reported(Game::Market::CheckMarketHealthJob::StaleExpiry) { Game::Market::CheckMarketHealthJob.perform_now }

    assert_in_delta 360, report.context[:age_seconds], 5
  end
end
