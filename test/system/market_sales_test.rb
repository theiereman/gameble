require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/market"
require_relative "../support/market_listings"
require_relative "../support/market_auctions"
require_relative "../support/market_bidding"
require_relative "../../app/domains/market/test/support/market_records"

class MarketSalesSystemTest < ApplicationSystemTestCase
  include SteamSignIn
  include Holdings
  include MarketAuctions
  include MarketBidding
  include MarketListings
  include MarketSettings
  include MarketRecords

  setup do
    @seller = accounts_players(:player)
    @bidder = accounts_players(:moderator)
    @common = catalog_card_seasons(:common_card_one)
    @rare = catalog_card_seasons(:rare_card_one)
    delete_market_settings!
    open_market!(first_opened_at: 1.day.ago)
    fund!(@seller, 50_000)
    fund!(@bidder, 100_000)
  end

  def sign_in_through_the_site(player)
    sign_in_browser(player.steam_id)
  end

  test "the market tabs swap in place: no visit, the desk stays, the address and title follow" do
    listing!(seller: @seller, card_season: @common, hours: 5)
    sign_in_through_the_site(@seller)
    visit market_path(locale: :en)
    assert_selector ".listing-tile", count: 1
    page.execute_script("window.marketVisits = 0; addEventListener('turbo:visit', () => window.marketVisits++)")

    within(".market-screen__chips") { click_on "MY SALES" }
    assert_selector ".tabs__tab--current", text: "MY SALES"
    assert_selector ".market-row", count: 1
    assert_current_path market_my_sales_path(locale: :en)
    assert_title "My sales"
    assert_selector ".market-desk h1", text: "Market", visible: :all
    assert_no_selector ".top-bar__phone-back"

    within(".market-screen__chips") { click_on "MY BIDS" }
    assert_selector ".tabs__tab--current", text: "MY BIDS"
    assert_current_path market_my_bids_path(locale: :en)

    within(".market-screen__chips") { click_on "LISTINGS" }
    assert_selector ".listing-tile", count: 1
    assert_current_path market_path(locale: :en)
    assert_title "Market"
    assert_equal 0, page.evaluate_script("window.marketVisits")
  end
end
