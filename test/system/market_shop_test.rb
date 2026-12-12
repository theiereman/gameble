require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/market"
require_relative "../support/market_auctions"
require_relative "../support/archive_at_reference"
require_relative "../../app/domains/market/test/support/market_archive"

class MarketShopSystemTest < ApplicationSystemTestCase
  include ArchiveAtReference
  include SteamSignIn
  include MarketAuctions
  include MarketSettings
  include MarketArchive

  setup do
    @player = accounts_players(:player)
    @rare = catalog_card_seasons(:rare_card_one)
    forget_market!
    @settings = open_market!(first_opened_at: 1.day.ago, archive_price_rare: 500)
    fund!(@player, 1_000)
    stock!(@rare, quantity: 2)
  end

  def sign_in_and_visit_shop
    mock_steam_sign_in(@player.steam_id)
    sign_in_browser(locale: :fr)
    visit market_shop_path(locale: :fr)
  end

  def tile = find("#archive-offer-blue-depths-1 a")

  test "a player buys a copy from the confirmation, back on its tile, and another player reads the lowered stock once the stream tells it" do
    fund!(accounts_players(:moderator), 1_000)
    sign_in_and_visit_shop
    using_session(:other) do
      mock_steam_sign_in(accounts_players(:moderator).steam_id)
      visit home_path(locale: :fr)
      click_steam_sign_in
      assert_signed_in
      visit market_shop_path(locale: :fr)
      assert_selector "#archive-offer-blue-depths-1 .archive-offer__stock", text: "2 en stock"
    end

    tile.click
    within "dialog#archive-purchase-dialog" do
      click_on "ACHETER · 500"
      assert_selector "h2", text: /\AVOUS AVEZ ACHETÉ Profondeurs bleues\z/i
      find(".modal__close").click
    end
    assert_no_selector "dialog#archive-purchase-dialog[open]"
    assert_selector "#archive-offer-blue-depths-1 a:focus"
    assert_selector "#archive-offer-blue-depths-1 .archive-offer__stock", text: "1 en stock"
    ArchiveStreamJob.perform_now([ @rare.id ])

    using_session(:other) { assert_selector "#archive-offer-blue-depths-1 .archive-offer__stock", text: "1 en stock" }
  end
end
