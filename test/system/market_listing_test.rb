require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/market"

class MarketListingSystemTest < ApplicationSystemTestCase
  include SteamSignIn
  include Holdings
  include MarketSettings

  setup do
    @player = accounts_players(:player)
    @rare = catalog_card_seasons(:rare_card_one)
    Game::Market::Settings.delete_all
    @settings = open_market!(first_opened_at: 1.day.ago)
    Game::Market::Ledger.post(Game::Market::Mint.credit(player_id: @player.id, amount: 20, settings_id: @settings.id))
    hold(@player, @rare.id, 1)
  end

  def sign_in_through_the_site
    sign_in_browser(@player.steam_id)
  end

  test "a start under the minimum is refused inline and the amount stays, then the player lists a copy from the card detail at 24 H, lands on the Annonce and finds it on the market" do
    sign_in_through_the_site

    visit new_market_card_sale_path(locale: :en, slug: @rare.card.slug)
    fill_in "sale-start", with: "70"
    click_on "PUT UP FOR SALE"

    assert_selector "#sale-start-error", text: "At least 78 for a rare."
    assert_selector "#sale-start[aria-invalid=true]"
    assert_field "sale-start", with: "70"
    assert_equal 0, Game::Market::Listing.count

    visit card_path(locale: :en, slug: @rare.card.slug)
    click_on "Put up for sale"

    assert_selector ".sale-cell[aria-selected=true]"
    assert_selector "input[name=duration_hours][value='24']:checked", visible: :all
    fill_in "sale-start", with: "100"
    assert_selector ".sale-line--received .picoin-amount__figure", text: "90"
    assert_selector ".sale-line:nth-child(2) .picoin-amount__figure", text: "10"
    find("#sale-start").send_keys(:enter)
    assert_selector "input[name=duration_hours][value='24']:focus", visible: :all
    assert_equal 0, Game::Market::Listing.count

    click_on "PUT UP FOR SALE"

    assert_selector "#market-listing-heading:focus"
    assert_equal 1, Game::Market::Listing.count
    visit market_path(locale: :en)
    assert_selector ".listing-tile", count: 1
  end

  test "the grid lists Rare and above only, filters on the server, and the chosen edition stays chosen once a filter hides it" do
    hold(@player, catalog_card_seasons(:portal_one).id, 1)
    hold(@player, catalog_card_seasons(:common_card_one).id, 1)
    sign_in_through_the_site

    visit new_market_sale_path(locale: :en)
    assert_selector ".sale-cell", count: 2
    assert_no_selector ".sale-cell[data-ref^='tin-soldier']"
    assert_selector ".market-sale__sold", text: "The market sells Rare cards and above: entrust the others or trade them with a friend."
    find(".sale-cell[data-ref='#{@rare.card.slug}:#{@rare.season.number}']").click
    fill_in "sale-start", with: "100"
    fill_in "sale-search", with: "portal"

    assert_selector ".sale-cell", count: 1
    assert_selector "#sale-results-status", text: "1 edition"
    assert_no_selector ".sale-cell[aria-selected=true]"
    assert_selector ".sale-line--received .picoin-amount__figure", text: "90"
    click_on "PUT UP FOR SALE"

    assert_selector "#market-listing-heading:focus"
    assert_equal @rare.id, Game::Market::Listing.sole.card_season_id
  end
end
