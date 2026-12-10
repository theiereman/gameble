require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/market"
require_relative "../support/market_listings"
require_relative "../support/market_auctions"
require_relative "../support/market_bidding"
require_relative "../../app/domains/market/test/support/market_records"

class MarketBiddingSystemTest < ApplicationSystemTestCase
  include SteamSignIn
  include Holdings
  include MarketAuctions
  include MarketBidding
  include MarketListings
  include MarketSettings
  include MarketRecords

  setup do
    @seller = accounts_players(:player)
    @first = accounts_players(:moderator)
    @bidder = accounts_players(:administrator)
    @card = catalog_card_seasons(:common_card_one)
    delete_market_settings!
    open_market!(first_opened_at: 1.day.ago, increment_basis_points: 500, soft_close_seconds: 180)
    hold(@seller, @card.id, 1, reserved: 1)
    @listing = listing!(seller: @seller, card_season: @card, starting_price: 200, ends_at: 1.day.from_now)
    [ @first, @bidder ].each { fund!(it, 1_000) }
    bid(@first, 300)
  end

  def sign_in_through_the_site(player)
    sign_in_browser(player.steam_id)
  end

  def submit_button = find("#annonce-form button[type=submit]")

  test "a refusal stays under the field with the amount kept and clears on the next edit; an unusual maximum asks confirmation, Escape returns to the field with the amount kept, then confirming places it" do
    sign_in_through_the_site(@bidder)
    visit market_listing_path(locale: :en, token: @listing.token)

    fill_in "annonce-maximum", with: "150"
    submit_button.click

    assert_selector "#annonce-error", text: "At least 210 is needed."
    assert_selector "#annonce-maximum[aria-invalid=true]:focus"
    assert_field "annonce-maximum", with: "150"

    fill_in "annonce-maximum", with: "1500"
    assert_no_selector "#annonce-error", visible: :visible
    assert_no_selector "#annonce-maximum[aria-invalid]"

    visit market_listing_path(locale: :en, token: @listing.token)
    fill_in "annonce-maximum", with: "600"
    submit_button.click

    assert_selector "#annonce-unusual[open] h2:focus", text: "UNUSUAL AMOUNT"
    assert_selector "#annonce-unusual [data-annonce-dialog-target=amount]", text: "600", count: 2
    assert_selector "#annonce-unusual [data-annonce-dialog-target=multiple]", text: "3"

    page.send_keys(:escape)

    assert_no_selector "#annonce-unusual[open]"
    assert_selector "#annonce-maximum:focus"
    assert_field "annonce-maximum", with: "600"
    assert_equal 1, bid_count

    submit_button.click
    within("#annonce-unusual") { click_on "CONFIRM 600" }

    assert_selector "#annonce-answer-heading", text: "YOU ARE LEADING"
    assert_equal 2, bid_count
  end
end
