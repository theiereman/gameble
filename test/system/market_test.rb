require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/market"
require_relative "../support/market_listings"
require_relative "../support/market_auctions"
require_relative "../support/market_bidding"

# Before the first opening the market address shows the teaser; after it a visitor reads the listings and opens an Annonce.
class MarketTest < ApplicationSystemTestCase
  include MarketAuctions
  include MarketListings
  include MarketSettings
  include SteamSignIn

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

  test "a sort reorders the listings in place, keeping the scroll, and a search after it keeps the sort" do
    open_market!(first_opened_at: 1.day.ago)
    8.times { |n| listing!(seller: @seller, card_season: catalog_card_seasons(:common_card_one), starting_price: 1_000 + n, hours: 12) }
    listing!(seller: @seller, card_season: catalog_card_seasons(:rare_card_one), starting_price: 9_000, hours: 72)
    resize_to(1280, 560)
    visit market_path(locale: :en)
    assert_selector ".listing-tile", count: 9
    execute_script("window.scrollTo(0, 40)")
    eventually("the page should scroll") { evaluate_script("window.scrollY") == 40 }

    eventually("the sort menu opens") do
      find(".sort summary").click unless page.has_css?(".sort[open]", wait: 0)
      page.has_css?(".sort[open] .sort__menu", wait: 0.5)
    end
    option = find(".sort__option", text: "Price, high to low")
    scroll_to(option, align: :center)
    scrolled = evaluate_script("window.scrollY")
    assert_operator scrolled, :>, 0
    option.click

    eventually("the address should carry the sort") { current_url.include?("sort=price_desc") }
    assert_selector ".listing-tile:first-child a[aria-label^='Blue Depths,']"
    eventually("the sort should keep the scroll at #{scrolled}") { evaluate_script("window.scrollY") == scrolled }

    fill_in "market-search", with: "Tin"

    eventually("the address should carry the search and the sort") { current_url.include?("q=Tin") && current_url.include?("sort=price_desc") }
    assert_selector ".listing-tile", count: 8
    assert_selector ".sort__current", text: /\APrice, high to low\z/i
    assert_selector ".listing-tile:first-child a[aria-label*='1,007 PiCoins']"
  end

  def sign_in_through_the_site(player)
    sign_in_browser(player.steam_id)
  end
end
