require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/market"
require_relative "../support/market_listings"
require_relative "../support/market_auctions"
require_relative "../support/market_bidding"

class MarketPhoneAnnonceSystemTest < ApplicationSystemTestCase
  include SteamSignIn
  include Holdings
  include MarketAuctions
  include MarketBidding
  include MarketListings
  include MarketSettings

  PHONES = [ [ 320, 700 ], [ 360, 740 ], [ 402, 874 ], [ 430, 932 ] ].freeze
  PRICES = [ 70_000, 1_250_000 ].freeze

  setup do
    seller, @reader, leader = accounts_players(:player), accounts_players(:moderator), accounts_players(:administrator)
    leader.update!(persona_name: "A leader with a rather long name")
    card = catalog_card_seasons(:common_card_one)
    delete_market_settings!
    open_market!(first_opened_at: 1.day.ago, increment_basis_points: 500, soft_close_seconds: 180)
    hold(seller, card.id, 1, reserved: 1)
    @listing = listing!(seller:, card_season: card, starting_price: 70_000, ends_at: 18.hours.from_now + 35.minutes)
    [ @reader, leader ].each { fund!(it, 2_000_000) }
    bid(leader, 1_500_000)
    sign_in_browser(@reader.steam_id, locale: :fr)
  end

  def box(selector)
    evaluate_script("(({ left, right, top, bottom }) => ({ left, right, top, bottom }))(document.querySelector(#{selector.to_json}).getBoundingClientRect())")
  end

  def overlap?(one, other)
    one["left"] < other["right"] && other["left"] < one["right"] && one["top"] < other["bottom"] && other["top"] < one["bottom"]
  end

  def page_scrolls_sideways? = evaluate_script("document.documentElement.scrollWidth > document.documentElement.clientWidth")

  test "on a phone the price, however long, never runs into the time left" do
    PRICES.product(PHONES).each do |price, size|
      @listing.update_columns(current_price: price)
      resize_to(*size)
      visit market_listing_path(locale: :fr, token: @listing.token)
      assert_selector ".market-listing__time", text: "18 h"

      assert_not overlap?(box(".market-listing__price .picoin-amount__figure"), box(".market-listing__time")), "#{price} at #{size.first}px"
      assert_operator box(".market-listing__price")["right"], :<=, box("#annonce-figures")["right"], "#{price} at #{size.first}px"
      assert_not page_scrolls_sideways?, "#{price} at #{size.first}px"
    end
  end

  test "on a phone the price and the seller sit beside the card, the bid right under, and the balance in the top bar" do
    resize_to(402, 874)
    visit market_listing_path(locale: :fr, token: @listing.token)

    assert_selector ".top-bar .balance-link", count: 1
    assert_selector ".market-listing__figure--seller", text: "VENDU PAR"
    card, figures, bid = box(".market-listing__card .card"), box("#annonce-figures"), box("#annonce-bid")
    assert_operator card["right"], :<, figures["left"]
    assert_in_delta card["bottom"], figures["bottom"], 8
    assert_operator bid["top"] - figures["bottom"], :<=, 16

    visit market_path(locale: :fr)

    assert_selector ".top-bar .balance-link", count: 1
    assert_no_selector ".market-desk__purse"
  end

  test "on a phone each help bubble stays on screen and the page does not scroll sideways" do
    PHONES.each do |size|
      resize_to(*size)
      visit market_listing_path(locale: :fr, token: @listing.token)

      all("#annonce .help-button").each do |help|
        help.hover
        assert_selector "#tooltip", text: help["data-tip"]
        eventually("the bubble stays within #{size.first}px") do
          bubble = box("#tooltip")
          bubble["left"] >= 0 && bubble["right"] <= evaluate_script("document.documentElement.clientWidth")
        end
        assert_not page_scrolls_sideways?, "at #{size.first}px"
      end
    end
  end
end
