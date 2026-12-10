require "test_helper"
require_relative "../../support/steam_sign_in"
require_relative "../../support/holdings"
require_relative "../../support/market"
require_relative "../../support/market_listings"
require_relative "../../support/market_auctions"
require_relative "../../support/market_bidding"
require_relative "../../../app/domains/market/test/support/market_records"
require_relative "../../../app/domains/market/test/support/market_notices"

class Market::AuctionNoticesTest < ActionDispatch::IntegrationTest
  include MarketRecords
  include MarketNotices
  include SteamSignIn
  include Holdings
  include MarketAuctions
  include MarketBidding
  include MarketListings
  include MarketSettings

  BELL = "turbo-frame#bell-items".freeze

  setup do
    @seller = accounts_players(:player)
    @leader = accounts_players(:moderator)
    @rival = accounts_players(:administrator)
    delete_market_settings!
    open_market!(first_opened_at: 1.day.ago, increment_basis_points: 500, soft_close_seconds: 180)
    hold(@seller, catalog_card_seasons(:common_card_one).id, 1, reserved: 1)
    @listing = listing!(seller: @seller, card_season: catalog_card_seasons(:common_card_one), starting_price: 20_000, ends_at: 1.day.from_now)
    [ @leader, @rival ].each { fund!(it, 100_000) }
    bid(@leader, 30_000)
  end

  def annonce = get(market_listing_path(locale: :en, token: @listing.token))

  def bell = get(bell_path(locale: :en), headers: { "Turbo-Frame" => "bell-items" })

  def drop_presence_of(player)
    player.update_columns(banned_at: Time.current)
    drop_market_presence!
  end

  test "a closed auction shows the winner's line leading to the Annonce and the seller's leading to MES VENTES" do
    bid(@rival, 40_000)
    @listing.update_columns(ends_at: 1.minute.ago)
    Game::Market::CloseAuction.new.call(player: @seller, listing_id: @listing.id)

    sign_in(@rival)
    bell
    assert_select "#{BELL} li.bell__line a[href=?]", market_listing_path(locale: :en, token: @listing.token), /You won Tin Soldier for/

    sign_in(@seller)
    bell
    assert_select "#{BELL} li.bell__line a[href=?]", market_my_sales_path(locale: :en), /Tin Soldier sold\. You receive/
  end

  test "a banned leader's bid is voided: the Annonce shows the line and the seller's bell leads to MES VENTES" do
    drop_presence_of(@leader)
    sign_in(@seller)

    annonce
    assert_select ".market-history__line--voided", text: /Bid voided: player removed/

    bell
    assert_select "#{BELL} li.bell__line a[href=?]", market_my_sales_path(locale: :en), /The leading player on Tin Soldier was removed\./
  end

  test "a banned seller's listing is withdrawn: the leader's bell leads to the Annonce, which says it was withdrawn" do
    drop_presence_of(@seller)
    sign_in(@leader)

    bell
    assert_select "#{BELL} li.bell__line a[href=?]", market_listing_path(locale: :en, token: @listing.token), /Tin Soldier was withdrawn from the market\./

    annonce
    assert_select "#listing-outcome-heading", "LISTING WITHDRAWN"
    assert_equal [ 100_000, 0 ], figures(@leader)
  end
end
