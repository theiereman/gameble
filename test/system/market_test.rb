require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/market"
require_relative "../support/market_listings"
require_relative "../support/market_auctions"
require_relative "../support/market_bidding"
require_relative "../../app/domains/market/test/support/market_records"

# Before the first opening the market address shows the teaser; after it a visitor reads the listings and opens an Annonce.
class MarketTest < ApplicationSystemTestCase
  include Holdings
  include MarketAuctions
  include MarketBidding
  include MarketListings
  include MarketSettings
  include SteamSignIn
  include MarketRecords

  setup do
    delete_market_settings!
    @seller = accounts_players(:player)
    @seller.update_columns(persona_name: "Alice")
  end

  test "the teaser shows until the first opening, then a visitor reads the listings, sorts them and opens an Annonce" do
    open_market!(open: false)
    visit market_path(locale: :en)
    assert_selector "h1", text: "The Brotherhood is building the market"

    open_market!(first_opened_at: 1.day.ago)
    cheap = listing!(seller: @seller, card_season: catalog_card_seasons(:common_card_one), starting_price: 1_300, hours: 12)
    listing!(seller: @seller, card_season: catalog_card_seasons(:rare_card_one), starting_price: 9_000, hours: 72)

    visit market_path(locale: :en)
    assert_selector "h1", text: "Market", visible: :all
    assert_selector ".listing-tile", count: 2
    assert_equal "Tin Soldier", first(".listing-tile a")["aria-label"].split(",").first

    choose_sort "Price, high to low"
    assert_selector ".sort__current", text: /\APrice, high to low\z/i
    assert_equal "Blue Depths", first(".listing-tile a")["aria-label"].split(",").first

    find(".listing-tile a[href$='#{cheap.token}']").click
    assert_selector "h1#market-listing-heading", text: "Tin Soldier"
    assert_selector "h1#market-listing-heading:focus"
    assert_selector ".market-listing__price", text: "1,300"
    assert_selector ".market-listing__ends time"
    assert_selector ".market-listing__fact a", text: "Alice"
  end

  def sign_in_through_the_site(player)
    sign_in_browser(player.steam_id)
  end
end
