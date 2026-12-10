require "test_helper"
require_relative "../../support/steam_sign_in"
require_relative "../../support/holdings"
require_relative "../../support/market"
require_relative "../../support/market_listings"
require_relative "../../support/market_auctions"
require_relative "../../support/market_bidding"
require_relative "../../../app/domains/market/test/support/market_records"

class Market::AuctionHistoryTest < ActionDispatch::IntegrationTest
  include MarketRecords
  include SteamSignIn
  include Holdings
  include MarketAuctions
  include MarketBidding
  include MarketListings
  include MarketSettings

  setup do
    @seller = accounts_players(:player)
    @loser = accounts_players(:moderator)
    @winner = accounts_players(:administrator)
    delete_market_settings!
    open_market!(first_opened_at: 1.day.ago, increment_basis_points: 500, soft_close_seconds: 180)
    hold(@seller, catalog_card_seasons(:common_card_one).id, 1, reserved: 1)
    @listing = listing!(seller: @seller, card_season: catalog_card_seasons(:common_card_one), starting_price: 20_000, ends_at: 1.day.from_now)
    [ @loser, @winner ].each { fund!(it, 100_000) }
    bid(@loser, 30_000)
    bid(@winner, 25_000)
    @listing.update_columns(ends_at: 1.minute.from_now)
    bid(@winner, 40_000)
    bid(@winner, 45_000)
  end

  def annonce = get(market_listing_path(locale: :en, token: @listing.token))

  def close_auction
    @listing.update_columns(ends_at: 1.minute.ago)
    Game::Market::CloseAuction.new.call(player: @seller, listing_id: @listing.id)
  end

  test "a visitor reads the covered bid, the extension line, the leader's mark and no raise line" do
    annonce

    assert_select ".market-history__line--bid", count: 2
    assert_select ".market-history__line--covered", count: 1, text: /keeps the lead over/
    assert_select ".market-history__line--extension", /Auction extended until/
    assert_select ".market-history__line--raise", false
    assert_select ".market-history__leading", count: 1, text: "Leading"
    assert_select ".market-history__line--created", /Listed by/
    assert_select ".market-listing__leader", /Leading:/
  end

  test "the winner reads the win and their raise line" do
    close_auction
    sign_in(@winner)
    annonce

    assert_select "#listing-outcome-heading", "YOU WON Tin Soldier"
    assert_select "#annonce-bid a", "SEE THE CARD"
    assert_select ".market-history__line--raise", count: 1
  end

  test "a loser reads the auction ended and their PiCoins returned" do
    close_auction
    sign_in(@loser)
    annonce

    assert_select "#listing-outcome-heading", "AUCTION ENDED"
    assert_select "#annonce-bid", /Your PiCoins were returned\./
  end

  test "the seller reads the sale and what they receive" do
    close_auction
    sign_in(@seller)
    annonce

    assert_select "#listing-outcome-heading", "SOLD"
    assert_select "#annonce-bid", /You receive/
  end

  test "a visitor reads the ended auction with its history and no leading mark" do
    close_auction
    annonce

    assert_select "#listing-outcome-heading", "AUCTION ENDED"
    assert_select "#annonce-bid", text: /Your PiCoins were returned\./, count: 0
    assert_select ".market-history__line--bid", count: 2
    assert_select ".market-history__line--covered", count: 1, text: /keeps the lead over/
    assert_select ".market-history__leading", false
  end
end
